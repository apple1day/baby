import Foundation

/// One ingredient inside a recipe. The food value is a snapshot taken when the
/// recipe is saved, so editing the food library later never rewrites the recipe.
public struct RecipeIngredient: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var food: FoodItem
    public var quantity: Double

    public init(id: UUID = UUID(), food: FoodItem, quantity: Double) {
        self.id = id
        self.food = food
        self.quantity = quantity
    }

    /// Nutrients this ingredient contributes to the whole dish.
    public var nutrients: NutrientValues {
        guard food.basisAmount.isFinite, food.basisAmount > 0,
              quantity.isFinite, quantity > 0 else { return NutrientValues() }
        return food.nutrients.scaled(by: quantity / food.basisAmount)
    }
}

public struct Recipe: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    public var ingredients: [RecipeIngredient]
    public var totalServings: Double
    public var notes: String
    public var source: String
    public var isExample: Bool

    public init(id: UUID = UUID(), name: String, ingredients: [RecipeIngredient] = [],
                totalServings: Double = 1, notes: String = "",
                source: String = "手动录入", isExample: Bool = false) {
        self.id = id
        self.name = name
        self.ingredients = ingredients
        self.totalServings = totalServings
        self.notes = notes
        self.source = source
        self.isExample = isExample
    }
}

public enum RecipeCalculator {
    /// Whole-dish totals across all ingredients. Unknown values stay unknown.
    public static func wholeDish(recipe: Recipe) -> NutrientValues {
        var sum = NutrientValues()
        for ingredient in recipe.ingredients {
            let values = ingredient.nutrients
            for key in NutrientKey.allCases {
                guard let value = values[key] else { continue }
                let newValue = (sum[key] ?? 0) + value
                guard newValue.isFinite else { continue }
                sum[key] = newValue
            }
        }
        return sum
    }

    /// Nutrients of one serving. Returns nil when the yield is unusable.
    public static func perServing(recipe: Recipe) -> NutrientValues? {
        guard recipe.totalServings.isFinite, recipe.totalServings > 0 else { return nil }
        let whole = wholeDish(recipe: recipe)
        var result = NutrientValues()
        for key in NutrientKey.allCases {
            guard let value = whole[key] else { continue }
            let per = value / recipe.totalServings
            if per.isFinite { result[key] = per }
        }
        return result
    }

    /// Nutrients for the eaten amount, split evenly from the whole dish.
    public static func nutrients(recipe: Recipe, servings: Double) -> NutrientValues? {
        guard let per = perServing(recipe: recipe) else { return nil }
        guard servings.isFinite, servings > 0 else { return nil }
        return per.scaled(by: servings)
    }

    /// A snapshot food item describing one serving, so intake records keep the
    /// values from recording time even when the recipe changes later.
    public static func servingFood(recipe: Recipe) -> FoodItem? {
        guard let per = perServing(recipe: recipe) else { return nil }
        return FoodItem(name: recipe.name, kind: .food, unit: .serving, basisAmount: 1,
                        nutrients: per, source: recipe.source, isExample: recipe.isExample)
    }
}
