import XCTest
@testable import BabyCore

final class CalendarAndPregnancyTests: XCTestCase {
    private func day(_ value: String) -> LocalDay { LocalDay(rawValue: value)! }

    func testCivilDateRejectsNormalizedOrMalformedDates() {
        XCTAssertNotNil(LocalDay(rawValue: "2024-02-29"))
        for invalid in ["2023-02-29", "2024-02-30", "2024-13-01", "2024-00-01", "2024-01-00", "2024-1-01", "0000-01-01", "2024-01-01T00:00:00Z", "２０２４-01-01"] {
            XCTAssertNil(LocalDay(rawValue: invalid), invalid)
        }
    }

    func testLocalDayCodableIsAnExplicitDateString() throws {
        let value = day("2024-02-29")
        let bytes = try JSONEncoder().encode(value)
        XCTAssertEqual(String(data: bytes, encoding: .utf8), "\"2024-02-29\"")
        XCTAssertEqual(try JSONDecoder().decode(LocalDay.self, from: bytes), value)
        XCTAssertThrowsError(try JSONDecoder().decode(LocalDay.self, from: Data("\"2023-02-29\"".utf8)))
    }

    func testDayArithmeticUsesCalendarDaysAcrossLeapYearAndDST() {
        XCTAssertEqual(day("2024-02-28").adding(days: 2), day("2024-03-01"))
        XCTAssertEqual(day("2026-03-07").days(to: day("2026-03-09")), 2)
        XCTAssertEqual(day("2026-11-02").days(to: day("2026-10-31")), -2)
        var losAngeles = Calendar(identifier: .gregorian)
        losAngeles.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        for raw in ["2026-03-07", "2026-03-08", "2026-11-01", "2026-11-02"] {
            let value = day(raw)
            XCTAssertEqual(LocalDay(date: value.asDate(calendar: losAngeles), calendar: losAngeles), value)
        }
    }

    func testDeviceCalendarCannotTurnGregorianYearIntoBuddhistYear() {
        var buddhist = Calendar(identifier: .buddhist)
        buddhist.timeZone = TimeZone(identifier: "Asia/Bangkok")!
        let value = day("2026-12-24")
        XCTAssertEqual(LocalDay(date: value.asDate(calendar: buddhist), calendar: buddhist), value)
    }

    func testGestationalWeeksAreCompletedWeeksPlusDays() {
        let due = day("2027-07-15")
        let today = due.adding(days: -109)
        XCTAssertEqual(PregnancyCalculator.gestationalDays(on: today, dueDate: due), 171)
        XCTAssertEqual(PregnancyCalculator.gestationalLabel(on: today, dueDate: due), "孕24周＋3天")
        XCTAssertEqual(PregnancyCalculator.gestationalLabel(on: due.adding(days: 7), dueDate: due), "孕41周＋0天")
        XCTAssertEqual(PregnancyCalculator.gestationalLabel(on: due.adding(days: -281), dueDate: due), "尚未到孕龄起点")
        XCTAssertEqual(PregnancyCalculator.gestationalLabel(on: due.adding(days: -280), dueDate: due), "孕0周＋0天")
    }

    func testTrimesterEdgesAreFourteenAndTwentyEightWeeks() {
        let due = day("2027-07-15")
        for (age, expected) in [(0, 1), (97, 1), (98, 2), (195, 2), (196, 3), (287, 3)] {
            let date = PregnancyCalculator.date(gestationalDay: age, dueDate: due)
            XCTAssertEqual(PregnancyCalculator.trimester(on: date, dueDate: due), expected)
        }
        XCTAssertNil(PregnancyCalculator.trimester(on: due.adding(days: -281), dueDate: due))
    }

