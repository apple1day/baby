import XCTest
@testable import BabyCore

final class BackupTests: XCTestCase {
    private let today = LocalDay(rawValue: "2026-12-24")!

    func testEmptyAndDemoBackupsRoundTripWithoutLosingUnknownsOrIDs() throws {
        XCTAssertEqual(try BackupCodec.decode(BackupCodec.encode(AppData())), AppData())
        let demo = DemoData.make(today: today)
        let restored = try BackupCodec.decode(BackupCodec.encode(demo))
        XCTAssertEqual(restored, demo)
        XCTAssertTrue(restored.isDemo)
        XCTAssertEqual(PregnancyCalculator.gestationalDays(on: today, dueDate: restored.profile!.dueDate), 171)
        XCTAssertTrue(restored.foods.allSatisfy { $0.isExample && $0.source.contains("非真实") })
        XCTAssertNil(restored.foods.first?.nutrients.ironMg)
    }

    func testFutureSchemaIsRejectedBeforeRequiringCurrentFields() {
        XCTAssertThrowsError(try BackupCodec.decode(Data("{\"schemaVersion\":2}".utf8))) { error in
            XCTAssertEqual(error as? BackupError, .unsupportedVersion(2))
        }
    }

    func testCorruptAndOversizedFilesAreRejected() {
        for text in ["", "not json", "{}", "{\"schemaVersion\":1}"] {
            XCTAssertThrowsError(try BackupCodec.decode(Data(text.utf8)))
        }
        XCTAssertThrowsError(try BackupCodec.decode(Data(repeating: 32, count: BackupCodec.maximumBytes + 1))) { error in
            XCTAssertEqual(error as? BackupError, .fileTooLarge)
        }
    }

    func testInvalidCivilDateInBackupIsRejectedInsteadOfNormalized() throws {
        let demo = DemoData.make(today: today)
        let bytes = try BackupCodec.encode(demo)
        let text = String(data: bytes, encoding: .utf8)!
        let corrupted = text.replacingOccurrences(of: "2026-12-24", with: "2026-02-30")
        XCTAssertNotEqual(text, corrupted)
        XCTAssertThrowsError(try BackupCodec.decode(Data(corrupted.utf8)))
    }

    func testDuplicateIDsAndImpossibleCareStateAreRejected() {
        var data = DemoData.make(today: today)
        data.intakes.append(data.intakes[0])
        XCTAssertThrowsError(try BackupCodec.encode(data))
        data = DemoData.make(today: today)
        data.careItems[0].isSkipped = true
        XCTAssertThrowsError(try BackupCodec.encode(data))
    }

    func testNonFiniteNegativeAndZeroBasisValuesAreRejectedBeforeWriting() {
        var data = AppData()
        data.foods = [FoodItem(name: "测试", nutrients: NutrientValues(energyKcal: .infinity))]
        XCTAssertThrowsError(try BackupCodec.encode(data))
        data.foods[0].nutrients.energyKcal = -1
        XCTAssertThrowsError(try BackupCodec.encode(data))
        data.foods[0].nutrients.energyKcal = 0
        data.foods[0].basisAmount = 0
        XCTAssertThrowsError(try BackupCodec.encode(data))
        data.foods = []
        data.weights = [WeightEntry(day: today, kg: .nan)]
        XCTAssertThrowsError(try BackupCodec.encode(data))
    }

    func testExtremePortionMathCannotOverflowIntoInfinity() {
        let food = FoodItem(name: "测试", basisAmount: Double.leastNonzeroMagnitude,
                            nutrients: NutrientValues(energyKcal: 1))
        let entry = IntakeEntry(day: today, meal: .snack, food: food, quantity: 100)
        XCTAssertThrowsError(try BackupCodec.encode(AppData(intakes: [entry])))
    }

    func testDemoNutritionCannotBeSilentlyReclassifiedAsActualData() {
        var data = DemoData.make(today: today)
        data.isDemo = false
        XCTAssertThrowsError(try BackupCodec.encode(data))
    }

    func testLastPeriodDatingRetainsItsBasisAndClinicianOverrideIsExplicit() throws {
        let lmp = today.adding(days: -100)
        let due = PregnancyCalculator.estimatedDueDate(lastPeriod: lmp)
        var profile = PregnancyProfile(dueDate: due, datingSource: .lastPeriod, lastMenstrualPeriod: lmp)
        XCTAssertNoThrow(try BackupCodec.validate(AppData(profile: profile)))
        profile.dueDate = due.adding(days: 3)
        XCTAssertThrowsError(try BackupCodec.validate(AppData(profile: profile)))
        profile.datingSource = .clinician
        XCTAssertNoThrow(try BackupCodec.validate(AppData(profile: profile)))
    }

    func testMalformedImportLeavesExistingValueAvailableToCaller() throws {
        let original = DemoData.make(today: today)
        let originalBytes = try BackupCodec.encode(original)
        XCTAssertThrowsError(try BackupCodec.decode(Data("invalid".utf8)))
        XCTAssertEqual(try BackupCodec.decode(originalBytes), original)
    }
}
