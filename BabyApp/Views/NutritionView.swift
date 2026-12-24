import SwiftUI
import BabyCore

struct NutritionView: View {
    @EnvironmentObject private var store: AppStore
    @State private var selectedDate = Date()
    @State private var showingIntake = false
    @State private var showingFoods = false
    @State private var showingRecipes = false
    @State private var deletingEntry: IntakeEntry?
    @State private var editingEntry: IntakeEntry?

    private var selectedDay: LocalDay { LocalDay(date: selectedDate) }
    private var entries: [IntakeEntry] { store.data.intakes.filter { $0.day == selectedDay } }
    private let meals: [Meal] = [.breakfast, .lunch, .dinner, .snack]

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        Label("记录日期", systemImage: "calendar")
                            .font(.subheadline.weight(.medium))
                        Spacer()
                        DatePicker("记录日期", selection: $selectedDate, in: ...Date(), displayedComponents: .date)
                            .labelsHidden()
                            .accessibilityIdentifier("nutrition.day")
                    }
                    .padding(.vertical, 4)
                }
                Section {
                    nutritionSummary
                        .padding(.vertical, 6)
                } header: {
                    Text("按已记录内容估算")
                } footer: {
                    Text("空白营养值保持未知；少记一餐或一项成分，都可能使合计偏低。参考值用于饮食规划，不代表是否存在营养缺乏。")
                }
                if entries.isEmpty {
                    Section {
                        EmptyState(symbol: "fork.knife.circle", title: "给这一餐留个记录", message: "从常用食物选择份量，或按包装标签建立自己的食物资料。")
                            .padding(.vertical, 12)
                        Button { showingIntake = true } label: {
                            Label("添加饮食或补充剂", systemImage: "plus.circle.fill")
                                .font(.headline)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .padding(.vertical, 4)
                        }
                    }
                } else {
                    ForEach(meals, id: \.rawValue) { meal in
                        let mealEntries = entries.filter { $0.meal == meal }
                        if !mealEntries.isEmpty {
                            Section(meal.title) {
                                ForEach(mealEntries) { entry in
                                    Button { editingEntry = entry } label: { IntakeRow(entry: entry) }
                                        .buttonStyle(.plain)
                                        .accessibilityIdentifier("nutrition.row.\(entry.id.uuidString)")
                                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                            Button(role: .destructive) { deletingEntry = entry } label: {
                                                Label("删除", systemImage: "trash")
                                            }
                                        }
                                }
                            }
                        }
                    }
                }
                Section {
                    Button { showingFoods = true } label: {
                        HStack {
                            Label("我的常用食物", systemImage: "books.vertical")
                            Spacer()
                            Text("\(store.data.foods.count) 项").foregroundStyle(.secondary)
                            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                        }
                    }
                    Button { showingRecipes = true } label: {
                        HStack {
                            Label("我的菜谱", systemImage: "frying.pan")
                            Spacer()
                            Text("\(store.data.recipes.count) 项").foregroundStyle(.secondary)
                            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                        }
                    }
                    .accessibilityIdentifier("nutrition.recipes")
                } footer: {
                    Text("修改常用食物只影响之后的录入；历史摄入保留当时的成分和份量。菜谱保存时同样复制配料资料，之后改动不影响已记录的分摊结果。")
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppTheme.canvas)
            .navigationTitle("饮食手记")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingIntake = true } label: { Image(systemName: "plus") }
                        .accessibilityLabel("添加饮食或补充剂")
                        .accessibilityIdentifier("nutrition.add")
                }
            }
            .sheet(isPresented: $showingIntake) { IntakeEditorSheet(day: selectedDay) }
            .sheet(item: $editingEntry) { IntakeEditorSheet(day: $0.day, entry: $0) }
            .sheet(isPresented: $showingFoods) { FoodLibrarySheet() }
            .sheet(isPresented: $showingRecipes) { RecipeLibrarySheet() }
            .alert("删除这笔摄入记录？", isPresented: Binding(get: { deletingEntry != nil }, set: { if !$0 { deletingEntry = nil } })) {
                Button("取消", role: .cancel) { deletingEntry = nil }
                Button("删除", role: .destructive) {
                    if let id = deletingEntry?.id { store.deleteIntake(id: id) }
                    deletingEntry = nil
                }
            } message: {
                Text("当天合计会重新计算，常用食物资料会保留。")
            }
        }
        .tint(AppTheme.accent)
    }

    private var nutritionSummary: some View {
        let totals = NutritionCalculator.totals(entries: entries)
        let coverage = NutritionCalculator.mealCoverage(entries: entries)
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("共 \(entries.count) 笔记录").font(.subheadline.weight(.medium))
                Spacer()
                FeatureBadge(title: "估计摄入")
            }
            LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)], spacing: 16) {
                ForEach(NutrientKey.allCases, id: \.rawValue) { key in
                    NutrientSummaryTile(key: key, value: totals.values[key], knownCount: totals.knownCounts[key, default: 0],
                                        totalCount: totals.entryCount, target: target(for: key))
                }
            }
            if !entries.isEmpty {
                HStack(spacing: 8) {
                    ForEach(meals, id: \.rawValue) { meal in
                        let count = coverage[meal, default: 0]
                        Text(count > 0 ? "\(meal.title) \(count) 笔" : "\(meal.title) 未记录")
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .foregroundStyle(count > 0 ? AppTheme.accent : Color.secondary)
                            .background((count > 0 ? AppTheme.accent.opacity(0.1) : Color.secondary.opacity(0.08)),
                                        in: Capsule())
                            .accessibilityLabel(count > 0 ? "\(meal.title)，\(count) 笔记录" : "\(meal.title)，尚未记录")
                    }
                }
            }
        }
    }

    private func target(for key: NutrientKey) -> Double? {
        guard let profile = store.profile else { return nil }
        if key == .energyKcal { return PregnancyCalculator.energyTarget(on: selectedDay, profile: profile) }
        return profile.customTargets[key]
    }
}

