import XCTest
@testable import BabyCore

final class RecipeTests: XCTestCase {
    private let today = LocalDay(rawValue: "2026-12-24")!

    private func makeRecipe(totalServings: Double = 2) -> Recipe {
        let egg = FoodItem(name: "测试鸡蛋", unit: .grams,
                           nutrients: NutrientValues(energyKcal: 139, proteinG: 12.7, fatG: 9.5))
        let tomato = FoodItem(name: "测试番茄", unit: .grams,
                              nutrients: NutrientValues(energyKcal: 18, carbohydratesG: 3.9))
        let oil = FoodItem(name: "测试食用油", unit: .grams,
                           nutrients: NutrientValues(energyKcal: 884, fatG: 100, calciumMg: 0))
        return Recipe(
            name: "测试炒菜",
            ingredients: [
                RecipeIngredient(food: egg, quantity: 120),
                RecipeIngredient(food: tomato, quantity: 200),
                RecipeIngredient(food: oil, quantity: 10)
            ],
            totalServings: totalServings,
            source: "测试配料"
        )
    }

    func testWholeDishSumsKnownIngredientsAndKeepsUnknownsUnknown() {
        let whole = RecipeCalculator.wholeDish(recipe: makeRecipe())
        // 139 * 1.2 + 18 * 2 + 884 * 0.1 = 166.8 + 36 + 88.4 = 291.2
        XCTAssertEqual(whole.energyKcal!, 291.2, accuracy: 0.000001)
        // 12.7 * 1.2 = 15.24
        XCTAssertEqual(whole.proteinG!, 15.24, accuracy: 0.000001)
        XCTAssertNil(whole.ironMg)
    }

    func testPerServingSplitsTheWholeDishEvenly() {
        let per = RecipeCalculator.perServing(recipe: makeRecipe(totalServings: 2))!
        XCTAssertEqual(per.energyKcal!, 145.6, accuracy: 0.000001)
        XCTAssertEqual(per.proteinG!, 7.62, accuracy: 0.000001)
        // Actual zero on the label stays zero after the split.
        XCTAssertEqual(per.calciumMg, 0)
    }

    func testEatenServingsScaleThePerServingValues() {
        let nutrients = RecipeCalculator.nutrients(recipe: makeRecipe(totalServings: 2), servings: 1.5)!
        XCTAssertEqual(nutrients.energyKcal!, 218.4, accuracy: 0.000001)
        XCTAssertNil(RecipeCalculator.nutrients(recipe: makeRecipe(), servings: 0))
        XCTAssertNil(RecipeCalculator.nutrients(recipe: makeRecipe(), servings: -1))
        XCTAssertNil(RecipeCalculator.nutrients(recipe: makeRecipe(), servings: .infinity))
    }

    func testUnusableYieldProducesNoEstimate() {
        XCTAssertNil(RecipeCalculator.perServing(recipe: makeRecipe(totalServings: 0)))
        XCTAssertNil(RecipeCalculator.perServing(recipe: makeRecipe(totalServings: .nan)))
        XCTAssertNil(RecipeCalculator.servingFood(recipe: makeRecipe(totalServings: 0)))
    }

    func testServingFoodIsAHistoricalSnapshotIndependentOfLaterEdits() {
        var recipe = makeRecipe()
        let food = RecipeCalculator.servingFood(recipe: recipe)!
        let intake = IntakeEntry(day: today, meal: .lunch, food: food, quantity: 1)
        recipe.ingredients[0].quantity = 500
        recipe.name = "改过的菜"
        XCTAssertEqual(food.name, "测试炒菜")
        XCTAssertEqual(food.unit, .serving)
        XCTAssertEqual(food.basisAmount, 1)
        XCTAssertEqual(intake.nutrients.energyKcal!, 145.6, accuracy: 0.000001)
        XCTAssertEqual(food.isExample, recipe.isExample)
    }

    func testRecipesRoundTripThroughBackup() throws {
        var data = AppData()
        data.recipes = [makeRecipe()]
        let restored = try BackupCodec.decode(BackupCodec.encode(data))
        XCTAssertEqual(restored, data)
    }