    func testConfirmedDueDateMovesReferenceWindowWithoutMutatingBookedAppointment() {
        let originalDue = day("2027-07-15")
        let changedDue = originalDue.adding(days: 5)
        let appointment = CareItem(ruleID: "nt", title: "NT", scheduledDate: day("2027-01-10"))
        let oldWindowStart = PregnancyCalculator.date(gestationalDay: 77, dueDate: originalDue)
        let newWindowStart = PregnancyCalculator.date(gestationalDay: 77, dueDate: changedDue)
        XCTAssertEqual(oldWindowStart.days(to: newWindowStart), 5)
        XCTAssertEqual(appointment.scheduledDate, day("2027-01-10"))
        let lmp = day("2024-02-29")
        XCTAssertEqual(lmp.days(to: PregnancyCalculator.estimatedDueDate(lastPeriod: lmp)), 280)
    }

    func testOnlyDayResolvedClinicalWindowsHaveAutomaticDeadlines() {
        XCTAssertEqual(CareRuleCatalog.rule(id: "nt")?.earliestDay, 77)
        XCTAssertEqual(CareRuleCatalog.rule(id: "nt")?.latestDay, 97)
        XCTAssertEqual(CareRuleCatalog.rule(id: "anatomy")?.earliestDay, 140)
        XCTAssertEqual(CareRuleCatalog.rule(id: "anatomy")?.latestDay, 174)
        XCTAssertNil(CareRuleCatalog.rule(id: "ogtt")?.latestDay)
        XCTAssertNil(CareRuleCatalog.rule(id: "gbs")?.latestDay)
        XCTAssertNil(CareRuleCatalog.rule(id: "genetic-screening")?.earliestDay)
        XCTAssertNil(CareRuleCatalog.rule(id: nil))
        let sourceIDs = Set(CareRuleCatalog.sources.map(\.id))
        XCTAssertTrue(CareRuleCatalog.rules.allSatisfy { sourceIDs.contains($0.sourceID) })
    }

    func testWeightReferenceUsesChineseBMICutoffsAndApplicability() {
        let due = day("2027-07-15")
        var profile = PregnancyProfile(dueDate: due, prePregnancyWeightKg: 73, heightCm: 200)
        XCTAssertEqual(PregnancyCalculator.weightGainRange(profile: profile), 11...16)
        profile.prePregnancyWeightKg = 74
        XCTAssertEqual(PregnancyCalculator.bmi(profile: profile), 18.5)
        XCTAssertEqual(PregnancyCalculator.weightGainRange(profile: profile), 8...14)
        profile.prePregnancyWeightKg = 96
        XCTAssertEqual(PregnancyCalculator.weightGainRange(profile: profile), 7...11)
        profile.prePregnancyWeightKg = 112
        XCTAssertEqual(PregnancyCalculator.weightGainRange(profile: profile), 5...9)
        profile.prePregnancyWeightKg = 126
        XCTAssertNil(PregnancyCalculator.weightGainRange(profile: profile))
        profile.prePregnancyWeightKg = 55
        profile.heightCm = 139
        XCTAssertNil(PregnancyCalculator.weightGainRange(profile: profile))
        profile.heightCm = 165
        profile.referencePlan = .custom
        XCTAssertNil(PregnancyCalculator.weightGainRange(profile: profile))
    }

    func testEnergyNeverInventsBaselineAndRespectsCustomTarget() {
        let due = day("2027-07-15")
        var profile = PregnancyProfile(dueDate: due)
        let middle = PregnancyCalculator.date(gestationalDay: 98, dueDate: due)
        XCTAssertNil(PregnancyCalculator.energyTarget(on: middle, profile: profile))
        profile.baselineEnergyKcal = 1800
        XCTAssertEqual(PregnancyCalculator.energyTarget(on: due.adding(days: -200), profile: profile), 1800)
        XCTAssertEqual(PregnancyCalculator.energyTarget(on: middle, profile: profile), 2100)
        XCTAssertEqual(PregnancyCalculator.energyTarget(on: due.adding(days: -84), profile: profile), 2250)
        XCTAssertNil(PregnancyCalculator.energyTarget(on: due.adding(days: -281), profile: profile))
        profile.referencePlan = .custom
        XCTAssertNil(PregnancyCalculator.energyTarget(on: middle, profile: profile))
        profile.customTargets.energyKcal = 2050
        XCTAssertEqual(PregnancyCalculator.energyTarget(on: middle, profile: profile), 2050)
    }
}
