import Foundation

public enum DemoData {
    /// Illustrative UI fixtures, never a nutritional database or a real patient's record.
    public static func make(today: LocalDay = .today) -> AppData {
        let source = "标签示例（非真实食品数据）"
        let milk = FoodItem(name: "示例牛奶", unit: .milliliters,
                            nutrients: NutrientValues(energyKcal: 60, proteinG: 3.2, carbohydratesG: 4.8,
                                                       fatG: 3.1, calciumMg: 120),
                            source: source, isExample: true)
        let bread = FoodItem(name: "示例全麦面包", unit: .grams,
                             nutrients: NutrientValues(energyKcal: 250, proteinG: 9, carbohydratesG: 44,
                                                        fatG: 4, fiberG: 6),
                             source: source, isExample: true)
        let yogurt = FoodItem(name: "示例酸奶", unit: .grams,
                              nutrients: NutrientValues(energyKcal: 72, proteinG: 4, carbohydratesG: 9,
                                                         fatG: 2.2, calciumMg: 120),
                              source: source, isExample: true)
        let egg = FoodItem(name: "示例鸡蛋", unit: .grams,
                           nutrients: NutrientValues(energyKcal: 139, proteinG: 12.7,
                                                      fatG: 9.5, ironMg: 1.8),
                           source: source, isExample: true)
        let tomato = FoodItem(name: "示例番茄", unit: .grams,
                              nutrients: NutrientValues(energyKcal: 18, proteinG: 0.9,
                                                         carbohydratesG: 3.9, fiberG: 1.2),
                              source: source, isExample: true)
        let cookingOil = FoodItem(name: "示例食用油", unit: .grams,
                                  nutrients: NutrientValues(energyKcal: 884, fatG: 100),
                                  source: source, isExample: true)
        let eggTomato = Recipe(
            name: "示例番茄炒蛋",
            ingredients: [
                RecipeIngredient(food: egg, quantity: 120),
                RecipeIngredient(food: tomato, quantity: 200),
                RecipeIngredient(food: cookingOil, quantity: 10)
            ],
            totalServings: 2,
            notes: "菜谱示例：整道菜做 2 份，每份按总原料平均分摊。",
            source: "配料示例（非真实食品数据）",
            isExample: true
        )
        let dueDate = today.adding(days: 109)
        let profile = PregnancyProfile(dueDate: dueDate, prePregnancyWeightKg: 55,
                                       heightCm: 165, baselineEnergyKcal: 1800)
        var careItems = CareRuleCatalog.makeItems()
        for index in careItems.indices {
            switch careItems[index].ruleID {
            case "first-visit": careItems[index].completedDate = today.adding(days: -110)
            case "nt":
                careItems[index].completedDate = today.adding(days: -84)
                careItems[index].results = [
                    CheckupResult(day: today.adding(days: -84), item: "NT 厚度", valueText: "1.4",
                                  unit: "mm", reference: "按报告参考范围核对", notes: "结果示例，非真实检查记录")
                ]
            case "genetic-screening": careItems[index].completedDate = today.adding(days: -70)
            case "anatomy": careItems[index].scheduledDate = today.adding(days: 2)
            case "ogtt": careItems[index].scheduledDate = today.adding(days: 8)
            default: break
            }
        }
        let recipeFood = RecipeCalculator.servingFood(recipe: eggTomato)
        return AppData(
            profile: profile,
            careItems: careItems,
            foods: [milk, bread, yogurt, egg, tomato, cookingOil],
            intakes: [
                IntakeEntry(day: today, meal: .breakfast, food: milk, quantity: 250),
                IntakeEntry(day: today, meal: .breakfast, food: bread, quantity: 80),
                IntakeEntry(day: today, meal: .snack, food: yogurt, quantity: 150),
                IntakeEntry(day: today, meal: .dinner, food: recipeFood!, quantity: 1)
            ],
            weights: [
                WeightEntry(day: today.adding(days: -28), kg: 58.4),
                WeightEntry(day: today.adding(days: -21), kg: 58.7),
                WeightEntry(day: today.adding(days: -14), kg: 59.1),
                WeightEntry(day: today.adding(days: -7), kg: 59.4),
                WeightEntry(day: today, kg: 59.7)
            ],
            recipes: [eggTomato],
            isDemo: true
        )
    }
}
