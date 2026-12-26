import Foundation

struct Shift: Identifiable, Codable, Equatable {
    var id = UUID()
    var start: Date
    var end: Date? = nil
    /// שניות הפסקה שכבר הסתיימו
    var breakSeconds: Double = 0
    /// הפסקה פתוחה (אם יש)
    var breakStart: Date? = nil
    /// תעריף מיוחד למשמרת הזו; nil = התעריף מההגדרות
    var wage: Double? = nil
    var note: String = ""

    func totalBreak(now: Date) -> Double {
        var total = breakSeconds
        if let b = breakStart { total += max(0, (end ?? now).timeIntervalSince(b)) }
        return total
    }

    /// שניות עבודה נטו, מעוגלות לדקה שלמה
    func worked(now: Date = Date()) -> Double {
        // לפי הדקות שמוצגות על המסך: 09:00 עד 17:00 הם תמיד 8:00, בלי קשר לשניות שבהן לחצו
        func minute(_ t: Double) -> Double { (t / 60).rounded(.down) * 60 }
        let raw = minute((end ?? now).timeIntervalSinceReferenceDate) - minute(start.timeIntervalSinceReferenceDate)
            - minute(totalBreak(now: now))
        return max(0, raw)
    }

    func pay(defaultWage: Double, now: Date = Date()) -> Double {
        worked(now: now) / 3600 * (wage ?? defaultWage)
    }
}

enum Fmt {
    static let locale = Locale(identifier: "he_IL")

    static func date(_ d: Date, _ format: String) -> String {
        let f = DateFormatter()
        f.locale = locale
        f.calendar = Calendar(identifier: .gregorian)
        f.dateFormat = format
        return f.string(from: d)
    }
    static func time(_ d: Date) -> String { date(d, "HH:mm") }
    static func day(_ d: Date) -> String { date(d, "d.M") }
    static func weekday(_ d: Date) -> String { date(d, "EEEE") }
    static func month(_ d: Date) -> String { date(d, "LLLL yyyy") }

    /// שעות:דקות
    static func hours(_ seconds: Double) -> String {
        let m = Int(seconds / 60)
        return String(format: "%d:%02d", m / 60, m % 60)
    }
    static func money(_ v: Double) -> String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "en_US")
        f.numberStyle = .decimal
        f.minimumFractionDigits = 2
        f.maximumFractionDigits = 2
        return (f.string(from: NSNumber(value: v)) ?? "0.00") + " ₪"
    }
    static func parseNumber(_ s: String) -> Double? {
        let t = s.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard let v = Double(t), v.isFinite, v >= 0, v <= 100_000 else { return nil }
        return v
    }
}

enum Legal {
    static let estimate = "אומדן ברוטו בלבד: שעות העבודה כפול התעריף לשעה. לא כולל שעות נוספות, תוספות שבת וחג, נסיעות, ניכויים ומס. תלוש השכר הוא הקובע."
    static let credit = "מיזם הכלים של גילעד רחמים"
}

extension Array where Element == Shift {
    func inMonth(_ month: Date) -> [Shift] {
        let cal = Calendar(identifier: .gregorian)
        return filter { cal.isDate($0.start, equalTo: month, toGranularity: .month) }
            .sorted { $0.start < $1.start }
    }
    /// סיכום של משמרות שהסתיימו
    func totals(defaultWage: Double) -> (seconds: Double, pay: Double, days: Int) {
        let done = filter { $0.end != nil }
        let cal = Calendar(identifier: .gregorian)
        return (done.reduce(0) { $0 + $1.worked() },
                done.reduce(0) { $0 + $1.pay(defaultWage: defaultWage) },
                Set(done.map { cal.startOfDay(for: $0.start) }).count)
    }
}