private struct NutrientSummaryTile: View {
    let key: NutrientKey
    let value: Double?
    let knownCount: Int
    let totalCount: Int
    let target: Double?

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(key.title).font(.caption).foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value.map { FeatureFormat.number($0, digits: key == .energyKcal ? 0 : 1) } ?? "—")
                    .font(.system(.title3, design: .rounded, weight: .semibold))
                Text(key.unit).font(.caption).foregroundStyle(.secondary)
            }
            if totalCount == 0 {
                Text("未记录").font(.caption2).foregroundStyle(.secondary)
            } else {
                Text("\(knownCount)/\(totalCount) 笔有数据")
                    .font(.caption2).foregroundStyle(.secondary)
            }
            if let target, target > 0 {
                Text("参考 \(FeatureFormat.number(target)) \(key.unit)")
                    .font(.caption2).foregroundStyle(AppTheme.accent)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(AppTheme.canvas.opacity(0.8), in: RoundedRectangle(cornerRadius: 15))
        .accessibilityElement(children: .combine)
    }
}

private struct IntakeRow: View {
    let entry: IntakeEntry

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: entry.food.kind == .supplement ? "pills.fill" : "fork.knife")
                .font(.subheadline)
                .foregroundStyle(AppTheme.accent)
                .frame(width: 36, height: 36)
                .background(AppTheme.sage.opacity(0.4), in: RoundedRectangle(cornerRadius: 11))
            VStack(alignment: .leading, spacing: 5) {
                Text(entry.food.name).font(.headline)
                Text("\(FeatureFormat.number(entry.quantity)) \(entry.food.unit.symbol)")
                    .font(.subheadline).foregroundStyle(.secondary)
                if entry.food.kind == .supplement {
                    Text("补充剂 · 记录实际摄入")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if !entry.food.source.isEmpty {
                    Text(entry.food.source).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                }
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 4) {
                if let energy = entry.nutrients[.energyKcal] {
                    Text(FeatureFormat.number(energy, digits: 0)).font(.headline.monospacedDigit())
                    Text("千卡").font(.caption).foregroundStyle(.secondary)
                } else {
                    Text("能量未知").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 7)
    }
}

