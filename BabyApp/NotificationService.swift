import BabyCore
import Foundation
import UserNotifications

@MainActor
final class NotificationService {
    static let shared = NotificationService()
    private let center = UNUserNotificationCenter.current()
    private var generation = 0

    func requestPermission() async throws -> Bool {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .denied:
            return false
        case .notDetermined:
            return try await center.requestAuthorization(options: [.alert, .sound])
        @unknown default:
            return false
        }
    }

    func sync(_ data: AppData, disabledForTesting: Bool) async {
        // UI tests share the app bundle's notification center. Leave personal
        // pending notifications untouched even when the test data store is reset.
        guard !disabledForTesting else { return }
        generation += 1
        let currentGeneration = generation
        let pending = await center.pendingNotificationRequests()
        guard generation == currentGeneration, !Task.isCancelled else { return }
        center.removePendingNotificationRequests(withIdentifiers: pending
            .filter { $0.identifier.hasPrefix("baby.care.") }
            .map(\.identifier))
        guard data.remindersEnabled, !data.isDemo else { return }
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional,
              generation == currentGeneration, !Task.isCancelled else { return }

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let appointments = data.careItems.filter {
            $0.scheduledDate != nil && $0.completedDate == nil && !$0.isSkipped
        }.sorted { $0.scheduledDate! < $1.scheduledDate! }

        // Stay below the system's pending-local-notification limit.
        var scheduledCount = 0
        for item in appointments {
            guard generation == currentGeneration, !Task.isCancelled else { return }
            guard scheduledCount < 48, let scheduledDay = item.scheduledDate else { continue }
            let reminderDay = scheduledDay.adding(days: -1)
            var components = calendar.dateComponents([.year, .month, .day], from: reminderDay.asDate(calendar: calendar))
            components.calendar = calendar
            components.timeZone = .current
            components.hour = 9
            components.minute = 0
            guard let fireDate = calendar.date(from: components), fireDate > Date() else { continue }
            let content = UNMutableNotificationContent()
            content.title = "小芽 · 明日待办"
            content.body = "你有一项已安排的事项，打开小芽查看。"
            content.sound = .default
            let request = UNNotificationRequest(
                identifier: "baby.care.\(item.id.uuidString)",
                content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            )
            do {
                try await center.add(request)
                scheduledCount += 1
            } catch {
                // The saved appointment remains visible even when iOS cannot schedule its alert.
            }
        }

        // Reference-window reminders: when a mainland-plan item has a known window
        // start and no booked date, remind on the morning the window opens so the
        // user can still arrange the hospital visit.
        guard let profile = data.profile else { return }
        let windowItems = data.careItems.filter {
            $0.scheduledDate == nil && $0.completedDate == nil && !$0.isSkipped
        }
        for item in windowItems {
            guard generation == currentGeneration, !Task.isCancelled else { return }
            guard scheduledCount < 48,
                  let rule = CareRuleCatalog.rule(id: item.ruleID),
                  let startDay = rule.earliestDay else { continue }
            let windowDay = PregnancyCalculator.date(gestationalDay: startDay, dueDate: profile.dueDate)
            var components = calendar.dateComponents([.year, .month, .day], from: windowDay.asDate(calendar: calendar))
            components.calendar = calendar
            components.timeZone = .current
            components.hour = 9
            components.minute = 0
            guard let fireDate = calendar.date(from: components), fireDate > Date() else { continue }
            let content = UNMutableNotificationContent()
            content.title = "小芽 · 参考窗口开始"
            content.body = "「\(item.title)」进入参考时间范围，记得向医院确认安排。"
            content.sound = .default
            let request = UNNotificationRequest(
                identifier: "baby.care.window.\(item.id.uuidString)",
                content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            )
            do {
                try await center.add(request)
                scheduledCount += 1
            } catch {
                // The item stays visible in the care plan even when the alert cannot be scheduled.
            }
        }
    }
}
