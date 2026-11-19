import SwiftUI

/// A single shared outline drives both drawing and pointer hit testing.
struct IslandOutline: Shape {
    func path(in rect: CGRect) -> Path {
        let top: CGFloat = min(9, rect.height / 2)
        let bottom: CGFloat = min(24, rect.height / 2)
        var p = Path()
        p.move(to: CGPoint(x: rect.minX + top, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX - top, y: rect.minY))
        p.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + top), control: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - bottom))
        p.addQuadCurve(to: CGPoint(x: rect.maxX - bottom, y: rect.maxY), control: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX + bottom, y: rect.maxY))
        p.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY - bottom), control: CGPoint(x: rect.minX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + top))
        p.addQuadCurve(to: CGPoint(x: rect.minX + top, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY))
        p.closeSubpath()
        return p
    }
}

/// Reports interpolated spring dimensions, so transparent corners and animation space pass clicks through.
private struct IslandSurface: AnimatableModifier {
    var width: CGFloat
    var height: CGFloat
    let reportSize: (CGSize) -> Void
    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(width, height) }
        set { width = newValue.first; height = newValue.second }
    }
    func body(content: Content) -> some View {
        let clampedSize = CGSize(width: max(1, width), height: max(1, height))
        content
            .frame(width: clampedSize.width, height: clampedSize.height, alignment: .top)
            .background(.black, in: IslandOutline())
            .clipShape(IslandOutline())
            .onChange(of: clampedSize, initial: true) { _, value in reportSize(value) }
    }
}

struct IslandView: View {
    @ObservedObject var model: IslandModel
    @ObservedObject var windowActions: WindowActionManager
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let reportSize: (CGSize) -> Void

    var body: some View {
        let size = model.geometry.size(for: model.state)
        ZStack(alignment: .top) {
            Color.clear
            content
                .modifier(IslandSurface(width: size.width, height: size.height, reportSize: reportSize))
                .animation(!model.animationsEnabled ? nil : reduceMotion ? .easeOut(duration: 0.12)
                           : .interactiveSpring(response: 0.34, dampingFraction: 0.9, blendDuration: 0.12), value: model.state)
                .opacity(model.state == .idle ? 0 : 1)
                .animation(model.animationsEnabled ? .easeOut(duration: 0.16) : nil, value: model.state == .idle)
                .allowsHitTesting(model.state == .expanded)
                .accessibilityHidden(model.state != .expanded)
        }
        .preferredColorScheme(.dark)
    }

    private var content: some View {
        let expandedSize = model.geometry.size(for: .expanded)
        // Keep controls laid out at their final size. Animate only the surrounding clip,
        // so text and buttons do not reflow or compress on every spring frame.
        return VStack(spacing: 0) {
            Color.clear.frame(height: WindowDragGeometry.toolbarTopPadding(for: model.geometry))
            WindowToolbar(manager: windowActions)
                .padding(.horizontal, WindowDragGeometry.horizontalPadding)
                .opacity(model.state == .expanded ? 1 : 0)
                .animation(model.animationsEnabled ? .easeOut(duration: 0.14) : nil, value: model.state == .expanded)
            Spacer(minLength: 12)
        }
        .frame(width: expandedSize.width, height: expandedSize.height, alignment: .top)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("MacIsland · \(windowActions.text(model.state.localizedKey))")
    }
}
