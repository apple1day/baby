import BabyCore
import SwiftUI
import UIKit

struct SetupView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    private let editing: Bool
    @State private var datingSource: DatingSource
    @State private var dueDate: Date
    @State private var lastPeriod: Date
    @State private var referencePlan: ReferencePlan
    @State private var height: String
    @State private var preWeight: String
    @State private var baselineEnergy: String
    @State private var targets: [NutrientKey: String]
    @State private var validationMessage: String?
    @State private var showOptionalDetails = false
    @State private var showTargets = false

    init(profile: PregnancyProfile? = nil) {
        editing = profile != nil
        _datingSource = State(initialValue: profile?.datingSource ?? .clinician)
        _dueDate = State(initialValue: (profile?.dueDate ?? LocalDay.today.adding(days: 196)).asDate())
        _lastPeriod = State(initialValue: (profile?.lastMenstrualPeriod ?? LocalDay.today).asDate())
        _referencePlan = State(initialValue: profile?.referencePlan ?? .mainlandSingleton)
        _height = State(initialValue: Self.text(profile?.heightCm))
        _preWeight = State(initialValue: Self.text(profile?.prePregnancyWeightKg))
        _baselineEnergy = State(initialValue: Self.text(profile?.baselineEnergyKcal))
        var textValues: [NutrientKey: String] = [:]
        for key in NutrientKey.allCases { textValues[key] = Self.text(profile?.customTargets[key]) }
        _targets = State(initialValue: textValues)
    }

    var body: some View {
        NavigationStack {
            Form {
                if !editing {
                    Section {
                        VStack(alignment: .leading, spacing: 14) {
                            Image(systemName: "leaf.fill")
                                .font(.system(size: 34, weight: .light))
                                .foregroundStyle(AppTheme.accent)
                                .padding(16)
                                .background(AppTheme.sage, in: RoundedRectangle(cornerRadius: 22))
                                .accessibilityHidden(true)
                            Text("从今天，安心记录")
                                .font(.largeTitle.weight(.bold))
                            Text("孕期日历、饮食与产检安排。\n不用注册，也没有广告。")
                                .font(.body)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.vertical, 14)
                    }
                    .listRowBackground(Color.clear)
                }

                Section {
                    Picker("日期依据", selection: $datingSource) {
                        ForEach(DatingSource.allCases) { source in
                            Text(source.title).tag(source)
                        }
                    }
                    if datingSource == .clinician {
                        DatePicker("确认的预产期", selection: $dueDate, displayedComponents: .date)
                            .accessibilityIdentifier("profile.dueDate")
                    } else {
                        DatePicker("末次月经第一天", selection: $lastPeriod, in: ...Date(), displayedComponents: .date)
                            .accessibilityIdentifier("profile.lastPeriod")
                        LabeledContent("初估预产期") {
                            Text(PregnancyCalculator.estimatedDueDate(lastPeriod: LocalDay(date: lastPeriod)).rawValue)
                                .monospacedDigit()
                        }
                    }
                } header: {
                    Text("孕期时间")
                } footer: {
                    Text("请核对日期后保存。按末次月经推算属于初估；产检校正后，请切换为医生确认的预产期。")
                }

                Section {
                    Picker("参考计划", selection: $referencePlan) {
                        ForEach(ReferencePlan.allCases) { plan in
                            Text(plan.title).tag(plan)
                        }
                    }
                    .accessibilityIdentifier("profile.referencePlan")
                } header: {
                    Text("怎样安排产检")
                } footer: {
                    Text(referencePlan == .mainlandSingleton
                         ? "根据中国大陆单胎参考时间表生成待办。实际检查项目和预约以医院安排为准；多胎、特殊情况或在其他地区就诊，可选择「仅使用我的医嘱」。"
                         : "从空白产检计划开始，自行添加医院安排。应用仍会计算孕周和记录饮食，不自动套用中国大陆单胎参考。")
                }

                Section {
                    DisclosureGroup("身高、孕前体重与能量（可选）", isExpanded: $showOptionalDetails) {
                        numericRow("身高", unit: "cm", text: $height, identifier: "profile.height")
                        numericRow("孕前体重", unit: "kg", text: $preWeight, identifier: "profile.weight")
                        numericRow("孕前适宜能量", unit: "千卡/日", text: $baselineEnergy, identifier: "profile.baselineEnergy")
                        Text("能量请填写医生或营养师确认的孕前适宜值。选择单胎参考时，按孕期阶段增加 0 / 300 / 450 千卡；不填则不生成个人热量目标。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    DisclosureGroup("指定每日营养目标（可选）", isExpanded: $showTargets) {
                        ForEach(NutrientKey.allCases) { key in
                            numericRow(key.title, unit: key.unit, text: Binding(
                                get: { targets[key] ?? "" },
                                set: { targets[key] = $0 }
                            ), identifier: "profile.target.\(key.rawValue)")
                        }
                        Text("填写医生或营养师给出的每日总目标，优先于默认能量参考。空白表示未设置；叶酸仅填写已明确以 μg DFE 表示的目标。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("按需完善")
                } footer: {
                    Text("这些资料可以稍后在「我的」中补充。应用提供记录和参考，不据此判断营养缺乏或开具补充剂剂量。")
                }

                if let validationMessage {
                    Section {
                        Label(validationMessage, systemImage: "exclamationmark.circle")
                            .foregroundStyle(.red)
                            .font(.subheadline)
                            .accessibilityIdentifier("profile.validation")
                    }
                }

                Section {
                    Button(action: save) {
                        HStack {
                            Text(editing ? "保存档案" : "开始我的记录")
                            Spacer()
                            Image(systemName: "arrow.right")
                        }
                        .font(.headline)
                        .foregroundStyle(AppTheme.accent)
                        .padding(.vertical, 5)
                    }
                    .accessibilityIdentifier("onboarding.save")
                    if !editing {
                        Button {
                            store.loadDemo()
                        } label: {
                            Label("先看看演示", systemImage: "sparkles")
                        }
                        .accessibilityIdentifier("onboarding.demo")
                    }
                } footer: {
                    if !editing {
                        Text("真实记录仅保存在这台设备。请定期在「我的」中导出备份，卸载应用会删除本地记录。")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppTheme.canvas)
            .navigationTitle(editing ? "编辑档案" : "小芽")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if editing {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("取消") { dismiss() }
                    }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("收起键盘") {
                        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    }
                }
            }
        }
    }

    private func numericRow(_ title: String, unit: String, text: Binding<String>, identifier: String) -> some View {
        HStack {
            Text(title)
            Spacer(minLength: 12)
            TextField("未设置", text: text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(minWidth: 60, maxWidth: 130)
                .accessibilityLabel(title)
                .accessibilityIdentifier(identifier)
            Text(unit).font(.caption).foregroundStyle(.secondary)
        }
    }

    private func save() {
        validationMessage = nil
        do {
            let heightValue = try parseOptional(height, label: "身高")
            let weightValue = try parseOptional(preWeight, label: "孕前体重")
            let energyValue = try parseOptional(baselineEnergy, label: "孕前适宜能量")
            var targetValues = NutrientValues()
            for key in NutrientKey.allCases {
                targetValues[key] = try parseOptional(targets[key] ?? "", label: key.title)
            }
            let period = LocalDay(date: lastPeriod)
            let confirmedDueDate = datingSource == .lastPeriod
                ? PregnancyCalculator.estimatedDueDate(lastPeriod: period)
                : LocalDay(date: dueDate)
            let profile = PregnancyProfile(
                dueDate: confirmedDueDate,
                datingSource: datingSource,
                lastMenstrualPeriod: datingSource == .lastPeriod ? period : nil,
                referencePlan: referencePlan,
                prePregnancyWeightKg: weightValue,
                heightCm: heightValue,
                baselineEnergyKcal: energyValue,
                customTargets: targetValues
            )
            store.saveProfile(profile)
            if store.errorMessage == nil && editing { dismiss() }
        } catch {
            validationMessage = error.localizedDescription
        }
    }

    private func parseOptional(_ text: String, label: String) throws -> Double? {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if clean.isEmpty { return nil }
        guard let number = Double(clean), number.isFinite, number > 0, number <= 1_000_000 else {
            throw ProfileInputError.invalid(label)
        }
        return number
    }

    private static func text(_ number: Double?) -> String {
        guard let number else { return "" }
        return number.rounded() == number ? String(format: "%.0f", number) : String(number)
    }
}

private enum ProfileInputError: LocalizedError {
    case invalid(String)
    var errorDescription: String? {
        switch self {
        case .invalid(let label): return "请为「\(label)」填写有效的正数，或留空。小数使用英文句点。"
        }
    }
}
