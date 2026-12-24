import BabyCore
import Combine
import Foundation

@MainActor
final class AppStore: ObservableObject {
    @Published private(set) var data = AppData()
    @Published private(set) var today = LocalDay.today
    @Published private(set) var storageBlocked = false
    @Published private(set) var storageNotice: String?
    @Published var errorMessage: String?

    private let storageURL: URL
    private let isUITesting: Bool
    private var reminderTask: Task<Void, Never>?

    var profile: PregnancyProfile? { data.profile }

    init() {
        let arguments = ProcessInfo.processInfo.arguments
        isUITesting = arguments.contains("--uitesting")
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let folder = support.appendingPathComponent(isUITesting ? "BabyUITesting" : "Baby", isDirectory: true)
        storageURL = folder.appendingPathComponent("records-v1.json")

        if isUITesting && !arguments.contains("--preserve-test-data") {
            // Only the isolated UI-test file is reset. Production records are never touched.
            try? FileManager.default.removeItem(at: storageURL)
        }
        if FileManager.default.fileExists(atPath: storageURL.path) {
            do {
                data = try BackupCodec.decode(Data(contentsOf: storageURL))
            } catch {
                storageBlocked = true
                errorMessage = "本地记录暂时无法读取，原文件已保留。请先解锁设备；也可以导出原始文件，或恢复一份有效备份。"
            }
        }
        if isUITesting && arguments.contains("--demo") && !arguments.contains("--preserve-test-data") {
            commit(DemoData.make(today: today), allowRecovery: true)
        }
        refreshReminders()
    }

    func refreshDate() {
        today = .today
        if storageBlocked {
            retryLoad()
            return
        }
        refreshReminders()
    }

    func retryLoad() {
        do {
            let restored = try BackupCodec.decode(Data(contentsOf: storageURL))
            data = restored
            storageBlocked = false
            errorMessage = nil
            refreshReminders()
        } catch {
            storageBlocked = true
            errorMessage = "仍然无法读取本地记录，原文件已保留。请确认设备已解锁，或在数据管理中导出原始文件、恢复一份有效备份。"
        }
    }

    func saveProfile(_ profile: PregnancyProfile) {
        var next = data
        next.profile = profile
        if profile.referencePlan == .mainlandSingleton,
           data.profile?.referencePlan != .mainlandSingleton {
            let existing = Set(next.careItems.compactMap(\.ruleID))
            next.careItems.append(contentsOf: CareRuleCatalog.makeItems().filter {
                guard let ruleID = $0.ruleID else { return false }
                return !existing.contains(ruleID)
            })
        } else if profile.referencePlan == .custom {
            // Keep every appointment or user-edited record, while removing untouched defaults.
            next.careItems = next.careItems.filter {
                guard let ruleID = $0.ruleID, let rule = CareRuleCatalog.rule(id: ruleID) else {
                    return true
                }
                return $0.title != rule.title || $0.scheduledDate != nil || $0.completedDate != nil
                    || $0.isSkipped || !$0.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            }
        }
        commit(next)
    }

    func loadDemo() {
        commit(DemoData.make(today: today))
    }

    func clearAll() {
        commit(AppData(), allowRecovery: true)
    }

    func saveCareItem(_ item: CareItem) {
        var next = data
        if let index = next.careItems.firstIndex(where: { $0.id == item.id }) {
            next.careItems[index] = item
        } else {
            next.careItems.append(item)
        }
        commit(next)
    }

    func deleteCareItem(id: UUID) {
        var next = data
        next.careItems.removeAll { $0.id == id }
        commit(next)
    }

    func addFood(_ item: FoodItem) {
        var next = data
        if let index = next.foods.firstIndex(where: { $0.id == item.id }) {
            next.foods[index] = item
        } else {
            next.foods.append(item)
        }
        commit(next)
    }

    func deleteFood(id: UUID) {
        var next = data
        next.foods.removeAll { $0.id == id }
        // Intake records retain their own food snapshots.
        commit(next)
    }

