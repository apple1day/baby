import XCTest
@testable import BabyCore

final class NutritionTests: XCTestCase {
    private let today = LocalDay(rawValue: "2026-12-24")!

    func testLabelBasisAndActualPortionScaleTheIntake() {
        let food = FoodItem(name: "测试食品", unit: .milliliters,
                            nutrients: NutrientValues(energyKcal: 60, proteinG: 3.2, calciumMg: 120))
        let entry = IntakeEntry(day: today, meal: .breakfast, food: food, quantity: 250)
        XCTAssertEqual(entry.nutrients.energyKcal, 150)
        XCTAssertEqual(entry.nutrients.proteinG!, 8, accuracy: 0.000001)
        XCTAssertEqual(entry.nutrients.calciumMg, 300)
        XCTAssertNil(entry.nutrients.ironMg)
    }

    func testUnknownNutrientsStayUnknownAndCoverageIsTrackedIndependently() {
        let first = FoodItem(name: "有钙标签", nutrients: NutrientValues(proteinG: 4, calciumMg: 120))
        let second = FoodItem(name: "无钙标签", nutrients: NutrientValues(proteinG: 2))
        let entries = [
            IntakeEntry(day: today, meal: .breakfast, food: first, quantity: 150),
            IntakeEntry(day: today, meal: .lunch, food: second, quantity: 100)
        ]
        let result = NutritionCalculator.totals(entries: entries)
        XCTAssertEqual(result.entryCount, 2)
        XCTAssertEqual(result.values.proteinG, 8)
        XCTAssertEqual(result.knownCounts[.proteinG], 2)
        XCTAssertEqual(result.values.calciumMg, 180)
        XCTAssertEqual(result.knownCounts[.calciumMg], 1)
        XCTAssertNil(result.values.ironMg)
        XCTAssertEqual(result.knownCounts[.ironMg], 0)
    }

    func testActualZeroIsNotMissingAndEmptyDayIsNotZeroIntake() {
        let food = FoodItem(name: "标签为零", nutrients: NutrientValues(fatG: 0))
        let entry = IntakeEntry(day: today, meal: .snack, food: food, quantity: 100)
        let result = NutritionCalculator.totals(entries: [entry])
        XCTAssertEqual(result.values.fatG, 0)
        XCTAssertEqual(result.knownCounts[.fatG], 1)
        let empty = NutritionCalculator.totals(entries: [])
        XCTAssertNil(empty.values.fatG)
        XCTAssertEqual(empty.entryCount, 0)
    }

    func testSupplementPerServingValuesAreSummedWithoutInventingFolateConversion() {
        let supplement = FoodItem(name: "测试补充剂", kind: .supplement, unit: .serving,
                                  basisAmount: 1,
                                  nutrients: NutrientValues(calciumMg: 300, folateDFEMcg: 680),
                                  source: "测试标签明确标注DFE")
        let entry = IntakeEntry(day: today, meal: .snack, food: supplement, quantity: 1)
        XCTAssertEqual(entry.nutrients.calciumMg, 300)
        XCTAssertEqual(entry.nutrients.folateDFEMcg, 680)
        XCTAssertNil(entry.nutrients.energyKcal)
    }

    func testIntakeKeepsHistoricalNutritionSnapshotWhenLibraryFoodChanges() {
        var food = FoodItem(name: "原标签", nutrients: NutrientValues(proteinG: 4))
        let entry = IntakeEntry(day: today, meal: .breakfast, food: food, quantity: 100)
        food.nutrients.proteinG = 8
        food.name = "新标签"
        XCTAssertEqual(entry.food.name, "原标签")
        XCTAssertEqual(entry.nutrients.proteinG, 4)
    }

    func testInvalidScaleCannotProduceAnInfiniteDisplayValue() {
        let food = FoodItem(name: "测试", basisAmount: 0, nutrients: NutrientValues(energyKcal: 10))
        let entry = IntakeEntry(day: today, meal: .snack, food: food, quantity: 100)
        XCTAssertNil(entry.nutrients.energyKcal)
        XCTAssertNil(NutrientValues(proteinG: 1).scaled(by: .infinity).proteinG)
    }
}