    func testBackupWithoutRecipeAndResultKeysDecodesWithEmptyDefaults() throws {
        // A backup written by 0.1.0: same v1 fields, no "recipes"/"results" keys.
        let legacy = """
        {
          "careItems" : [
            {
              "id" : "A1B2C3D4-0000-0000-0000-000000000001",
              "isSkipped" : false,
              "notes" : "",
              "title" : "旧版事项"
            }
          ],
          "foods" : [],
          "intakes" : [],
          "isDemo" : false,
          "profile" : null,
          "remindersEnabled" : false,
          "schemaVersion" : 1,
          "weights" : []
        }
        """
        let restored = try BackupCodec.decode(Data(legacy.utf8))
        XCTAssertTrue(restored.recipes.isEmpty)
        XCTAssertTrue(restored.careItems.allSatisfy { $0.results.isEmpty })
        XCTAssertEqual(restored.careItems.first?.title, "旧版事项")
    }

    func testInvalidRecipesAreRejectedBeforeWriting() throws {
        var data = AppData()
        data.recipes = [makeRecipe(totalServings: 0)]
        XCTAssertThrowsError(try BackupCodec.encode(data))
        data.recipes = [makeRecipe(totalServings: -3)]
        XCTAssertThrowsError(try BackupCodec.encode(data))

        var recipe = makeRecipe()
        recipe.ingredients[0].quantity = 0
        data.recipes = [recipe]
        XCTAssertThrowsError(try BackupCodec.encode(data))

        recipe = makeRecipe()
        recipe.ingredients.append(recipe.ingredients[0])
        data.recipes = [recipe]
        XCTAssertThrowsError(try BackupCodec.encode(data))

        data.recipes = [makeRecipe()]
        data.recipes.append(data.recipes[0])
        XCTAssertThrowsError(try BackupCodec.encode(data))

        var renamed = makeRecipe()
        renamed.name = "   "
        data.recipes = [renamed]
        XCTAssertThrowsError(try BackupCodec.encode(data))
    }

    func testDemoRecipesCannotBeReclassifiedAsPersonalData() {
        var data = DemoData.make(today: today)
        data.isDemo = false
        XCTAssertThrowsError(try BackupCodec.encode(data))
    }

    func testCheckupResultsAreValidatedAndRoundTrip() throws {
        var data = AppData()
        data.careItems = [CareItem(title: "NT", results: [
            CheckupResult(day: today, item: "NT 厚度", valueText: "1.4", unit: "mm",
                          reference: "按报告参考范围核对")
        ])]
        let restored = try BackupCodec.decode(BackupCodec.encode(data))
        XCTAssertEqual(restored.careItems.first?.results.first?.display, "1.4 mm")

        data.careItems[0].results.append(data.careItems[0].results[0])
        XCTAssertThrowsError(try BackupCodec.encode(data))

        data.careItems[0].results = [CheckupResult(day: today, item: "  ")]
        XCTAssertThrowsError(try BackupCodec.encode(data))

        data.careItems[0].results = [CheckupResult(day: LocalDay(rawValue: "1800-01-01")!, item: "血红蛋白")]
        XCTAssertThrowsError(try BackupCodec.encode(data))
    }

    func testMealCoverageDistinguishesRecordedMealsFromEmptyOnes() {
        let milk = FoodItem(name: "测试牛奶", unit: .milliliters, nutrients: NutrientValues(energyKcal: 60))
        let entries = [
            IntakeEntry(day: today, meal: .breakfast, food: milk, quantity: 250)
        ]
        let coverage = NutritionCalculator.mealCoverage(entries: entries)
        XCTAssertEqual(coverage[.breakfast], 1)
        XCTAssertEqual(coverage[.lunch], 0)
        XCTAssertEqual(coverage[.dinner], 0)
        XCTAssertEqual(coverage[.snack], 0)
        XCTAssertEqual(NutritionCalculator.missingMeals(entries: entries), [.lunch, .dinner, .snack])
    }
}
