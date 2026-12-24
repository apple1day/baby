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
        let dueDate = today.adding(days: 109)
        let profile = PregnancyProfile(dueDate: dueDate, prePregnancyWeightKg: 55,
                                       heightCm: 165, baselineEnergyKcal: 1800)
        var careItems = CareRuleCatalog.makeItems()
        for index in careItems.indices {
            switch careItems[index].ruleID {
            case "first-visit": careItems[index].completedDate = today.adding(days: -110)
            case "nt": careItems[index].completedDate = today.adding(days: -84)
            case "genetic-screening": careItems[index].completedDate = today.adding(days: -70)
            case "anatomy": careItems[index].scheduledDate = today.adding(days: 2)
            case "ogtt": careItems[index].scheduledDate = today.adding(days: 8)
            default: break
            }
        }
        return AppData(
            profile: profile,
            careItems: careItems,
            foods: [milk, bread, yogurt],
            intakes: [
                IntakeEntry(day: today, meal: .breakfast, food: milk, quantity: 250),
                IntakeEntry(day: today, meal: .breakfast, food: bread, quantity: 80),
                IntakeEntry(day: today, meal: .snack, food: yogurt, quantity: 150)
            ],
            weights: [
                WeightEntry(day: today.adding(days: -28), kg: 58.4),
                WeightEntry(day: today.adding(days: -21), kg: 58.7),
                WeightEntry(day: today.adding(days: -14), kg: 59.1),
                WeightEntry(day: today.adding(days: -7), kg: 59.4),
                WeightEntry(day: today, kg: 59.7)
            ],
            isDemo: true
        )
    }
}
