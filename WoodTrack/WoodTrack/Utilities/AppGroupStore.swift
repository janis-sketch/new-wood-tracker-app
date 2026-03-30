import Foundation
import WidgetKit

private let appGroupID = "group.com.woodtrack.app"
private let widgetDataKey = "widgetData"

struct WidgetData: Codable {
    var pileName: String
    var logCount: Int
    var daysRemaining: Int?
    var updatedAt: Date
}

enum AppGroupStore {
    static let defaults = UserDefaults(suiteName: appGroupID) ?? .standard

    static func save(_ data: WidgetData) {
        if let encoded = try? JSONEncoder().encode(data) {
            defaults.set(encoded, forKey: widgetDataKey)
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    static func load() -> WidgetData? {
        guard let data = defaults.data(forKey: widgetDataKey) else { return nil }
        return try? JSONDecoder().decode(WidgetData.self, from: data)
    }
}
