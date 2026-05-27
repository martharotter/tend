import SwiftUI

// MARK: - Color design system

extension Color {
    static let tendGreen      = Color(red: 0.27, green: 0.49, blue: 0.27)
    static let tendGreenLight = Color(red: 0.42, green: 0.63, blue: 0.35)
    static let tendEarth      = Color(red: 0.63, green: 0.44, blue: 0.28)
    static let tendCream      = Color(red: 0.97, green: 0.95, blue: 0.90)
    static let tendBackground = Color(red: 0.94, green: 0.92, blue: 0.87)
    static let tendMoss       = Color(red: 0.35, green: 0.50, blue: 0.30)
}

// MARK: - Date helpers

extension Date {
    var isToday: Bool { Calendar.current.isDateInToday(self) }
    var isYesterday: Bool { Calendar.current.isDateInYesterday(self) }
    var isPast: Bool { self < Date() }

    func relativeDescription() -> String {
        if isToday { return "Today" }
        if isYesterday { return "Yesterday" }
        let days = Calendar.current.dateComponents([.day], from: self, to: Date()).day ?? 0
        if days > 0 { return "\(days)d ago" }
        let upcoming = Calendar.current.dateComponents([.day], from: Date(), to: self).day ?? 0
        if upcoming == 1 { return "Tomorrow" }
        if upcoming > 0 { return "in \(upcoming)d" }
        return formatted(date: .abbreviated, time: .omitted)
    }

    func dueDescription() -> String {
        let today = Calendar.current.startOfDay(for: Date())
        let dueDay = Calendar.current.startOfDay(for: self)
        let diff = Calendar.current.dateComponents([.day], from: today, to: dueDay).day ?? 0
        switch diff {
        case ..<0:  return "Overdue by \(-diff)d"
        case 0:     return "Due today"
        case 1:     return "Due tomorrow"
        default:    return "Due in \(diff)d"
        }
    }
}

// MARK: - Image helpers

extension UIImage {
    func resized(maxDimension: CGFloat = 1024) -> UIImage {
        let size = self.size
        let ratio = min(maxDimension / size.width, maxDimension / size.height)
        if ratio >= 1 { return self }
        let newSize = CGSize(width: size.width * ratio, height: size.height * ratio)
        return UIGraphicsImageRenderer(size: newSize).image { _ in
            draw(in: CGRect(origin: .zero, size: newSize))
        }
    }

    var jpegDataCompressed: Data? {
        resized().jpegData(compressionQuality: 0.75)
    }
}

// MARK: - View modifiers

extension View {
    func tendCard() -> some View {
        self
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .shadow(color: Color.black.opacity(0.07), radius: 6, x: 0, y: 2)
    }

    func tendSectionHeader() -> some View {
        self
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Color.tendGreen)
            .textCase(.uppercase)
            .tracking(0.5)
    }
}