private enum IntakeSourceKind: String, CaseIterable, Identifiable {
    case food, recipe
    var id: Self { self }
    var title: String { self == .food ? "食物 / 补充剂" : "菜谱" }
}

private struct IntakeEditorSheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var date: Date
    @State private var meal: Meal = .breakfast
    @State private var sourceKind: IntakeSourceKind = .food
    @State private var selectedFoodID: UUID?
    @State private var selectedRecipeID: UUID?
    @State private var quantity = "100"
    @State private var showingFoodEditor = false
    @State private var showingRecipeEditor = false
    private let original: IntakeEntry?
    private let meals: [Meal] = [.breakfast, .lunch, .dinner, .snack]

    init(day: LocalDay, entry: IntakeEntry? = nil) {
        original = entry
        _date = State(initialValue: day.asDate())
        _meal = State(initialValue: entry?.meal ?? .breakfast)
        _selectedFoodID = State(initialValue: entry?.food.id)
        _quantity = State(initialValue: FeatureFormat.input(entry?.quantity ?? 100))
    }

    private var availableFoods: [FoodItem] {
        var choices = store.data.foods
        if let original {
            choices.removeAll { $0.id == original.food.id }
            choices.insert(original.food, at: 0)
        }
        return choices
    }
    private var selectedFood: FoodItem? { availableFoods.first { $0.id == selectedFoodID } }
    private var selectedRecipe: Recipe? { store.data.recipes.first { $0.id == selectedRecipeID } }
    private var parsedQuantity: Double? {
        guard let value = FeatureFormat.decimal(quantity), value > 0, value <= 1_000_000 else { return nil }
        return value
    }
    private var preview: NutrientValues? {
        if sourceKind == .recipe {
            guard let recipe = selectedRecipe, let amount = parsedQuantity else { return nil }
            return RecipeCalculator.nutrients(recipe: recipe, servings: amount)
        }
        guard let food = selectedFood, let amount = parsedQuantity, food.basisAmount > 0 else { return nil }
        return food.nutrients.scaled(by: amount / food.basisAmount)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("这一餐") {
                    DatePicker("记录日期", selection: $date, in: ...Date(), displayedComponents: .date)
                    Picker("餐次", selection: $meal) {
                        ForEach(meals, id: \.rawValue) { Text($0.title).tag($0) }
                    }
                }
                Section {
                    Picker("记录方式", selection: $sourceKind) {
                        ForEach(IntakeSourceKind.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    if sourceKind == .food {
                        if !availableFoods.isEmpty {
                            Picker("食物或补充剂", selection: $selectedFoodID) {
                                Text("请选择").tag(Optional<UUID>.none)
                                ForEach(availableFoods) { food in Text(food.name).tag(Optional(food.id)) }
                            }
                            .accessibilityIdentifier("nutrition.food")
                            .onChange(of: selectedFoodID) { _, _ in
                                if let food = selectedFood { quantity = food.unit == .serving ? "1" : "100" }
                            }
                        } else {
                            Text("先按标签建立一项常用食物，之后就可以直接选择份量。")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                        Button { showingFoodEditor = true } label: {
                            Label("新建食物 / 补充剂", systemImage: "plus.circle")
                        }
                        .accessibilityIdentifier("nutrition.newFood")
                    } else {
                        if !store.data.recipes.isEmpty {
                            Picker("菜谱", selection: $selectedRecipeID) {
                                Text("请选择").tag(Optional<UUID>.none)
                                ForEach(store.data.recipes) { recipe in
                                    Text("\(recipe.name)（共 \(FeatureFormat.number(recipe.totalServings)) 份）").tag(Optional(recipe.id))
                                }
                            }
                            .accessibilityIdentifier("nutrition.recipe")
                            .onChange(of: selectedRecipeID) { _, _ in
                                if selectedRecipe != nil { quantity = "1" }
                            }
                        } else {
                            Text("先建立一份菜谱，按配料和总份数保存后，记录时只需填写吃掉了几份。")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                        Button { showingRecipeEditor = true } label: {
                            Label("新建菜谱", systemImage: "plus.circle")
                        }
                        .accessibilityIdentifier("nutrition.newRecipe")
                    }
                    if original != nil {
                        Text("原食物使用记录当时的成分。修改份量后，会按同一份成分资料重新计算。")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                } header: { Text("选择资料") }
                if sourceKind == .food, let food = selectedFood {
                    Section {
                        HStack {
                            Text("实际摄入量")
                            Spacer()
                            TextField("数量", text: $quantity)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .accessibilityIdentifier("nutrition.quantity")
                            Text(food.unit.symbol).foregroundStyle(.secondary)
                        }
                        if !quantity.isEmpty && parsedQuantity == nil {
                            Text("请输入大于 0 的有效数字。")
                                .font(.footnote).foregroundStyle(.red)
                        }
                    } footer: {
                        Text("资料基准：每 \(FeatureFormat.number(food.basisAmount)) \(food.unit.symbol)。\(food.source)")
                    }
                    if let preview {
                        Section("本次摄入估计") {
                            ForEach(NutrientKey.allCases, id: \.rawValue) { key in
                                if let value = preview[key] {
                                    LabeledContent(key.title, value: "\(FeatureFormat.number(value)) \(key.unit)")
                                }
                            }
                            if NutrientKey.allCases.allSatisfy({ preview[$0] == nil }) {
                                Text("未填写营养成分，本次仍可记录名称和份量。")
                                    .font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                if sourceKind == .recipe, let recipe = selectedRecipe {
                    Section {
                        HStack {
                            Text("吃掉的份数")
                            Spacer()
                            TextField("数量", text: $quantity)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .accessibilityIdentifier("nutrition.quantity")
                            Text("份").foregroundStyle(.secondary)
                        }
                        if !quantity.isEmpty && parsedQuantity == nil {
                            Text("请输入大于 0 的有效数字。")
                                .font(.footnote).foregroundStyle(.red)
                        }
                    } footer: {
                        Text("菜谱按配料总量平均分摊到每份。\(recipe.source)")
                    }
                    if let preview {
                        Section("本次摄入估计") {
                            ForEach(NutrientKey.allCases, id: \.rawValue) { key in
                                if let value = preview[key] {
                                    LabeledContent(key.title, value: "\(FeatureFormat.number(value)) \(key.unit)")
                                }
                            }
                        }
                    }
                }
                if let message = store.errorMessage {
                    Text(message).font(.footnote).foregroundStyle(.red)
                }
            }
            .navigationTitle(original == nil ? "添加摄入记录" : "编辑摄入记录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存", action: save)
                        .disabled(saveDisabled || store.storageBlocked)
                        .accessibilityIdentifier("nutrition.save")
                }
            }
            .onAppear {
                applyDefaultSelection()
            }
            .onChange(of: sourceKind) { _, _ in
                applyDefaultSelection()
            }
            .sheet(isPresented: $showingFoodEditor) {
                FoodEditorSheet(food: nil) { food in
                    store.addFood(food)
                    guard store.errorMessage == nil else { return false }
                    selectedFoodID = food.id
                    quantity = food.unit == .serving ? "1" : "100"
                    return true
                }
            }
            .sheet(isPresented: $showingRecipeEditor) {
                RecipeLibrarySheet()
            }
        }
        .tint(AppTheme.accent)
    }

    private var saveDisabled: Bool {
        if sourceKind == .recipe { return selectedRecipe == nil || parsedQuantity == nil }
        return selectedFood == nil || parsedQuantity == nil
    }

    private func applyDefaultSelection() {
        if sourceKind == .recipe {
            if selectedRecipeID == nil, let first = store.data.recipes.first {
                selectedRecipeID = first.id
                quantity = "1"
            }
        } else if selectedFoodID == nil, let first = availableFoods.first {
            selectedFoodID = first.id
            quantity = first.unit == .serving ? "1" : "100"
        }
    }

    private func save() {
        guard let amount = parsedQuantity else { return }
        if sourceKind == .recipe {
            guard let recipe = selectedRecipe,
                  let food = RecipeCalculator.servingFood(recipe: recipe) else { return }
            store.addIntake(IntakeEntry(id: original?.id ?? UUID(), day: LocalDay(date: date),
                                        meal: meal, food: food, quantity: amount))
        } else {
            guard let food = selectedFood else { return }
            store.addIntake(IntakeEntry(id: original?.id ?? UUID(), day: LocalDay(date: date),
                                        meal: meal, food: food, quantity: amount))
        }
        if store.errorMessage == nil { dismiss() }
    }
}

private struct FoodLibrarySheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var showingAdd = false
    @State private var editingFood: FoodItem?
    @State private var deletingFood: FoodItem?
    @State private var search = ""

    private var foods: [FoodItem] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return store.data.foods.filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        NavigationStack {
            List {
                if foods.isEmpty {
                    EmptyState(symbol: "books.vertical", title: search.isEmpty ? "建立自己的常用食物" : "没有找到匹配项目",
                               message: "按包装标签或已核对的成分资料录入。补充剂也可以单独保存。")
                        .padding(.vertical, 15)
                }
                ForEach(foods) { food in
                    Button { editingFood = food } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(food.name).font(.headline).foregroundStyle(.primary)
                                Spacer()
                                Text(food.kind.title).font(.caption).foregroundStyle(.secondary)
                            }
                            Text("每 \(FeatureFormat.number(food.basisAmount)) \(food.unit.symbol)")
                                .font(.subheadline).foregroundStyle(.secondary)
                            Text(food.source).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                        }
                        .padding(.vertical, 5)
                    }
                    .buttonStyle(.plain)
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) { deletingFood = food } label: { Label("删除", systemImage: "trash") }
                    }
                }
            }
            .searchable(text: $search, prompt: "搜索常用食物")
            .navigationTitle("我的常用食物")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("完成") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingAdd = true } label: { Image(systemName: "plus") }
                        .accessibilityLabel("新建常用食物")
                }
            }
            .sheet(isPresented: $showingAdd) { FoodEditorSheet(food: nil, onSave: persist) }
            .sheet(item: $editingFood) { FoodEditorSheet(food: $0, onSave: persist) }
            .alert("删除常用食物？", isPresented: Binding(get: { deletingFood != nil }, set: { if !$0 { deletingFood = nil } })) {
                Button("取消", role: .cancel) { deletingFood = nil }
                Button("删除", role: .destructive) {
                    if let id = deletingFood?.id { store.deleteFood(id: id) }
                    deletingFood = nil
                }
            } message: { Text("已记录的历史摄入及其营养资料会保留。") }
        }
        .tint(AppTheme.accent)
    }

    private func persist(_ food: FoodItem) -> Bool {
        store.addFood(food)
        return store.errorMessage == nil
    }
}

