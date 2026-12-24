import XCTest

final class MaarechetUITests: XCTestCase {
    private var app = XCUIApplication()

    override func setUp() { continueAfterFailure = false }

    // UITEST_RESET נקרא באפליקציה רק בתוך #if DEBUG
    private func launch(reset: Bool = true, skipGuide: Bool = true) {
        app.launchEnvironment = reset ? ["UITEST_RESET": "1"] : [:]
        app.launchArguments = skipGuide ? ["-seenGuide", "YES"] : []
        app.launch()
    }

    private func relaunch(skipGuide: Bool = true) {
        XCUIDevice.shared.press(.home)
        sleep(2)
        app.terminate()
        launch(reset: false, skipGuide: skipGuide)
    }

    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    private func audit(_ name: String) {
        shot(name)
        do {
            try app.performAccessibilityAudit { issue in
                print("AUDIT \(name): \(issue.compactDescription) | \(issue.element?.label ?? "-")")
                return true // מדווחים, לא מפילים
            }
        } catch { print("AUDIT \(name): failed to run \(error)") }
    }

    private func el(_ parts: String...) -> XCUIElement {
        let all = parts.map { NSPredicate(format: "label CONTAINS %@", $0) }
        return app.descendants(matching: .any).matching(NSCompoundPredicate(andPredicateWithSubpredicates: all)).firstMatch
    }

