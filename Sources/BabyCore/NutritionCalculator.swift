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
}
