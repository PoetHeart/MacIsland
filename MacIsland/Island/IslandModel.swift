import SwiftUI

enum IslandState: String {
    case idle = "Idle"
    case compact = "Compact"
    case expanded = "Expanded"

    var localizedKey: String {
        switch self {
        case .idle: return "空闲"
        case .compact: return "紧凑"
        case .expanded: return "展开"
        }
    }
}

@MainActor
final class IslandModel: ObservableObject {
    @Published var state: IslandState = .idle
    @Published var geometry: ScreenGeometry
    @Published var animationsEnabled: Bool
    init(geometry: ScreenGeometry, animationsEnabled: Bool = true) {
        self.geometry = geometry
        self.animationsEnabled = animationsEnabled
    }
}
