import SwiftUI
import BabyCore

enum FeatureFormat {
    static func number(_ value: Double, digits: Int = 1) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = digits
        formatter.minimumFractionDigits = 0
        return formatter.string(from: NSNumber(value: value)) ?? String(value)
    }

    static func input(_ value: Double?) -> String {
        guard let value else { return "" }
        return String(format: "%g", value)
    }

    static func decimal(_ text: String) -> Double? {
        let normalized = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "，", with: ".")
            .replacingOccurrences(of: ",", with: ".")
        guard !normalized.isEmpty, let value = Double(normalized), value.isFinite else { return nil }
        return value
    }

    static func shortDate(_ day: LocalDay) -> String {
        day.asDate().formatted(.dateTime.month().day())
    }

    static func fullDate(_ day: LocalDay) -> String {
        day.asDate().formatted(.dateTime.year().month().day())
    }
}

struct FeatureBadge: View {
    let title: String
    var color: Color = AppTheme.accent

    var body: some View {
        Text(title)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .foregroundStyle(color)
            .background(color.opacity(0.1), in: Capsule())
    }
}

enum CarePresentation {
    static func rule(for item: CareItem, profile: PregnancyProfile?) -> CareRule? {
        guard profile?.referencePlan == .mainlandSingleton else { return nil }
        return CareRuleCatalog.rule(id: item.ruleID)
    }

    static func window(for item: CareItem, profile: PregnancyProfile?) -> String? {
        guard let profile, let rule = rule(for: item, profile: profile) else { return nil }
        if let start = rule.earliestDay, let end = rule.latestDay {
            let first = PregnancyCalculator.date(gestationalDay: start, dueDate: profile.dueDate)
            let last = PregnancyCalculator.date(gestationalDay: end, dueDate: profile.dueDate)
            return "\(FeatureFormat.fullDate(first)) — \(FeatureFormat.fullDate(last))"
        }
        if let start = rule.earliestDay {
            let first = PregnancyCalculator.date(gestationalDay: start, dueDate: profile.dueDate)
            return "参考起始 \(FeatureFormat.fullDate(first)) · 截止日期请按医院确认"
        }
        return nil
    }

    static func sortDay(for item: CareItem, profile: PregnancyProfile?, today: LocalDay) -> LocalDay {
        if let scheduled = item.scheduledDate { return scheduled }
        if let profile, let start = rule(for: item, profile: profile)?.earliestDay {
            return PregnancyCalculator.date(gestationalDay: start, dueDate: profile.dueDate)
        }
        return today
    }

    static func status(for item: CareItem, profile: PregnancyProfile?, today: LocalDay) -> String {
        if item.completedDate != nil { return "已完成" }
        if item.isSkipped { return "已跳过" }
        if let date = item.scheduledDate {
            if let profile, let rule = rule(for: item, profile: profile),
               let start = rule.earliestDay, let end = rule.latestDay {
                let firstDay = PregnancyCalculator.date(gestationalDay: start, dueDate: profile.dueDate)
                let finalDay = PregnancyCalculator.date(gestationalDay: end, dueDate: profile.dueDate)
                if date < firstDay || date > finalDay { return "预约需核对" }
            }
            return date < today ? "预约待确认" : "已预约"
        }
        if let profile, let rule = rule(for: item, profile: profile), let end = rule.latestDay {
            let finalDay = PregnancyCalculator.date(gestationalDay: end, dueDate: profile.dueDate)
            if finalDay < today { return "窗口已过" }
        }
        return "待安排"
    }

    static func needsReview(_ item: CareItem, profile: PregnancyProfile?, today: LocalDay) -> Bool {
        let value = status(for: item, profile: profile, today: today)
        return value == "窗口已过" || value == "预约待确认" || value == "预约需核对"
    }
}

struct WeightEntrySheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    private let original: WeightEntry?
    @State private var day: Date
    @State private var weight: String

    init(entry: WeightEntry? = nil) {
        original = entry
        _day = State(initialValue: entry?.day.asDate() ?? Date())
        _weight = State(initialValue: FeatureFormat.input(entry?.kg))
    }

    private var parsedWeight: Double? {
        guard let value = FeatureFormat.decimal(weight), value > 0, value <= 1_000_000 else { return nil }
        return value
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker("测量日期", selection: $day, in: ...Date(), displayedComponents: .date)
                    HStack {
                        Text("体重")
                        Spacer()
                        TextField("例如 58.5", text: $weight)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .accessibilityLabel("体重，千克")
                            .accessibilityIdentifier("weight.kg")
                        Text("kg").foregroundStyle(.secondary)
                    }
                } footer: {
                    Text("尽量在相近时间和条件下测量，便于查看趋势。同一天再次保存，会更新该日体重记录。")
                }
                if !weight.isEmpty && parsedWeight == nil {
                    Text("请输入大于 0 的有效数字。")
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
                if let message = store.errorMessage {
                    Text(message).font(.footnote).foregroundStyle(.red)
                }
            }
            .navigationTitle("记录体重")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        guard let kg = parsedWeight else { return }
                        store.addWeight(WeightEntry(id: original?.id ?? UUID(), day: LocalDay(date: day), kg: kg))
                        if store.errorMessage == nil { dismiss() }
                    }
                    .disabled(parsedWeight == nil || store.storageBlocked)
                    .accessibilityIdentifier("weight.save")
                }
            }
            .onAppear {
                if original == nil, weight.isEmpty,
                   let existing = store.data.weights.first(where: { $0.day == LocalDay(date: day) }) {
                    weight = FeatureFormat.input(existing.kg)
                }
            }
        }
        .tint(AppTheme.accent)
    }
}

struct WeightHistorySheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var editingEntry: WeightEntry?
    @State private var deletingEntry: WeightEntry?
    @State private var showingAdd = false

    var body: some View {
        NavigationStack {
            List {
                if store.data.weights.isEmpty {
                    EmptyState(symbol: "scalemass", title: "还没有体重记录", message: "添加实际测量值，逐步观察变化。")
                }
                ForEach(store.data.weights.sorted { $0.day > $1.day }) { entry in
                    Button { editingEntry = entry } label: {
                        HStack {
                            Text(FeatureFormat.fullDate(entry.day)).foregroundStyle(.primary)
                            Spacer()
                            Text("\(FeatureFormat.number(entry.kg)) kg")
                                .font(.headline.monospacedDigit()).foregroundStyle(AppTheme.accent)
                        }
                        .padding(.vertical, 6)
                    }
                    .buttonStyle(.plain)
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) { deletingEntry = entry } label: { Label("删除", systemImage: "trash") }
                    }
                }
            }
            .navigationTitle("体重历史")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("完成") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingAdd = true } label: { Image(systemName: "plus") }.accessibilityLabel("添加体重")
                }
            }
            .sheet(isPresented: $showingAdd) { WeightEntrySheet() }
            .sheet(item: $editingEntry) { WeightEntrySheet(entry: $0) }
            .alert("删除这次体重记录？", isPresented: Binding(get: { deletingEntry != nil }, set: { if !$0 { deletingEntry = nil } })) {
                Button("取消", role: .cancel) { deletingEntry = nil }
                Button("删除", role: .destructive) {
                    if let id = deletingEntry?.id { store.deleteWeight(id: id) }
                    deletingEntry = nil
                }
            }
        }
        .tint(AppTheme.accent)
    }
}
