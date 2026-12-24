import SwiftUI
import BabyCore

struct CarePlanView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showingAdd = false
    @State private var selectedItem: CareItem?
    @State private var deletingItem: CareItem?
    @State private var showAll = false

    private var items: [CareItem] {
        store.data.careItems
            .filter { showAll || ($0.completedDate == nil && !$0.isSkipped) }
            .sorted {
                let firstDone = $0.completedDate != nil || $0.isSkipped
                let secondDone = $1.completedDate != nil || $1.isSkipped
                if firstDone != secondDone { return !firstDone }
                return CarePresentation.sortDay(for: $0, profile: store.profile, today: store.today)
                    < CarePresentation.sortDay(for: $1, profile: store.profile, today: store.today)
            }
    }

    private var completedCount: Int { store.data.careItems.filter { $0.completedDate != nil }.count }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Image(systemName: "calendar.badge.checkmark")
                                .font(.title2).foregroundStyle(AppTheme.accent)
                            Spacer()
                            Text("已完成 \(completedCount) 项")
                                .font(.subheadline.weight(.medium))
                        }
                        Text(store.profile?.referencePlan == .mainlandSingleton ? "中国大陆单胎参考计划" : "我的医院安排")
                            .font(.headline)
                        Text(store.profile?.referencePlan == .mainlandSingleton
                             ? "孕周窗口用于规划。记录医院实际预约后，以预约和医嘱为准。"
                             : "添加医院安排的检查与复诊，逐项记录时间和完成情况。")
                            .font(.footnote).foregroundStyle(.secondary)
                        Picker("事项范围", selection: $showAll) {
                            Text("待办").tag(false)
                            Text("全部").tag(true)
                        }
                        .pickerStyle(.segmented)
                    }
                    .padding(.vertical, 8)
                }
                Section {
                    if items.isEmpty {
                        EmptyState(symbol: "calendar", title: showAll ? "还没有产检事项" : "暂时没有待办",
                                   message: "点击右上角加号，添加医院安排。已完成或跳过的记录可在“全部”查看。")
                            .padding(.vertical, 16)
                    }
                    ForEach(items) { item in
                        Button { selectedItem = item } label: {
                            CareItemRow(item: item)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("care.row.\(item.id.uuidString)")
                        .swipeActions(edge: .leading, allowsFullSwipe: false) {
                            Button {
                                var updated = item
                                updated.completedDate = item.completedDate == nil ? store.today : nil
                                updated.isSkipped = false
                                store.saveCareItem(updated)
                            } label: {
                                Label(item.completedDate == nil ? "完成" : "恢复待办", systemImage: item.completedDate == nil ? "checkmark" : "arrow.uturn.backward")
                            }
                            .tint(AppTheme.accent)
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) { deletingItem = item } label: {
                                Label("删除", systemImage: "trash")
                            }
                        }
                    }
                } footer: {
                    Text("检查窗口已过时，请向医院确认下一步。App 不会自动顺延检查或替你预约。")
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppTheme.canvas)
            .navigationTitle("产检计划")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingAdd = true } label: { Image(systemName: "plus") }
                        .accessibilityLabel("添加产检事项")
                        .accessibilityIdentifier("care.add")
                }
            }
            .sheet(isPresented: $showingAdd) { CareEditorSheet(item: nil) }
            .sheet(item: $selectedItem) { CareEditorSheet(item: $0) }
            .alert("删除这项记录？", isPresented: Binding(get: { deletingItem != nil }, set: { if !$0 { deletingItem = nil } })) {
                Button("取消", role: .cancel) { deletingItem = nil }
                Button("删除", role: .destructive) {
                    if let id = deletingItem?.id { store.deleteCareItem(id: id) }
                    deletingItem = nil
                }
            } message: {
                Text("这会移除该事项及其预约和完成记录。若只是本次不适用，可以打开事项并标记为跳过。")
            }
        }
        .tint(AppTheme.accent)
    }
}

private struct CareItemRow: View {
    @EnvironmentObject private var store: AppStore
    let item: CareItem

    private var rule: CareRule? { CarePresentation.rule(for: item, profile: store.profile) }

    var body: some View {
        HStack(alignment: .top, spacing: 13) {
            Image(systemName: item.completedDate != nil ? "checkmark.circle.fill" : (item.isSkipped ? "minus.circle" : "circle"))
                .font(.title3)
                .foregroundStyle(item.completedDate != nil ? AppTheme.accent : Color.secondary)
                .padding(.top, 3)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 8) {
                Text(item.title).font(.headline).foregroundStyle(.primary)
                if let date = item.scheduledDate {
                    Label("预约 \(FeatureFormat.fullDate(date))", systemImage: "calendar")
                        .font(.subheadline).foregroundStyle(AppTheme.accent)
                }
                if let rule {
                    Text(rule.displayWindow).font(.subheadline).foregroundStyle(.secondary)
                }
                if let window = CarePresentation.window(for: item, profile: store.profile) {
                    Text(window).font(.caption).foregroundStyle(.secondary)
                }
                if let completed = item.completedDate {
                    Text("完成于 \(FeatureFormat.fullDate(completed))")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if !item.notes.isEmpty {
                    Text(item.notes).font(.footnote).foregroundStyle(.secondary).lineLimit(2)
                }
                if !item.results.isEmpty {
                    Label("\(item.results.count) 项检查结果", systemImage: "doc.text")
                        .font(.caption).foregroundStyle(AppTheme.accent)
                }
                FeatureBadge(title: CarePresentation.status(for: item, profile: store.profile, today: store.today),
                             color: CarePresentation.needsReview(item, profile: store.profile, today: store.today) ? .orange : AppTheme.accent)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary).padding(.top, 5)
        }
        .padding(.vertical, 9)
    }
}