    private func drag(up: Bool) {
        let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: up ? 0.7 : 0.45))
        let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: up ? 0.45 : 0.7))
        from.press(forDuration: 0.05, thenDragTo: to)
    }

    /// גולל עד שהרכיב על המסך (בטקסט ענק כמעט הכול מתחת לקו)
    @discardableResult
    private func reveal(_ e: XCUIElement, _ name: String = "", file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        _ = e.waitForExistence(timeout: 3)
        for i in 0..<30 {
            if e.exists && e.isHittable { return e }
            // למעלה מהמסך – חוזרים; לא נמצא אחרי הרבה גלילות – מנסים גם חזרה
            let back = e.exists ? e.frame.midY < app.frame.height * 0.4 : i >= 18
            drag(up: !back)
        }
        XCTFail("not on screen: \(name)", file: file, line: line)
        return e
    }

    private func tap(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        reveal(app.buttons[label].firstMatch, label, file: file, line: line).tap()
    }

    private func tapContaining(_ part: String, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", part)).firstMatch
        reveal(button.waitForExistence(timeout: 3) ? button : el(part), part, file: file, line: line).tap()
    }

    private func flip(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        let row = reveal(app.switches[label].firstMatch, label, file: file, line: line)
        let inner = row.switches.firstMatch
        if inner.exists { inner.tap() } else { row.tap() }
    }

    private func see(_ part: String, _ wait: TimeInterval = 10) -> Bool { el(part).waitForExistence(timeout: wait) }

    private func gone(_ e: XCUIElement) -> Bool {
        let done = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: e)
        return XCTWaiter().wait(for: [done], timeout: 8) == .completed
    }

    private func allowAlert() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allow = springboard.buttons["Allow"]
        if allow.waitForExistence(timeout: 8) { allow.tap() } // אושר כבר בבדיקה קודמת – אין חלון
    }

    private let names = ["ראשון", "שני", "שלישי", "רביעי", "חמישי", "שישי", "שבת"]

    // SwiftUI עוטף ערכים משורשרים בתווי בידוד כיווניות (U+2068, U+2069)
    private func cellName(_ day: String, _ n: Int, _ text: String) -> String { "יום \u{2068}\(day)\u{2069}, שיעור \(n): \u{2068}\(text)\u{2069}" }

    private func week() { tap("כל השבוע") }

    private func fill(_ day: String, _ n: Int, _ subject: String) {
        tap(cellName(day, n, "ריק"))
        tap(subject)
        XCTAssertTrue(app.buttons[cellName(day, n, subject)].waitForExistence(timeout: 8), "cell not filled")
    }

    private func goTo(_ day: String) {
        tap("היום")
        let title = el("יום \(day)")
        for _ in 0..<7 where !title.exists { tap("היום הבא") }
        XCTAssertTrue(title.exists)
    }

    private func type(_ box: XCUIElement, _ text: String) {
        reveal(box, text).tap()
        box.typeText(text)
    }

    /// צילומי חנות עם נתוני ההדגמה
    func testStoreShots() {
        app.launchArguments = ["-demo", "YES", "-seenGuide", "YES"]
        app.launch()
        week()
        shot("s1-week")
        goTo("ראשון")
        shot("s2-day")
        week()
        tapContaining("שיעור 2: \u{2068}חשבון")
        shot("s3-editor")
    }

    func testGuideOnceOnly() {
        launch(skipGuide: false)
        audit("0-guide")
        tap("הבא")
        tap("הבא")
        tap("להתחיל")
        XCTAssertTrue(app.buttons["כל השבוע"].waitForExistence(timeout: 8))
        relaunch(skipGuide: false)
        XCTAssertTrue(app.buttons["כל השבוע"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["דלג"].exists, "guide shown again")
    }

    func testFillFromListShowsOnThatDayAndSurvivesRelaunch() {
        launch()
        audit("1-empty")
        week()
        fill("ראשון", 1, "חשבון")
        audit("2-week")
        goTo("ראשון")
        XCTAssertTrue(app.staticTexts["חשבון"].waitForExistence(timeout: 8), "lesson missing in day view")
        audit("3-day")
        goTo("שני")
        XCTAssertFalse(app.staticTexts["חשבון"].exists, "lesson leaked to another day")
        relaunch()
        goTo("ראשון")
        XCTAssertTrue(app.staticTexts["חשבון"].waitForExistence(timeout: 8), "lost after relaunch")
    }

    func testTypeOwnSubjectThenClear() {
        launch()
        week()
        tap(cellName("שני", 2, "ריק"))
        type(app.textFields["מקצוע"], "פיזיקה")
        XCTAssertTrue(app.buttons["סיום"].isHittable, "done hidden by keyboard")
        audit("4-editor")
        app.buttons["סיום"].tap()
        XCTAssertTrue(app.buttons[cellName("שני", 2, "פיזיקה")].waitForExistence(timeout: 8))
        tap(cellName("שני", 2, "פיזיקה"))
        tap("לנקות את התא")
        XCTAssertTrue(app.buttons[cellName("שני", 2, "ריק")].waitForExistence(timeout: 8))
    }

    func testSecondChildRenameAndDelete() {
        launch()
        week()
        fill("ראשון", 1, "תורה")
        tap("עוד ילד")
        XCTAssertTrue(app.buttons[cellName("ראשון", 1, "ריק")].waitForExistence(timeout: 8), "new child should be empty")
        tap("הגדרות")
        type(app.textFields["שם הילד או הכיתה"], "תמר")
        app.buttons["סיום"].tap()
        XCTAssertTrue(app.buttons["תמר"].waitForExistence(timeout: 8), "name not on chip")
        tap("מערכת 1")
        XCTAssertTrue(app.buttons[cellName("ראשון", 1, "תורה")].waitForExistence(timeout: 8))
        relaunch()
        week()
        tap("תמר")
        tap("הגדרות")
        tap("למחוק את המערכת הזאת")
        tap("למחוק")
        XCTAssertTrue(gone(app.buttons["תמר"]), "child not deleted")
        XCTAssertTrue(app.buttons[cellName("ראשון", 1, "תורה")].waitForExistence(timeout: 8), "other child damaged")
    }

    func testFridayOffAndLessonCount() {
        launch()
        week()
        XCTAssertTrue(app.buttons[cellName("שישי", 1, "ריק")].waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons[cellName("ראשון", 9, "ריק")].exists)
        tap("הגדרות")
        let stepper = reveal(app.steppers.firstMatch, "stepper")
        let plus = stepper.buttons.matching(NSPredicate(format: "identifier ENDSWITH 'Increment'")).firstMatch
        (plus.exists ? plus : stepper.buttons.element(boundBy: 1)).tap()
        XCTAssertTrue(see("שיעורים ביום: 9"))
        flip("לומדים ביום שישי")
        app.buttons["סיום"].tap()
        XCTAssertTrue(app.buttons[cellName("ראשון", 9, "ריק")].waitForExistence(timeout: 8), "ninth lesson missing")
        XCTAssertFalse(app.buttons[cellName("שישי", 1, "ריק")].exists, "friday still shown")
        goTo("שישי")
        XCTAssertTrue(see("אין לימודים. יום חופשי!"))
    }

    func testHourShownNextToLesson() {
        launch()
        week()
        fill("ראשון", 1, "עברית")
        tap("הגדרות")
        flip("להציג שעות")
        type(reveal(app.textFields.matching(NSPredicate(format: "placeholderValue == '8:00'")).firstMatch, "hour"), "8:15")
        app.buttons["סיום"].tap()
        goTo("ראשון")
        XCTAssertTrue(app.staticTexts["8:15"].waitForExistence(timeout: 8))
    }

    func testReminderStaysOn() {
        launch()
        tap("הגדרות")
        let name = "תזכורת בוקר: מה יש היום"
        flip(name)
        allowAlert()
        reveal(el("שעה"), "time picker")
        XCTAssertEqual(app.switches[name].firstMatch.value as? String, "1")
        relaunch()
        tap("הגדרות")
        XCTAssertEqual(reveal(app.switches[name].firstMatch, name).value as? String, "1", "reminder setting lost")
    }
}
