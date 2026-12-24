import SwiftUI
import BabyCore

struct RecipeLibrarySheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var showingAdd = false
    @State private var editingRecipe: Recipe?
    @State private var deletingRecipe: Recipe?
    @State private var search = ""

    private var recipes: [Recipe] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return store.data.recipes.filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        NavigationStack {
            List {
                if recipes.isEmpty {
                    EmptyState(symbol: "frying.pan", title: search.isEmpty ? "还没有菜谱" : "没有找到匹配菜谱",
                               message: "把常做的菜按配料和总份数保存下来，记录时只需填写吃掉了几份。")
                        .padding(.vertical, 15)
                }
                ForEach(recipes) { recipe in
                    Button { editingRecipe = recipe } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(recipe.name).font(.headline).foregroundStyle(.primary)
                                Spacer()
                                Text("共 \(FeatureFormat.number(recipe.totalServings)) 份")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Text("\(recipe.ingredients.count) 种配料")
                                .font(.subheadline).foregroundStyle(.secondary)
                            if !recipe.notes.isEmpty {
                                Text(recipe.notes).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                            }
                        }
                        .padding(.vertical, 5)
                    }
                    .buttonStyle(.plain)
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) { deletingRecipe = recipe } label: { Label("删除", systemImage: "trash") }
                    }
                }
            }
            .searchable(text: $search, prompt: "搜索菜谱")
            .navigationTitle("我的菜谱")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("完成") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingAdd = true } label: { Image(systemName: "plus") }
                        .accessibilityLabel("新建菜谱")
                        .accessibilityIdentifier("recipes.add")
                }
            }
            .sheet(isPresented: $showingAdd) { RecipeEditorSheet(recipe: nil) }
            .sheet(item: $editingRecipe) { RecipeEditorSheet(recipe: $0) }
            .alert("删除菜谱？", isPresented: Binding(get: { deletingRecipe != nil }, set: { if !$0 { deletingRecipe = nil } })) {
                Button("取消", role: .cancel) { deletingRecipe = nil }
                Button("删除", role: .destructive) {
                    if let id = deletingRecipe?.id { store.deleteRecipe(id: id) }
                    deletingRecipe = nil
                }
            } message: {
                Text("已记录的摄入会保留当时按份数分摊的快照。")
            }
        }
        .tint(AppTheme.accent)
    }
}

