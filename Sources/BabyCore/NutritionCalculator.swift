import Foundation

public struct NutritionTotals: Equatable, Sendable {
    public var values: NutrientValues
    public var knownCounts: [NutrientKey: Int]
    public var entryCount: Int

    public init(values: NutrientValues, knownCounts: [NutrientKey: Int], entryCount: Int) {
        self.values = values
        self.knownCounts = knownCounts
        self.entryCount = entryCount
    }
}

public enum NutritionCalculator {
    /// Sum only known data. Coverage is per nutrient, not a claim the whole day was recorded.
    public static func totals(entries: [IntakeEntry]) -> NutritionTotals {
        var sums = NutrientValues()
        var counts = Dictionary(uniqueKeysWithValues: NutrientKey.allCases.map { ($0, 0) })
        for entry in entries {
            let nutrients = entry.nutrients
            for key in NutrientKey.allCases {
                guard let value = nutrients[key] else { continue }
                let newValue = (sums[key] ?? 0) + value
                // Invalid input should be rejected by BackupCodec before persistence.
                // If called independently, never display an infinite nutrition figure.
                guard newValue.isFinite else { continue }
                sums[key] = newValue
                counts[key, default: 0] += 1
            }
        }
        return NutritionTotals(values: sums, knownCounts: counts, entryCount: entries.count)
    }

    /// Entry counts per meal, used to show which meals have not been recorded yet.
    public static func mealCoverage(entries: [IntakeEntry]) -> [Meal: Int] {
        var counts = Dictionary(uniqueKeysWithValues: Meal.allCases.map { ($0, 0) })
        for entry in entries { counts[entry.meal, default: 0] += 1 }
        return counts
    }

    /// Meals with no recorded entries, in the usual day order.
    public static func missingMeals(entries: [IntakeEntry]) -> [Meal] {
        let coverage = mealCoverage(entries: entries)
        return Meal.allCases.filter { coverage[$0, default: 0] == 0 }
    }
}