    func addRecipe(_ recipe: Recipe) {
        var next = data
        if let index = next.recipes.firstIndex(where: { $0.id == recipe.id }) {
            next.recipes[index] = recipe
        } else {
            next.recipes.append(recipe)
        }
        commit(next)
    }

    func deleteRecipe(id: UUID) {
        var next = data
        next.recipes.removeAll { $0.id == id }
        // Intake records retain their own per-serving snapshots.
        commit(next)
    }

    func addIntake(_ entry: IntakeEntry) {
        var next = data
        if let index = next.intakes.firstIndex(where: { $0.id == entry.id }) {
            next.intakes[index] = entry
        } else {
            next.intakes.append(entry)
        }
        commit(next)
    }

    func deleteIntake(id: UUID) {
        var next = data
        next.intakes.removeAll { $0.id == id }
        commit(next)
    }

    func addWeight(_ entry: WeightEntry) {
        var next = data
        // A civil day has one weight value. Explicitly saving that day replaces its value.
        next.weights.removeAll { $0.day == entry.day || $0.id == entry.id }
        next.weights.append(entry)
        next.weights.sort { $0.day < $1.day }
        commit(next)
    }

    func deleteWeight(id: UUID) {
        var next = data
        next.weights.removeAll { $0.id == id }
        commit(next)
    }

    func setRemindersEnabled(_ enabled: Bool) async {
        if enabled {
            do {
                let allowed = try await NotificationService.shared.requestPermission()
                guard allowed else {
                    errorMessage = "通知权限未开启。你可以在 iPhone「设置 → 通知 → 小芽」中允许通知；产检列表仍可正常查看。"
                    return
                }
            } catch {
                errorMessage = "暂时无法开启通知，请稍后再试。"
                return
            }
        }
        var next = data
        next.remindersEnabled = enabled
        commit(next)
    }

    func exportData() throws -> Data {
        if storageBlocked {
            return try Data(contentsOf: storageURL)
        }
        return try BackupCodec.encode(data)
    }

    func importData(_ imported: AppData) {
        var next = imported
        // Notification consent belongs to this installation, not to an imported file.
        next.remindersEnabled = false
        commit(next, allowRecovery: true)
    }

    private func commit(_ next: AppData, allowRecovery: Bool = false) {
        errorMessage = nil
        guard !storageBlocked || allowRecovery else {
            errorMessage = "为保护原始记录，当前暂停写入。请先导出原始文件，再恢复备份或确认重新开始。"
            return
        }
        do {
            let bytes = try BackupCodec.encode(next)
            var folder = storageURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            var flags = URLResourceValues()
            flags.isExcludedFromBackup = true
            try folder.setResourceValues(flags)
            try bytes.write(to: storageURL, options: [.atomic, .completeFileProtection])
            // Atomic replacements may reset metadata; re-apply the exclusion on every save.
            var file = storageURL
            do {
                try file.setResourceValues(flags)
                storageNotice = nil
            } catch {
                storageNotice = "记录已保存；系统备份排除标记未能更新。请留意设备的备份设置。"
            }
            data = next
            storageBlocked = false
            refreshReminders()
        } catch {
            errorMessage = "保存未完成，原有记录不会被清空。请检查输入、设备是否已解锁，以及可用存储空间。"
        }
    }

    private func refreshReminders() {
        // A failed read must never replace existing reminders with an empty fallback.
        guard !storageBlocked else { return }
        let previousTask = reminderTask
        previousTask?.cancel()
        let snapshot = data
        let disabledForTesting = isUITesting
        reminderTask = Task {
            // NotificationCenter.add may finish after cancellation. Wait for that work
            // before removing and rebuilding requests so stale alerts cannot survive.
            await previousTask?.value
            guard !Task.isCancelled else { return }
            await NotificationService.shared.sync(snapshot, disabledForTesting: disabledForTesting)
        }
    }
}