private struct RecipeEditorSheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    private let original: Recipe?
    @State private var name: String
    @State private var ingredients: [RecipeIngredient]
    @State private var totalServings: String
    @State private var notes: String
    @State private var source: String

    init(recipe: Recipe?) {
        original = recipe
        _name = State(initialValue: recipe?.name ?? "")
        _ingredients = State(initialValue: recipe?.ingredients ?? [])
        _totalServings = State(initialValue: FeatureFormat.input(recipe?.totalServings ?? 2))
        _notes = State(initialValue: recipe?.notes ?? "")
        _source = State(initialValue: recipe?.source ?? "")
    }

    private var parsedServings: Double? {
        guard let value = FeatureFormat.decimal(totalServings), value > 0, value <= 1_000_000 else { return nil }
        return value
    }

    private var valid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && name.count <= 160 && source.count <= 2000 && parsedServings != nil
            && !ingredients.isEmpty
            && ingredients.allSatisfy { $0.quantity.isFinite && $0.quantity > 0 && $0.quantity <= 1_000_000 }
    }

    private var preview: NutrientValues? {
        guard let servings = parsedServings else { return nil }
        return RecipeCalculator.nutrients(recipe: Recipe(id: UUID(), name: name,
                                                         ingredients: ingredients,
                                                         totalServings: servings),
                                          servings: 1)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("菜谱名称", text: $name)
                        .accessibilityIdentifier("recipe.name")
                    HStack {
                        Text("整道菜份数")
                        Spacer()
                        TextField("例如 2", text: $totalServings)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .accessibilityIdentifier("recipe.servings")
                        Text("份").foregroundStyle(.secondary)
                    }
                } header: {
                    Text("菜谱资料")
                } footer: {
                    Text("按配料总量平均分摊到每一份。烹调损失、实际用油和吃掉的比例需要你自己确认。")
                }
                Section {
                    ForEach($ingredients) { $ingredient in
                        ingredientRow($ingredient)
                    }
                    .onDelete { offsets in ingredients.remove(atOffsets: offsets) }
                    Button { addIngredient() } label: {
                        Label("添加配料", systemImage: "plus.circle")
                    }
                    .disabled(store.data.foods.isEmpty)
                    .accessibilityIdentifier("recipe.addIngredient")
                } header: {
                    Text("配料（按整道菜用量）")
                } footer: {
                    Text("配料从「我的常用食物」中选择，保存菜谱时会复制当时的成分资料。油、盐和调味料也请尽量列上。")
                }
                if store.data.foods.isEmpty {
                    Text("先在「我的常用食物」中按标签建立食材，再回来组合菜谱。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                if let preview {
                    Section("每份估计（按当前配料）") {
                        ForEach(NutrientKey.allCases, id: \.rawValue) { key in
                            if let value = preview[key] {
                                LabeledContent(key.title, value: "\(FeatureFormat.number(value)) \(key.unit)")
                            }
                        }
                        if NutrientKey.allCases.allSatisfy({ preview[$0] == nil }) {
                            Text("配料没有可用的营养成分，菜谱仍可保存。")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                }
                Section("备注与来源") {
                    TextField("做法、生熟状态等备注", text: $notes, axis: .vertical)
                        .lineLimit(2...4)
                        .accessibilityIdentifier("recipe.notes")
                    TextField("例如包装标签、菜谱书或自己常做的配方", text: $source, axis: .vertical)
                        .lineLimit(2...4)
                        .accessibilityIdentifier("recipe.source")
                }
                if !totalServings.isEmpty && parsedServings == nil {
                    Text("份数需要是大于 0 的有效数字。")
                        .font(.footnote).foregroundStyle(.red)
                }
                if let first = ingredients.first(where: { !($0.quantity > 0) }) {
                    Text("「\(first.food.name)」的用量需要是大于 0 的有效数字。")
                        .font(.footnote).foregroundStyle(.red)
                }
                if let message = store.errorMessage {
                    Text(message).font(.footnote).foregroundStyle(.red)
                }
            }
            .navigationTitle(original == nil ? "新建菜谱" : "编辑菜谱")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存", action: save)
                        .disabled(!valid || store.storageBlocked)
                        .accessibilityIdentifier("recipe.save")
                }
            }
        }
        .tint(AppTheme.accent)
    }

    private func ingredientRow(_ ingredient: Binding<RecipeIngredient>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker("配料", selection: Binding(
                get: { ingredient.wrappedValue.food.id },
                set: { newID in
                    guard let food = store.data.foods.first(where: { $0.id == newID }) else { return }
                    var copy = ingredient.wrappedValue
                    copy.food = food
                    copy.quantity = 100
                    ingredient.wrappedValue = copy
                }
            )) {
                ForEach(store.data.foods) { food in Text(food.name).tag(Optional(food.id)) }
            }
            HStack {
                Text("用量")
                Spacer()
                TextField("用量", value: ingredient.quantity, format: .number)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .accessibilityLabel("\(ingredient.wrappedValue.food.name)，用量")
                Text(ingredient.wrappedValue.food.unit.symbol).foregroundStyle(.secondary)
            }
        }
    }

    private func addIngredient() {
        guard let first = store.data.foods.first else { return }
        ingredients.append(RecipeIngredient(food: first, quantity: 100))
    }

    private func save() {
        guard valid, let servings = parsedServings else { return }
        let recipe = Recipe(id: original?.id ?? UUID(),
                            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                            ingredients: ingredients,
                            totalServings: servings,
                            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
                            source: source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                ? "手动录入；未提供菜谱来源" : source.trimmingCharacters(in: .whitespacesAndNewlines),
                            isExample: original?.isExample ?? false)
        store.addRecipe(recipe)
        if store.errorMessage == nil { dismiss() }
    }
}
