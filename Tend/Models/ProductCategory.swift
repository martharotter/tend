import SwiftUI

enum ProductCategory: String, Codable, CaseIterable, Identifiable {
    case feed
    case pestTreatment
    case soilAmendment

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .feed:          return "Feed"
        case .pestTreatment: return "Pest Treatment"
        case .soilAmendment: return "Soil & Amendment"
        }
    }

    var pluralName: String {
        switch self {
        case .feed:          return "Feeds"
        case .pestTreatment: return "Pest Treatments"
        case .soilAmendment: return "Soil & Amendments"
        }
    }

    var sfSymbol: String {
        switch self {
        case .feed:          return "drop.fill"
        case .pestTreatment: return "shield.fill"
        case .soilAmendment: return "tray.fill"
        }
    }

    var color: Color {
        switch self {
        case .feed:          return Color(red: 0.30, green: 0.60, blue: 0.30)
        case .pestTreatment: return Color(red: 0.72, green: 0.33, blue: 0.33)
        case .soilAmendment: return Color(red: 0.63, green: 0.44, blue: 0.28)
        }
    }
}

enum ProductForm: String, Codable, CaseIterable, Identifiable {
    case liquid
    case granular
    case spray
    case powder
    case solid

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .liquid:   return "Liquid"
        case .granular: return "Granular"
        case .spray:    return "Spray"
        case .powder:   return "Powder"
        case .solid:    return "Solid"
        }
    }
}