struct CareEditorSheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    private let original: CareItem?
    @State private var title: String
    @State private var notes: String
    @State private var hasAppointment: Bool
    @State private var scheduledDate: Date
    @State private var completed: Bool
    @State private var completedDate: Date
    @State private var skipped: Bool
    @State private var results: [CheckupResult]
    @State private var editingResult: CheckupResult?
    @State private var showingResultEditor = false

    init(item: CareItem?) {
        original = item
        _title = State(initialValue: item?.title ?? "")
        _notes = State(initialValue: item?.notes ?? "")
        _hasAppointment = State(initialValue: item?.scheduledDate != nil)
        _scheduledDate = State(initialValue: item?.scheduledDate?.asDate() ?? Date())
        _completed = State(initialValue: item?.completedDate != nil)
        _completedDate = State(initialValue: item?.completedDate?.asDate() ?? Date())
        _skipped = State(initialValue: item?.isSkipped ?? false)
        _results = State(initialValue: item?.results ?? [])
    }

    private var rule: CareRule? {
        guard let original else { return nil }
        return CarePresentation.rule(for: original, profile: store.profile)
    }

    private var valid: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && title.count <= 160 && notes.count <= 2000
    }

    private var appointmentOutsideWindow: Bool {
        guard hasAppointment, let profile = store.profile, let rule,
              let start = rule.earliestDay, let end = rule.latestDay else { return false }
        let selected = LocalDay(date: scheduledDate)
        return selected < PregnancyCalculator.date(gestationalDay: start, dueDate: profile.dueDate)
            || selected > PregnancyCalculator.date(gestationalDay: end, dueDate: profile.dueDate)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("事项") {
                    TextField("检查或复诊名称", text: $title)
                        .accessibilityIdentifier("care.title")
                    TextField("医院、医生要求或需要携带的资料", text: $notes, axis: .vertical)
                        .lineLimit(3...7)
                        .accessibilityIdentifier("care.notes")
                }
                Section {
                    Toggle("已确认预约日期", isOn: $hasAppointment)
                    if hasAppointment {
                        DatePicker("实际预约", selection: $scheduledDate, displayedComponents: .date)
                    }
                    if appointmentOutsideWindow {
                        Label("这个日期超出参考窗口，请与医院核对实际安排。", systemImage: "exclamationmark.circle")
                            .font(.footnote).foregroundStyle(.orange)
                    }
                } footer: {
                    Text("记录医院已经确认的日期。修改预产期后，这个实际预约日期会保留，供你核对。")
                }
                Section("记录状态") {
                    Toggle("已完成", isOn: $completed)
                        .onChange(of: completed) { _, value in if value { skipped = false } }
                    if completed {
                        DatePicker("完成日期", selection: $completedDate, in: ...Date(), displayedComponents: .date)
                    }
                    Toggle("本次跳过 / 不适用", isOn: $skipped)
                        .onChange(of: skipped) { _, value in if value { completed = false } }
                }
                Section {
                    ForEach(results) { result in
                        Button { editingResult = result } label: {
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: "doc.text")
                                    .font(.subheadline).foregroundStyle(AppTheme.accent)
                                    .frame(width: 28, height: 28)
                                    .background(AppTheme.sage.opacity(0.4), in: RoundedRectangle(cornerRadius: 8))
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(result.item).font(.subheadline.weight(.medium)).foregroundStyle(.primary)
                                    Text("\(result.display) · \(FeatureFormat.shortDate(result.day))")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
                            }
                            .padding(.vertical, 4)
                        }
                        .buttonStyle(.plain)
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) {
                                results.removeAll { $0.id == result.id }
                            } label: {
                                Label("删除", systemImage: "trash")
                            }
                        }
                    }
                    Button { showingResultEditor = true } label: {
                        Label("添加检查结果", systemImage: "plus.circle")
                    }
                    .accessibilityIdentifier("care.addResult")
                } header: {
                    Text("检查结果")
                } footer: {
                    Text("只记录报告上实际写下的内容，例如超声数值、化验结果和报告的参考范围。应用不会据此判断健康状况。")
                }
                if let rule {
                    Section("参考窗口") {
                        Text(rule.displayWindow).font(.headline)
                        if let original, let window = CarePresentation.window(for: original, profile: store.profile) {
                            Text(window).font(.subheadline).foregroundStyle(.secondary)
                        }
                        Text(rule.details).font(.footnote).foregroundStyle(.secondary)
                        if let source = CareRuleCatalog.sources.first(where: { $0.id == rule.sourceID }) {
                            DisclosureGroup("查看依据与版本") {
                                VStack(alignment: .leading, spacing: 9) {
                                    Text(source.title).font(.subheadline.weight(.medium))
                                    Text("\(source.organization) · \(source.version)").font(.caption).foregroundStyle(.secondary)
                                    Text(source.summary).font(.footnote).foregroundStyle(.secondary)
                                    if let url = URL(string: source.url) {
                                        Link("打开原始资料", destination: url).font(.subheadline)
                                    }
                                }
                                .padding(.vertical, 5)
                            }
                        }
                    }
                }
                if let message = store.errorMessage {
                    Text(message).font(.footnote).foregroundStyle(.red)
                }
            }
            .navigationTitle(original == nil ? "添加产检事项" : "产检记录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存", action: save)
                        .disabled(!valid || store.storageBlocked)
                        .accessibilityIdentifier("care.save")
                }
            }
            .sheet(isPresented: $showingResultEditor) {
                CheckupResultEditorSheet(day: completedDate, onSave: { result in
                    results.append(result)
                })
            }
            .sheet(item: $editingResult) { result in
                CheckupResultEditorSheet(result: result, onSave: { updated in
                    if let index = results.firstIndex(where: { $0.id == updated.id }) {
                        results[index] = updated
                    }
                })
            }
        }
        .tint(AppTheme.accent)
    }

    private func save() {
        guard valid else { return }
        let item = CareItem(id: original?.id ?? UUID(), ruleID: original?.ruleID,
                            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                            scheduledDate: hasAppointment ? LocalDay(date: scheduledDate) : nil,
                            completedDate: completed ? LocalDay(date: completedDate) : nil,
                            isSkipped: skipped, notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
                            results: results)
        store.saveCareItem(item)
        if store.errorMessage == nil { dismiss() }
    }
}

