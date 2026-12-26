#if DEBUG
import Foundation

/// נתוני הדגמה ובדיקה עצמית לבניית הסימולטור
enum SelfTest {
    static func demo(open: Bool) -> [Shift] {
        let cal = Calendar(identifier: .gregorian)
        let today = cal.startOfDay(for: Date())
        let first = cal.dateInterval(of: .month, for: today)!.start
        var list: [Shift] = []
        var day = cal.date(byAdding: .day, value: -1, to: today)!
        while list.count < 9 && day >= first {
            let start = cal.date(bySettingHour: 8, minute: (list.count * 7) % 30, second: 0, of: day)!
            list.append(Shift(start: start, end: start.addingTimeInterval(8 * 3600 + Double(list.count % 3) * 1800),
                              breakSeconds: 1800, note: list.count == 1 ? "החלפה" : ""))
            day = cal.date(byAdding: .day, value: -1, to: day)!
        }
        if open { list.append(Shift(start: Date().addingTimeInterval(-3 * 3600 - 754))) }
        return list
    }

    static func run() {
        var failed = 0
        func check(_ ok: Bool, _ name: String) {
            print("\(ok ? "PASS" : "FAIL") \(name)")
            if !ok { failed += 1 }
        }
        let cal = Calendar(identifier: .gregorian)
        let start = cal.date(from: DateComponents(year: 2026, month: 3, day: 31, hour: 22))!
        let s = Shift(start: start, end: start.addingTimeInterval(8 * 3600), breakSeconds: 1800)
        check(s.worked() == 27000, "worked minus break")
        check(Fmt.hours(s.worked()) == "7:30", "hours format")
        check(abs(s.pay(defaultWage: 40) - 300) < 0.001, "pay")
        check([s].inMonth(start).count == 1 && [s].inMonth(start.addingTimeInterval(86400)).isEmpty, "month by start date")
        var o = Shift(start: start)
        o.breakStart = start.addingTimeInterval(3600)
        check(o.worked(now: start.addingTimeInterval(7200)) == 3600, "open break")
        var n = s
        n.note = "=1+1 \"x\", y"
        let csv = Report.csvText(shifts: [n], month: start, wage: 40)
        check(csv.hasPrefix("\u{FEFF}") && csv.contains("\"'=1+1 \"\"x\"\", y\"") && csv.contains("\"300.00\""), "csv")

        // דוח ארוך (כמה עמודים) לבדיקה בעין
        var many: [Shift] = []
        for i in 0..<48 {
            let a = cal.date(from: DateComponents(year: 2026, month: 3, day: i % 28 + 1, hour: i < 28 ? 8 : 18))!
            many.append(Shift(start: a, end: a.addingTimeInterval(5 * 3600), breakSeconds: 900, note: i == 0 ? "משמרת ראשונה בסניף החדש" : ""))
        }
        for (name, url) in [("pdf", Report.pdf(shifts: many, month: start, wage: 42.5)),
                            ("csv file", Report.csv(shifts: many, month: start, wage: 42.5))] {
            if let url, let data = try? Data(contentsOf: url), !data.isEmpty {
                let out = URL.documentsDirectory.appending(path: "selftest." + url.pathExtension)
                try? data.write(to: out)
                check(true, name)
            } else {
                check(false, name)
            }
        }
        print("SELFTEST DONE failed=\(failed)")
        fflush(stdout)
        exit(failed == 0 ? 0 : 1)
    }
}
#endif
