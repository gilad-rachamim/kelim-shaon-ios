import SwiftUI
import UIKit

enum Report {
    static func fileName(_ month: Date, _ ext: String) -> URL {
        FileManager.default.temporaryDirectory.appending(path: "shaon-\(Fmt.date(month, "yyyy-MM")).\(ext)")
    }

    private static func done(_ shifts: [Shift], _ month: Date) -> [Shift] {
        shifts.inMonth(month).filter { $0.end != nil }
    }

    static func csvText(shifts: [Shift], month: Date, wage: Double) -> String {
        func cell(_ s: String) -> String {
            // מניעת נוסחאות בגיליון אלקטרוני
            let safe = s.first.map { "=+-@\t\r".contains($0) } == true ? "'" + s : s
            return "\"" + safe.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        func num(_ v: Double) -> String { String(format: "%.2f", v) }
        var rows = [["תאריך", "יום", "כניסה", "יציאה", "תאריך יציאה", "הפסקה (דקות)", "שעות", "שעות עשרוני", "תעריף", "שכר משוער", "הערה"]]
        let list = done(shifts, month)
        for s in list {
            rows.append([Fmt.date(s.start, "dd/MM/yyyy"), Fmt.weekday(s.start), Fmt.time(s.start), Fmt.time(s.end!),
                         Fmt.date(s.end!, "dd/MM/yyyy"), "\(Int(s.breakSeconds / 60))", Fmt.hours(s.worked()),
                         num(s.worked() / 3600), num(s.wage ?? wage), num(s.pay(defaultWage: wage)), s.note])
        }
        let t = list.totals(defaultWage: wage)
        rows.append(["סה\"כ", "", "", "", "", "", Fmt.hours(t.seconds), num(t.seconds / 3600), "", num(t.pay), Legal.estimate])
        // BOM כדי ש-Excel יציג עברית
        return "\u{FEFF}" + rows.map { $0.map(cell).joined(separator: ",") }.joined(separator: "\r\n") + "\r\n"
    }

    static func csv(shifts: [Shift], month: Date, wage: Double) -> URL? {
        let url = fileName(month, "csv")
        do {
            try csvText(shifts: shifts, month: month, wage: wage).write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch { return nil }
    }

    static func pdf(shifts: [Shift], month: Date, wage: Double) -> URL? {
        let url = fileName(month, "pdf")
        let page = CGRect(x: 0, y: 0, width: 595, height: 842)
        let margin: CGFloat = 36
        let list = done(shifts, month)
        let total = list.totals(defaultWage: wage)

        func draw(_ text: String, _ rect: CGRect, size: CGFloat = 10, bold: Bool = false,
                  align: NSTextAlignment = .right, color: UIColor = .black, wrap: Bool = false) {
            let p = NSMutableParagraphStyle()
            p.alignment = align
            p.baseWritingDirection = .rightToLeft
            p.lineBreakMode = wrap ? .byWordWrapping : .byTruncatingTail
            (text as NSString).draw(in: rect, withAttributes: [
                .font: UIFont.systemFont(ofSize: size, weight: bold ? .bold : .regular),
                .foregroundColor: color, .paragraphStyle: p])
        }

        // עמודות מימין לשמאל
        let columns: [(String, CGFloat)] = [("תאריך", 48), ("יום", 62), ("כניסה", 42), ("יציאה", 42),
                                            ("הפסקה", 42), ("שעות", 45), ("שכר משוער", 72), ("הערה", 170)]
        func row(_ values: [String], y: CGFloat, bold: Bool) {
            var right = page.width - margin
            for (i, v) in values.enumerated() {
                let w = columns[i].1
                draw(v, CGRect(x: right - w, y: y, width: w - 4, height: 15), size: 9.5, bold: bold)
                right -= w
            }
        }
        func line(_ y: CGFloat) {
            UIColor.lightGray.setFill()
            UIRectFill(CGRect(x: margin, y: y, width: page.width - margin * 2, height: 0.5))
        }

        let renderer = UIGraphicsPDFRenderer(bounds: page)
        do {
            try renderer.writePDF(to: url) { ctx in
                var y: CGFloat = 0
                let width = page.width - margin * 2
                func newPage() {
                    ctx.beginPage()
                    draw("דוח שעות עבודה: \(Fmt.month(month))", CGRect(x: margin, y: margin, width: width, height: 26), size: 18, bold: true)
                    draw(Legal.credit, CGRect(x: margin, y: page.height - 30, width: width, height: 14), size: 8, align: .center, color: .darkGray)
                    y = margin + 40
                    row(columns.map { $0.0 }, y: y, bold: true)
                    y += 17
                    line(y)
                    y += 4
                }
                newPage()
                for s in list {
                    if y > page.height - 60 { newPage() }
                    let pay = s.pay(defaultWage: wage)
                    let nextDay = !Calendar.current.isDate(s.start, inSameDayAs: s.end!)
                    row([Fmt.day(s.start), Fmt.weekday(s.start).replacingOccurrences(of: "יום ", with: ""),
                         Fmt.time(s.start), Fmt.time(s.end!) + (nextDay ? "*" : ""),
                         "\(Int(s.breakSeconds / 60))", Fmt.hours(s.worked()),
                         pay > 0 ? Fmt.money(pay) : "-", s.note.replacingOccurrences(of: "\n", with: " ")], y: y, bold: false)
                    y += 17
                }
                if y > page.height - 150 { newPage() }
                line(y)
                y += 10
                draw("סה\"כ שעות: \(Fmt.hours(total.seconds))   |   ימי עבודה: \(total.days)", CGRect(x: margin, y: y, width: width, height: 18), size: 12, bold: true)
                y += 20
                draw("שכר ברוטו משוער: \(total.pay > 0 ? Fmt.money(total.pay) : "לא הוגדר תעריף")", CGRect(x: margin, y: y, width: width, height: 18), size: 12, bold: true)
                y += 24
                draw(Legal.estimate + " כוכבית ליד שעת היציאה: למחרת. הפסקה בדקות.", CGRect(x: margin, y: y, width: width, height: 44), size: 9, color: .darkGray, wrap: true)
            }
            return url
        } catch { return nil }
    }
}

struct ReportView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let month: Date
    @State private var pdf: URL?
    @State private var csv: URL?
    @State private var ready = false

    var body: some View {
        let t = store.shifts.inMonth(month).totals(defaultWage: store.wage)
        NavigationStack {
            ScrollView {
            VStack(spacing: 16) {
                Text(verbatim: Fmt.month(month)).font(.title.bold())
                HStack {
                    Stat(title: "שעות", value: Fmt.hours(t.seconds))
                    Stat(title: "ימי עבודה", value: "\(t.days)")
                    Stat(title: "שכר משוער", value: t.pay > 0 ? Fmt.money(t.pay) : "-")
                }
                if let pdf {
                    ShareLink(item: pdf) { Label("שליחת דוח PDF", systemImage: "doc.richtext") }
                        .buttonStyle(FilledButton())
                }
                if let csv {
                    ShareLink(item: csv) { Label("שליחת קובץ CSV לאקסל", systemImage: "tablecells") }
                        .buttonStyle(FilledButton(fill: .white))
                }
                if ready && (pdf == nil || csv == nil) {
                    Text("יצירת הקובץ נכשלה. נסו שוב.").foregroundStyle(.red)
                }
                Text(Legal.estimate).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            .padding()
            }
            .navigationTitle("דוח חודשי")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("סגור") { dismiss() } }
            }
            .onAppear {
                pdf = Report.pdf(shifts: store.shifts, month: month, wage: store.wage)
                csv = Report.csv(shifts: store.shifts, month: month, wage: store.wage)
                ready = true
            }
        }
    }
}
