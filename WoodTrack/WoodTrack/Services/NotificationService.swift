import UserNotifications
import Foundation

struct NotificationService {
    static let shared = NotificationService()

    private let center = UNUserNotificationCenter.current()

    // MARK: - Permission

    func requestPermission() async -> Bool {
        do {
            return try await center.requestAuthorization(options: [.alert, .badge, .sound])
        } catch {
            return false
        }
    }

    var isAuthorized: Bool {
        get async {
            let settings = await center.notificationSettings()
            return settings.authorizationStatus == .authorized
        }
    }

    // MARK: - Low stock alert

    func scheduleLowStockAlert(daysRemaining: Int, threshold: Int) {
        guard daysRemaining <= threshold else { return }

        let content = UNMutableNotificationContent()
        content.title = "Wood running low"
        content.body = "Only ~\(daysRemaining) days of wood left. Time to order more!"
        content.sound = .default
        content.categoryIdentifier = "LOW_STOCK"

        // Fire once immediately (or at next morning 9 AM if > 0 days)
        let trigger: UNNotificationTrigger
        if daysRemaining <= 3 {
            trigger = UNTimeIntervalNotificationTrigger(timeInterval: 60, repeats: false)
        } else {
            var comps = DateComponents()
            comps.hour = 9
            comps.minute = 0
            trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        }

        let request = UNNotificationRequest(
            identifier: "low_stock_\(daysRemaining)",
            content: content,
            trigger: trigger
        )

        center.add(request) { _ in }  // Errors are non-critical
    }

    // MARK: - Cold snap alert

    func scheduleColdSnapAlert(forecastDate: Date, temp: Double) {
        let content = UNMutableNotificationContent()
        content.title = "Cold snap forecast"
        let formatted = forecastDate.formatted(.dateTime.weekday(.wide))
        content.body = "Temperature forecast \(Int(temp))°C on \(formatted) — stock up on wood!"
        content.sound = .default
        content.categoryIdentifier = "COLD_SNAP"

        // Fire 2 days before the cold snap
        let fireDate = forecastDate.addingTimeInterval(-2 * 86_400)
        guard fireDate > .now else { return }

        let comps = Calendar.current.dateComponents([.year, .month, .day, .hour], from: fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)

        let identifier = "cold_snap_\(Int(forecastDate.timeIntervalSince1970))"
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        center.add(request) { _ in }
    }

    // MARK: - Cancel

    func cancelAllPending() {
        center.removeAllPendingNotificationRequests()
    }

    func cancelLowStockAlerts() {
        center.getPendingNotificationRequests { requests in
            let ids = requests.filter { $0.identifier.hasPrefix("low_stock_") }.map { $0.identifier }
            self.center.removePendingNotificationRequests(withIdentifiers: ids)
        }
    }
}
