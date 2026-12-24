import Foundation

public enum PregnancyCalculator {
    public static func gestationalDays(on day: LocalDay, dueDate: LocalDay) -> Int {
        280 + dueDate.days(to: day)
    }

    public static func gestationalLabel(on day: LocalDay, dueDate: LocalDay) -> String {
        let elapsed = gestationalDays(on: day, dueDate: dueDate)
        guard elapsed >= 0 else { return "尚未到孕龄起点" }
        return "孕\(elapsed / 7)周＋\(elapsed % 7)天"
    }

    public static func trimester(on day: LocalDay, dueDate: LocalDay) -> Int? {
        let elapsed = gestationalDays(on: day, dueDate: dueDate)
        guard elapsed >= 0 else { return nil }
        if elapsed < 98 { return 1 }
        if elapsed < 196 { return 2 }
        return 3
    }

    public static func date(gestationalDay: Int, dueDate: LocalDay) -> LocalDay {
        dueDate.adding(days: gestationalDay - 280)
    }

    public static func estimatedDueDate(lastPeriod: LocalDay) -> LocalDay {
        lastPeriod.adding(days: 280)
    }

    public static func bmi(profile: PregnancyProfile) -> Double? {
        guard let weight = profile.prePregnancyWeightKg, weight.isFinite, weight > 0,
              let height = profile.heightCm, height.isFinite, height > 0 else { return nil }
        let result = weight / pow(height / 100, 2)
        return result.isFinite ? result : nil
    }

    /// WS/T 801—2022. Only a general singleton reference, not a prescribed daily trajectory.
    public static func weightGainRange(profile: PregnancyProfile) -> ClosedRange<Double>? {
        guard profile.referencePlan == .mainlandSingleton,
              let height = profile.heightCm, height >= 140,
              let weight = profile.prePregnancyWeightKg, weight <= 125,
              let value = bmi(profile: profile) else { return nil }
        if value < 18.5 { return 11...16 }
        if value < 24 { return 8...14 }
        if value < 28 { return 7...11 }
        return 5...9
    }

    /// A clinician/user-entered energy target wins. No assumed baseline is invented.
    public static func energyTarget(on day: LocalDay, profile: PregnancyProfile) -> Double? {
        if let custom = profile.customTargets.energyKcal, custom.isFinite, custom > 0 {
            return custom
        }
        guard profile.referencePlan == .mainlandSingleton,
              let baseline = profile.baselineEnergyKcal, baseline.isFinite, baseline > 0,
              let stage = trimester(on: day, dueDate: profile.dueDate) else { return nil }
        let increment: Double = stage == 1 ? 0 : (stage == 2 ? 300 : 450)
        let result = baseline + increment
        return result.isFinite ? result : nil
    }
}
