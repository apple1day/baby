import XCTest

final class BabyUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    private func launch(demo: Bool, preserve: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--uitesting", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        if demo { app.launchArguments.append("--demo") }
        if preserve { app.launchArguments.append("--preserve-test-data") }
        app.launch()
        return app
    }

    @MainActor
    private func tapTab(_ name: String, identifier: String, in app: XCUIApplication) {
        let identified = app.tabBars.buttons[identifier]
        if identified.exists {
            identified.tap()
        } else {
            app.tabBars.buttons[name].tap()
        }
    }

    @MainActor
    private func reveal(_ element: XCUIElement, in app: XCUIApplication, swipes: Int = 6) {
        for _ in 0..<swipes {
            if element.exists && element.isHittable { return }
            app.swipeUp()
        }
    }

    @MainActor
    private func attachScreen(_ name: String, in app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    func testFirstLaunchOffersExplicitDemoAndProfileSetup() {
        let app = launch(demo: false)
        let demo = app.buttons["onboarding.demo"]
        XCTAssertTrue(app.navigationBars["小芽"].waitForExistence(timeout: 10))
        reveal(demo, in: app)
        XCTAssertTrue(demo.exists)
        XCTAssertTrue(app.buttons["onboarding.save"].exists)
        demo.tap()
        XCTAssertTrue(app.staticTexts["today.gestationalLabel"].waitForExistence(timeout: 10))
        attachScreen("Today-demo", in: app)
    }

    @MainActor
    func testDemoTabsExposeWorkingActions() {
        let app = launch(demo: true)
        XCTAssertTrue(app.staticTexts["today.gestationalLabel"].waitForExistence(timeout: 10))
        tapTab("产检", identifier: "tab.care", in: app)
        XCTAssertTrue(app.buttons["care.add"].waitForExistence(timeout: 5))
        attachScreen("Care-plan", in: app)
        tapTab("饮食", identifier: "tab.nutrition", in: app)
        XCTAssertTrue(app.buttons["nutrition.add"].waitForExistence(timeout: 5))
        attachScreen("Nutrition", in: app)
        tapTab("我的", identifier: "tab.settings", in: app)
        XCTAssertTrue(app.navigationBars["我的"].waitForExistence(timeout: 10))
        attachScreen("Settings", in: app)
    }

    @MainActor
    func testCustomCareItemSurvivesAppRestart() {
        var app = launch(demo: true)
        tapTab("产检", identifier: "tab.care", in: app)
        let add = app.buttons["care.add"]
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        add.tap()
        let title = app.textFields["care.title"]
        XCTAssertTrue(title.waitForExistence(timeout: 10), "The add button must open the care editor.")
        title.tap()
        title.typeText("Persistence check")
        let save = app.buttons["care.save"]
        XCTAssertTrue(save.isEnabled)
        save.tap()
        XCTAssertTrue(save.waitForNonExistence(timeout: 10))
        let saved = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Persistence check")).firstMatch
        reveal(saved, in: app)
        XCTAssertTrue(saved.exists)

        app.terminate()
        app = launch(demo: false, preserve: true)
        XCTAssertTrue(app.staticTexts["today.gestationalLabel"].waitForExistence(timeout: 10))
        tapTab("产检", identifier: "tab.care", in: app)
        let restored = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Persistence check")).firstMatch
        reveal(restored, in: app)
        XCTAssertTrue(restored.exists, "An explicitly saved appointment must survive an app restart.")
        attachScreen("Restored-custom-care", in: app)
    }

    @MainActor
    func testNutritionEntryCanBeSavedFromDemoFood() {
        let app = launch(demo: true)
        tapTab("饮食", identifier: "tab.nutrition", in: app)
        XCTAssertTrue(app.staticTexts["共 4 笔记录"].waitForExistence(timeout: 10))
        app.buttons["nutrition.add"].tap()
        let quantity = app.textFields["nutrition.quantity"]
        XCTAssertTrue(quantity.waitForExistence(timeout: 10), "The add button must open the intake editor.")
        XCTAssertTrue(app.buttons["nutrition.save"].isEnabled)
        app.buttons["nutrition.save"].tap()
        XCTAssertTrue(app.buttons["nutrition.add"].waitForExistence(timeout: 5), "Saving returns to the nutrition journal.")
        XCTAssertTrue(app.buttons["nutrition.save"].waitForNonExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["共 5 笔记录"].waitForExistence(timeout: 10))
    }
}

