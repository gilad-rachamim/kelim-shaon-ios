import XCTest

final class ShaonUITests: XCTestCase {
    private var app = XCUIApplication()

    override func setUp() { continueAfterFailure = true }

    private func launch(reset: Bool = true, guide: Bool = false) {
        app.launchEnvironment = reset ? ["UITEST_RESET": "1"] : [:]
        app.launchArguments = guide ? [] : ["-seenGuide", "YES"]
        app.launch()
    }

    private func shot(_ name: String) {
        sleep(1)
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
                return true
            }
        } catch { print("AUDIT \(name): failed to run \(error)") }
    }

    private func button(_ part: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", part)).firstMatch
    }

    private func has(_ part: String, _ wait: TimeInterval = 10) -> Bool {
        app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", part)).firstMatch.waitForExistence(timeout: wait)
            || button(part).exists
    }

    /// גוללים עד שהרכיב קיים ולחיץ (רשימה עצלה)
    private func tap(_ target: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        _ = target.waitForExistence(timeout: 5)
        for _ in 0..<6 where !(target.exists && target.isHittable) { app.swipeUp() }
        for _ in 0..<8 where !(target.exists && target.isHittable) { app.swipeDown() }
        XCTAssertTrue(target.exists, "missing \(target)", file: file, line: line)
        target.tap()
    }

    /// בטקסט ענק התווית יושבת מעל השדה, ונגיעה במרכז השורה לא פותחת מקלדת
    private func focus(_ field: XCUIElement) {
        tap(field)
        if !app.keyboards.firstMatch.waitForExistence(timeout: 3) {
            field.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.75)).tap()
        }
        sleep(1)
    }

    private func clearAndType(_ field: XCUIElement, _ text: String) {
        focus(field)
        for dx in [0.03, 0.97] {
            field.coordinate(withNormalizedOffset: CGVector(dx: dx, dy: field.frame.height > 60 ? 0.75 : 0.5)).tap()
            field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 6))
        }
        field.typeText(text)
    }

    func testGuide() {
        launch(guide: true)
        for i in 0..<3 {
            audit("0-guide-\(i + 1)")
            let next = app.buttons[i == 2 ? "מתחילים" : "הבא"]
            XCTAssertTrue(next.waitForExistence(timeout: 10) && next.isHittable, "guide button not reachable on page \(i + 1)")
            next.tap()
        }
        XCTAssertTrue(button("החתמת כניסה").waitForExistence(timeout: 10))
    }

    func testPunchBreakOutAndRelaunch() {
        launch()
        audit("1-home-empty")
        let punchIn = button("החתמת כניסה")
        XCTAssertTrue(punchIn.waitForExistence(timeout: 10) && punchIn.isHittable, "punch button below the fold")
        punchIn.tap()
        XCTAssertTrue(button("החתמת יציאה").waitForExistence(timeout: 5))
        XCTAssertTrue(button("החתמת יציאה").isHittable, "punch out below the fold")
        shot("2-working")
        tap(button("יציאה להפסקה"))
        XCTAssertTrue(has("בהפסקה"))
        shot("3-break")

        app.terminate()
        launch(reset: false)
        XCTAssertTrue(has("בהפסקה"), "open break lost after relaunch")
        tap(button("סיום הפסקה"))
        tap(button("החתמת יציאה"))
        XCTAssertTrue(button("החתמת כניסה").waitForExistence(timeout: 5))
        shot("4-out")
        app.swipeUp()
        audit("5-month")
    }

    func testSettingsAndManualShiftSurviveRelaunch() {
        launch()
        tap(app.buttons["הגדרות"])
        let wage = app.textFields.firstMatch
        focus(wage)
        wage.typeText("45.5")
        XCTAssertTrue(app.buttons["סגור"].isHittable, "close hidden with keyboard up")
        shot("6-settings-keyboard")
        tap(app.buttons["סיום"])
        audit("7-settings")
        tap(app.buttons["סגור"])

        tap(button("הוספת משמרת ידנית"))
        audit("8-edit-new")
        clearAndType(app.textFields.element(boundBy: 0), "30")
        XCTAssertEqual(app.textFields.element(boundBy: 0).value as? String, "30")
        let note = app.textFields["הערה (לא חובה)"]
        focus(note)
        note.typeText("משמרת בסניף ירושלים")
        XCTAssertTrue(app.buttons["שמירה"].isHittable, "save hidden with keyboard up")
        shot("9-edit-keyboard")
        app.buttons["שמירה"].tap()
        XCTAssertTrue(button("הוספת משמרת ידנית").waitForExistence(timeout: 10), "edit sheet did not close")

        app.terminate()
        launch(reset: false)
        for _ in 0..<3 where !has("משמרת בסניף ירושלים", 3) { app.swipeUp() }
        XCTAssertTrue(has("משמרת בסניף ירושלים"), "shift lost after relaunch")
        XCTAssertTrue(has("7:30"))
        XCTAssertTrue(has("341.25"))
        audit("10-saved")

        // אותה משמרת שוב: חפיפה
        tap(button("הוספת משמרת ידנית"))
        app.buttons["שמירה"].tap()
        XCTAssertTrue(has("חופפת"))
        shot("11-overlap")
        tap(app.buttons["הבנתי"])
        tap(app.buttons["סגור"])

        // עריכה ומחיקה
        tap(button("משמרת בסניף ירושלים"))
        XCTAssertTrue(app.navigationBars["עריכת משמרת"].waitForExistence(timeout: 5))
        audit("12-edit-existing")
        tap(app.buttons["מחיקת המשמרת"])
        shot("13-confirm")
        tap(app.buttons["מחיקה"])
        for _ in 0..<4 where !has("עדיין אין משמרות", 2) { app.swipeUp() }
        XCTAssertTrue(has("עדיין אין משמרות"))
        shot("14-deleted")
    }

    func testReportSwipeDeleteAndMonths() {
        launch()
        tap(button("החתמת כניסה"))
        tap(button("החתמת יציאה"))
        tap(button("החודש הקודם"))
        tap(button("החתמת כניסה"))
        tap(button("החתמת יציאה"))
        tap(button("דוח חודשי"))
        for name in ["PDF", "CSV"] {
            let b = button("שליחת " + (name == "PDF" ? "דוח PDF" : "קובץ CSV"))
            XCTAssertTrue(b.waitForExistence(timeout: 10) && b.isHittable, "\(name) share button not reachable")
        }
        audit("14-report")
        tap(button("שליחת דוח PDF"))
        sleep(3)
        shot("15-share")
        app.terminate()
        launch(reset: false)
        let row = button("עד")
        for _ in 0..<4 where !(row.exists && row.isHittable) { app.swipeUp() }
        XCTAssertTrue(row.exists, "no row")
        row.swipeRight()
        shot("16-swipe")
        tap(app.buttons["מחיקה"])
        shot("17-confirm")
        tap(app.buttons["מחיקה"])
    }
}
