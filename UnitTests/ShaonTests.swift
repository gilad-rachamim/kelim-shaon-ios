import XCTest
@testable import Shaon

final class ShaonTests: XCTestCase {
    private let cal = Calendar(identifier: .gregorian)
    private func d(_ y: Int, _ m: Int, _ day: Int, _ h: Int, _ min: Int = 0, _ sec: Int = 0) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: day, hour: h, minute: min, second: sec))!
    }
    private var file: URL { URL.documentsDirectory.appending(path: "shifts.json") }

    func testStoreRequirements() {
        let info = Bundle.main.infoDictionary ?? [:]
        XCTAssertFalse((info["CFBundleDisplayName"] as? String ?? "").isEmpty)
        XCTAssertEqual((info["UISupportedInterfaceOrientations"] as? [String])?.count, 4)
    }

    func testWorkedMatchesShownMinutes() {
        let s = Shift(start: d(2026, 3, 1, 9, 0, 59), end: d(2026, 3, 1, 17, 0, 0))
        XCTAssertEqual(s.worked(), 8 * 3600)
        var b = s
        b.breakSeconds = 29 * 60 + 59
        XCTAssertEqual(b.worked(), 8 * 3600 - 29 * 60)
        XCTAssertEqual(Shift(start: d(2026, 3, 1, 9, 0, 10), end: d(2026, 3, 1, 9, 0, 50)).worked(), 0)
    }

    func testOvernightMonthAndTotals() {
        let s = Shift(start: d(2026, 3, 31, 22), end: d(2026, 4, 1, 6), breakSeconds: 1800)
        let open = Shift(start: d(2026, 3, 20, 8))
        XCTAssertEqual([s].inMonth(d(2026, 3, 1, 0)).count, 1)
        XCTAssertEqual([s].inMonth(d(2026, 4, 1, 12)).count, 0)
        let t = [s, open].totals(defaultWage: 40)
        XCTAssertEqual(t.seconds, 7.5 * 3600)
        XCTAssertEqual(t.pay, 300, accuracy: 0.001)
        XCTAssertEqual(t.days, 1)
        var special = s
        special.wage = 100
        XCTAssertEqual(special.pay(defaultWage: 40), 750, accuracy: 0.001)
    }

    func testNumbersAndFormats() {
        XCTAssertEqual(Fmt.parseNumber(" 45,5 "), 45.5)
        for bad in ["", "-1", "abc", "1e9", "inf", "nan"] { XCTAssertNil(Fmt.parseNumber(bad), bad) }
        XCTAssertEqual(Fmt.hours(27000), "7:30")
        XCTAssertEqual(Fmt.money(1234.5), "1,234.50 ₪")
        XCTAssertEqual(Fmt.month(d(2026, 3, 5, 12)), "מרץ 2026")
    }

    func testReportFiles() throws {
        let month = d(2026, 3, 1, 0)
        var list: [Shift] = (0..<60).map {
            let a = d(2026, 3, $0 % 28 + 1, $0 < 28 ? 8 : $0 < 56 ? 14 : 20)
            return Shift(start: a, end: a.addingTimeInterval(4 * 3600), note: "=SUM(1) \"א\"\nשורה שנייה")
        }
        list.append(Shift(start: d(2026, 3, 30, 8)))
        let csv = Report.csvText(shifts: list, month: month, wage: 40)
        XCTAssertTrue(csv.hasPrefix("\u{FEFF}"))
        XCTAssertTrue(csv.contains("\"'=SUM(1) \"\"א\"\""))
        XCTAssertFalse(csv.contains("30/03/2026"), "open shift must not be exported")
        XCTAssertTrue(csv.contains("\"9600.00\""))
        let pdf = try XCTUnwrap(Report.pdf(shifts: list, month: month, wage: 40))
        XCTAssertGreaterThan(try XCTUnwrap(CGPDFDocument(pdf as CFURL)).numberOfPages, 1)
    }

    @MainActor func testPunchBreakAndOverlap() {
        let store = Store(demo: [])
        let t = d(2026, 3, 2, 8)
        store.punchIn(now: t)
        store.punchIn(now: t.addingTimeInterval(60))
        XCTAssertEqual(store.shifts.count, 1)
        store.toggleBreak(now: t.addingTimeInterval(3600))
        store.punchOut(now: t.addingTimeInterval(3 * 3600))
        XCTAssertNil(store.open)
        XCTAssertNil(store.shifts[0].breakStart)
        XCTAssertEqual(store.shifts[0].worked(), 3600)
        XCTAssertNotNil(store.overlap(with: Shift(start: t.addingTimeInterval(7200), end: t.addingTimeInterval(20000))))
        XCTAssertNil(store.overlap(with: Shift(start: t.addingTimeInterval(3 * 3600), end: t.addingTimeInterval(20000))))
    }

    @MainActor func testPersistenceAndDamagedFile() throws {
        let fm = FileManager.default
        try? fm.removeItem(at: file)
        defer { try? fm.removeItem(at: file) }
        let a = Store()
        a.punchIn()
        var s = try XCTUnwrap(a.open)
        s.note = "משמרת לילה"
        a.upsert(s)
        XCTAssertEqual(Store().open?.note, "משמרת לילה")
        try Data("not json".utf8).write(to: file)
        XCTAssertTrue(Store().shifts.isEmpty)
        let copies = try fm.contentsOfDirectory(atPath: URL.documentsDirectory.path()).filter { $0.hasPrefix("shifts-damaged-") }
        XCTAssertFalse(copies.isEmpty)
    }
}