private struct CheckupResultEditorSheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    private let original: CheckupResult?
    private let onSave: (CheckupResult) -> Void
    @State private var day: Date
    @State private var item: String
    @State private var valueText: String
    @State private var unit: String
    @State private var reference: String
    @State private var notes: String

    init(day: Date = Date(), result: CheckupResult? = nil, onSave: @escaping (CheckupResult) -> Void) {
        original = result
        self.onSave = onSave
        _day = State(initialValue: result?.day.asDate() ?? day)
        _item = State(initialValue: result?.item ?? "")
        _valueText = State(initialValue: result?.valueText ?? "")
        _unit = State(initialValue: result?.unit ?? "")
        _reference = State(initialValue: result?.reference ?? "")
        _notes = State(initialValue: result?.notes ?? "")
    }

    private var valid: Bool {
        !item.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && item.count <= 200 && valueText.count <= 400 && unit.count <= 100
            && reference.count <= 1000 && notes.count <= 2000
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("报告内容") {
                    TextField("检查项目，例如血红蛋白、NT 厚度", text: $item)
                        .accessibilityIdentifier("result.item")
                    DatePicker("检查日期", selection: $day, in: ...Date(), displayedComponents: .date)
                }
                Section {
                    HStack {
                        TextField("结果数值或描述", text: $valueText)
                            .accessibilityIdentifier("result.value")
                        TextField("单位", text: $unit)
                            .frame(maxWidth: 110)
                            .accessibilityIdentifier("result.unit")
                    }
                    TextField("报告上的参考范围或结论", text: $reference)
                        .accessibilityIdentifier("result.reference")
                    TextField("备注", text: $notes, axis: .vertical)
                        .lineLimit(2...4)
                        .accessibilityIdentifier("result.notes")
                } footer: {
                    Text("按报告原文记录，例如数值 112、单位 g/L、参考范围 110～160。数值缺失时也可以只记描述。")
                }
                if let message = store.errorMessage {
                    Text(message).font(.footnote).foregroundStyle(.red)
                }
            }
            .navigationTitle(original == nil ? "添加检查结果" : "编辑检查结果")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        onSave(CheckupResult(id: original?.id ?? UUID(), day: LocalDay(date: day),
                                             item: item.trimmingCharacters(in: .whitespacesAndNewlines),
                                             valueText: valueText.trimmingCharacters(in: .whitespacesAndNewlines),
                                             unit: unit.trimmingCharacters(in: .whitespacesAndNewlines),
                                             reference: reference.trimmingCharacters(in: .whitespacesAndNewlines),
                                             notes: notes.trimmingCharacters(in: .whitespacesAndNewlines)))
                        dismiss()
                    }
                    .disabled(!valid || store.storageBlocked)
                    .accessibilityIdentifier("result.save")
                }
            }
        }
        .tint(AppTheme.accent)
    }
}
