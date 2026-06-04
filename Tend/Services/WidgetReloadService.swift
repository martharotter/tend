import WidgetKit

enum WidgetReloadService {
    static func reloadAll() {
        WidgetCenter.shared.reloadAllTimelines()
    }
}
