import SwiftUI

enum CareTaskType: String, CaseIterable, Codable, Identifiable {
    case water
    case feed
    case prune
    case repot
    case rotate
    case mist

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .water:  return "Water"
        case .feed:   return "Feed"
        case .prune:  return "Prune"
        case .repot:  return "Repot"
        case .rotate: return "Rotate"
        case .mist:   return "Mist"
        }
    }

    var sfSymbol: String {
        switch self {
        case .water:  return "drop.fill"
        case .feed:   return "leaf.fill"
        case .prune:  return "scissors"
        case .repot:  return "tray.and.arrow.up.fill"
        case .rotate: return "arrow.2.circlepath"
        case .mist:   return "cloud.drizzle.fill"
        }
    }

    var color: Color {
        switch self {
        case .water:  return Color(red: 0.29, green: 0.56, blue: 0.89)
        case .feed:   return Color(red: 0.30, green: 0.60, blue: 0.30)
        case .prune:  return Color(red: 0.80, green: 0.45, blue: 0.20)
        case .repot:  return Color(red: 0.55, green: 0.38, blue: 0.22)
        case .rotate: return Color(red: 0.50, green: 0.35, blue: 0.70)
        case .mist:   return Color(red: 0.25, green: 0.65, blue: 0.70)
        }
    }

    var sortOrder: Int {
        switch self {
        case .water:  return 0
        case .feed:   return 1
        case .prune:  return 2
        case .repot:  return 3
        case .rotate: return 4
        case .mist:   return 5
        }
    }
}
