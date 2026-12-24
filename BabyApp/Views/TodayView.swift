import SwiftUI
import Charts
import BabyCore

struct TodayView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showingWeight = false
    @State private var showingWeightHistory = false
    @State private var selectedCare: CareItem?

    private var todaysEntries: [IntakeEntry] {
        store.data.intakes.filter { $0.day == store.today }
    }

    private var nextCare: CareItem? {
        store.data.careItems.filter { $0.completedDate == nil && !$0.isSkipped }
            .sorted {
                CarePresentation.sortDay(for: $0, profile: store.profile, today: store.today)
                    < CarePresentation.sortDay(for: $1, profile: store.profile, today: store.today)
            }.first
    }

    private var recentWeights: [WeightEntry] {
        Array(store.data.weights.sorted { $0.day < $1.day }.suffix(14))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Text(store.today.asDate(), format: .dateTime.month().day().weekday(.wide))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    if let profile = store.profile {
                        pregnancyCard(profile)
                        careSection
                        nutritionCard(profile)
                        weightCard(profile)
                    } else {
                        EmptyState(symbol: "leaf", title: "从一份孕期档案开始", message: "设置预产期后，这里会整理你的日期、记录和近期事项。")
                    }
                    Text("每一条记录，都由你掌握。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, 16)
                }
                .padding(.horizontal, 20)
                .padding(.top, 4)
            }
            .background(AppTheme.canvas)
            .navigationTitle("小芽")
            .sheet(isPresented: $showingWeight) { WeightEntrySheet() }
            .sheet(isPresented: $showingWeightHistory) { WeightHistorySheet() }
            .sheet(item: $selectedCare) { CareEditorSheet(item: $0) }
        }
        .tint(AppTheme.accent)
    }

    private func pregnancyCard(_ profile: PregnancyProfile) -> some View {
        let gestation = PregnancyCalculator.gestationalDays(on: store.today, dueDate: profile.dueDate)
        let progress = min(max(Double(gestation) / 280, 0), 1)
        let daysRemaining = store.today.days(to: profile.dueDate)
        return AppCard {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .top, spacing: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("今天的旅程")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(AppTheme.accent)
                        Text(PregnancyCalculator.gestationalLabel(on: store.today, dueDate: profile.dueDate))
                            .font(.system(.largeTitle, design: .rounded, weight: .bold))
                            .minimumScaleFactor(0.7)
                            .accessibilityIdentifier("today.gestationalLabel")
                        if let stage = PregnancyCalculator.trimester(on: store.today, dueDate: profile.dueDate) {
                            FeatureBadge(title: [1: "孕早期", 2: "孕中期", 3: "孕晚期"][stage] ?? "孕期")
                        }
                    }
                    Spacer(minLength: 0)
                    ZStack {
                        Circle().stroke(AppTheme.sage.opacity(0.6), lineWidth: 8)
                        Circle().trim(from: 0, to: progress)
                            .stroke(AppTheme.accent, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                        Image(systemName: "leaf.fill")
                            .font(.system(size: 28, weight: .medium))
                            .foregroundStyle(AppTheme.accent)
                    }
                    .frame(width: 74, height: 74)
                    .accessibilityHidden(true)
                }
                Divider()
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("预产期").font(.caption).foregroundStyle(.secondary)
                        Text(FeatureFormat.fullDate(profile.dueDate)).font(.subheadline.weight(.semibold))
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 5) {
                        Text(profile.datingSource.title).font(.caption).foregroundStyle(.secondary)
                        Text(daysRemaining >= 0 ? "约还有 \(daysRemaining) 天" : "请按医院安排继续随访")
                            .font(.subheadline.weight(.medium))
                    }
                }
                Text("预产期是日期估计，实际分娩时间可能不同。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var careSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: "近期事项", subtitle: "把重要的时间留在心上")
            if let item = nextCare {
                Button { selectedCare = item } label: {
                    AppCard {
                        HStack(alignment: .top, spacing: 14) {
                            Image(systemName: "calendar.badge.clock")
                                .font(.title2)
                                .foregroundStyle(AppTheme.accent)
                                .frame(width: 42, height: 42)
                                .background(AppTheme.sage.opacity(0.45), in: RoundedRectangle(cornerRadius: 14))
                            VStack(alignment: .leading, spacing: 7) {
                                Text(item.title).font(.headline).foregroundStyle(.primary)
                                if let date = item.scheduledDate {
                                    Text("已预约 · \(FeatureFormat.fullDate(date))")
                                        .font(.subheadline).foregroundStyle(.secondary)
                                } else if let rule = CarePresentation.rule(for: item, profile: store.profile) {
                                    Text(rule.displayWindow).font(.subheadline).foregroundStyle(.secondary)
                                } else {
                                    Text("打开后记录医院安排")
                                        .font(.subheadline).foregroundStyle(.secondary)
                                }
                                FeatureBadge(title: CarePresentation.status(for: item, profile: store.profile, today: store.today),
                                             color: CarePresentation.needsReview(item, profile: store.profile, today: store.today) ? .orange : AppTheme.accent)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("近期事项，\(item.title)")
            } else {
                AppCard {
                    Label("目前没有待办，可以在“产检”中添加医院安排。", systemImage: "checkmark.circle")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func nutritionCard(_ profile: PregnancyProfile) -> some View {
        let totals = NutritionCalculator.totals(entries: todaysEntries)
        let target = PregnancyCalculator.energyTarget(on: store.today, profile: profile)
        return VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: "今日饮食", subtitle: "统计已记录的食物与补充剂")
            AppCard {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Label("已记录 \(todaysEntries.count) 笔", systemImage: "fork.knife")
                            .font(.subheadline.weight(.medium))
                        Spacer()
                        Text("摄入估计").font(.caption).foregroundStyle(.secondary)
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text(totals.values[.energyKcal].map { FeatureFormat.number($0, digits: 0) } ?? "—")
                            .font(.system(.largeTitle, design: .rounded, weight: .semibold))
                        Text("千卡").font(.subheadline).foregroundStyle(.secondary)
                        Spacer()
                        if let target {
                            VStack(alignment: .trailing, spacing: 4) {
                                Text("参考目标").font(.caption).foregroundStyle(.secondary)
                                Text("\(FeatureFormat.number(target, digits: 0)) 千卡").font(.subheadline.weight(.medium))
                            }
                        }
                    }
                    if totals.entryCount == 0 {
                        Text("在“饮食”中添加第一笔记录。没有记录的摄入量保持未知。")
                            .font(.footnote).foregroundStyle(.secondary)
                    } else {
                        Text("\(totals.knownCounts[.energyKcal, default: 0])/\(totals.entryCount) 笔含能量数据。记录不完整时，合计不代表全天摄入。")
                            .font(.footnote).foregroundStyle(.secondary)
                        let missing = NutritionCalculator.missingMeals(entries: todaysEntries)
                            .filter { [Meal.breakfast, .lunch, .dinner].contains($0) }
                        if !missing.isEmpty {
                            Text("\(missing.map(\.title).joined(separator: "、"))尚未记录，当前合计不代表全天摄入。")
                                .font(.footnote).foregroundStyle(AppTheme.accent)
                        }
                    }
                    if target == nil {
                        Text("需要对照目标时，可在“我的”中录入医生或营养师给出的能量方案。")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private func weightCard(_ profile: PregnancyProfile) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                SectionHeading(title: "体重记录", subtitle: "观察多次测量的变化")
                Spacer()
                Button { showingWeight = true } label: {
                    Label("记录", systemImage: "plus")
                        .font(.subheadline.weight(.semibold))
                }
                .accessibilityIdentifier("weight.add")
            }
            AppCard {
                VStack(alignment: .leading, spacing: 14) {
                    if let latest = recentWeights.last {
                        HStack(alignment: .firstTextBaseline) {
                            Text("\(FeatureFormat.number(latest.kg)) kg")
                                .font(.system(.title, design: .rounded, weight: .semibold))
                            Spacer()
                            Text(FeatureFormat.shortDate(latest.day)).font(.caption).foregroundStyle(.secondary)
                        }
                        if let start = profile.prePregnancyWeightKg {
                            let change = latest.kg - start
                            Text("较孕前 \(change >= 0 ? "+" : "")\(FeatureFormat.number(change)) kg")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                        if recentWeights.count > 1 {
                            Chart(recentWeights) { entry in
                                LineMark(x: .value("日期", entry.day.asDate()), y: .value("体重", entry.kg))
                                    .foregroundStyle(AppTheme.accent)
                                PointMark(x: .value("日期", entry.day.asDate()), y: .value("体重", entry.kg))
                                    .foregroundStyle(AppTheme.accent)
                            }
                            .chartYScale(domain: .automatic(includesZero: false))
                            .chartXAxis { AxisMarks(values: .automatic(desiredCount: 3)) }
                            .frame(height: 135)
                            .accessibilityLabel("最近 \(recentWeights.count) 次体重记录")
                        }
                    } else {
                        Label("还没有体重记录", systemImage: "scalemass")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                    if let range = PregnancyCalculator.weightGainRange(profile: profile) {
                        Text("当前参考模板的孕期总增重范围：\(FeatureFormat.number(range.lowerBound))–\(FeatureFormat.number(range.upperBound)) kg。用于趋势参考，不是每日增重要求。")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    if !store.data.weights.isEmpty {
                        Button { showingWeightHistory = true } label: {
                            HStack {
                                Text("查看与编辑全部记录")
                                Spacer()
                                Image(systemName: "arrow.right")
                            }
                            .font(.subheadline.weight(.medium))
                        }
                    }
                }
            }
        }
    }
}