private struct FoodEditorSheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let original: FoodItem?
    let onSave: (FoodItem) -> Bool
    @State private var name: String
    @State private var kind: IntakeKind
    @State private var unit: PortionUnit
    @State private var basis: String
    @State private var source: String
    @State private var inputs: [NutrientKey: String]
    private let units: [PortionUnit] = [.grams, .milliliters, .serving]

    init(food: FoodItem?, onSave: @escaping (FoodItem) -> Bool) {
        original = food
        self.onSave = onSave
        _name = State(initialValue: food?.name ?? "")
        _kind = State(initialValue: food?.kind ?? .food)
        _unit = State(initialValue: food?.unit ?? .grams)
        _basis = State(initialValue: FeatureFormat.input(food?.basisAmount ?? 100))
        _source = State(initialValue: food?.source ?? "")
        _inputs = State(initialValue: Dictionary(uniqueKeysWithValues: NutrientKey.allCases.map { ($0, FeatureFormat.input(food?.nutrients[$0])) }))
    }

    private var parsedBasis: Double? {
        guard let value = FeatureFormat.decimal(basis), value > 0, value <= 1_000_000 else { return nil }
        return value
    }

    private var invalidNutrients: [NutrientKey] {
        NutrientKey.allCases.filter { key in
            let text = (inputs[key] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if text.isEmpty { return false }
            guard let value = FeatureFormat.decimal(text) else { return true }
            return value < 0 || value > 1_000_000
        }
    }

    private var valid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && name.count <= 160 && source.count <= 1000 && parsedBasis != nil && invalidNutrients.isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("基本资料") {
                    TextField("食物或补充剂名称", text: $name)
                        .accessibilityIdentifier("food.name")
                    Picker("类别", selection: $kind) {
                        Text(IntakeKind.food.title).tag(IntakeKind.food)
                        Text(IntakeKind.supplement.title).tag(IntakeKind.supplement)
                    }
                    .onChange(of: kind) { _, value in
                        guard original == nil else { return }
                        unit = value == .supplement ? .serving : .grams
                        basis = value == .supplement ? "1" : "100"
                    }
                    Picker("计量单位", selection: $unit) {
                        ForEach(units, id: \.rawValue) { Text($0.title).tag($0) }
                    }
                    HStack {
                        Text("标签中的基准量")
                        Spacer()
                        TextField("100", text: $basis)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .accessibilityIdentifier("food.basis")
                        Text(unit.symbol).foregroundStyle(.secondary)
                    }
                }
                Section {
                    ForEach(NutrientKey.allCases, id: \.rawValue) { key in
                        HStack {
                            Text(key.title)
                            Spacer(minLength: 12)
                            TextField("未提供", text: Binding(get: { inputs[key] ?? "" }, set: { inputs[key] = $0 }))
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .accessibilityLabel("\(key.title)，\(key.unit)")
                                .accessibilityIdentifier("food.\(key.rawValue)")
                            Text(key.unit).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text("每 \(basis.isEmpty ? "—" : basis) \(unit.symbol) 的营养成分")
                } footer: {
                    Text("没有标注的成分请留空。叶酸仅填写明确标注为 µg DFE 的数值；普通 µg 叶酸不自动换算。补充剂按标签标注的营养素含量记录，不以整片重量代替。")
                }
                Section("来源说明") {
                    TextField("例如包装营养标签、资料名称；也可备注生重或熟重", text: $source, axis: .vertical)
                        .lineLimit(3...6)
                        .accessibilityIdentifier("food.source")
                }
                if let first = invalidNutrients.first {
                    Text("\(first.title)请输入大于或等于 0 的有效数字，未提供时请留空。")
                        .font(.footnote).foregroundStyle(.red)
                }
                if !basis.isEmpty && parsedBasis == nil {
                    Text("基准量需要是大于 0 的有效数字。")
                        .font(.footnote).foregroundStyle(.red)
                }
                if let message = store.errorMessage {
                    Text(message).font(.footnote).foregroundStyle(.red)
                }
            }
            .navigationTitle(original == nil ? "新建常用食物" : "编辑常用食物")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存", action: save)
                        .disabled(!valid || store.storageBlocked)
                        .accessibilityIdentifier("food.save")
                }
            }
        }
        .tint(AppTheme.accent)
    }

    private func save() {
        guard valid, let parsedBasis else { return }
        var nutrients = NutrientValues()
        for key in NutrientKey.allCases {
            let text = (inputs[key] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            nutrients[key] = text.isEmpty ? nil : FeatureFormat.decimal(text)
        }
        let cleanSource = source.trimmingCharacters(in: .whitespacesAndNewlines)
        let food = FoodItem(id: original?.id ?? UUID(), name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                            kind: kind, unit: unit, basisAmount: parsedBasis, nutrients: nutrients,
                            source: cleanSource.isEmpty ? "手动录入；未提供成分来源" : cleanSource,
                            isExample: original?.isExample ?? false)
        if onSave(food) { dismiss() }
    }
}
