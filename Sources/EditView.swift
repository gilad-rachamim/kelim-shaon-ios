import SwiftUI

struct EditView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var shift: Shift
    @State private var isOpen: Bool
    @State private var end: Date
    @State private var breakText: String
    @State private var wageText: String
    @State private var error: String?
    @State private var confirmDelete = false
    private let original: Shift
    private let initialBreakText: String

    init(shift: Shift) {
        original = shift
        _shift = State(initialValue: shift)
        _isOpen = State(initialValue: shift.end == nil)
        _end = State(initialValue: shift.end ?? Date())
        initialBreakText = "\(Int(shift.totalBreak(now: Date()) / 60))"
        _breakText = State(initialValue: initialBreakText)
        _wageText = State(initialValue: shift.wage.map { String(format: "%g", $0) } ?? "")
    }

    private var exists: Bool { store.shifts.contains { $0.id == shift.id } }

    var body: some View {
        NavigationStack {
            Form {
                Section("זמנים") {
                    DatePicker("כניסה", selection: $shift.start)
                    if original.end == nil && exists {
                        Toggle("עדיין בעבודה", isOn: $isOpen)
                    }
                    if !isOpen {
                        DatePicker("יציאה", selection: $end)
                    }
                }
                Section {
                    LabeledContent("הפסקה (דקות)") {
                        TextField("0", text: $breakText)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                    }
                    LabeledContent("תעריף לשעה (₪)") {
                        TextField("לפי ההגדרות", text: $wageText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                    TextField("הערה (לא חובה)", text: $shift.note)
                } header: {
                    Text("פרטים")
                } footer: {
                    Text("תעריף למשמרת ממלאים רק אם הוא שונה מהרגיל.")
                }
                if exists {
                    Section {
                        Button("מחיקת המשמרת", role: .destructive) { confirmDelete = true }
                    }
                }
            }
            .navigationTitle(exists ? "עריכת משמרת" : "משמרת חדשה")
            .navigationBarTitleDisplayMode(.inline)
            // חלון קופץ ולא שורה בתחתית הטופס: בטלפון קטן השורה מתחת למסך ונראה שהשמירה לא עושה כלום
            .alert("המשמרת לא נשמרה", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } }), presenting: error) { _ in
                Button("הבנתי", role: .cancel) {}
            } message: { Text(verbatim: $0) }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("סגור") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("שמירה") { save() } }
            }
            .confirmationDialog("למחוק את המשמרת?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("מחיקה", role: .destructive) { store.delete(shift.id); dismiss() }
                Button("ביטול", role: .cancel) {}
            }
        }
    }

    private func save() {
        var s = shift
        guard let minutes = Fmt.parseNumber(breakText.isEmpty ? "0" : breakText) else {
            error = "מספר דקות ההפסקה לא תקין."; return
        }
        // הפסקה שלא שונתה נשמרת בדיוק כפי שהייתה (כולל הפסקה פתוחה)
        let unchanged = breakText == initialBreakText
        if !(unchanged && isOpen) {
            s.breakSeconds = unchanged ? original.totalBreak(now: original.end ?? end) : minutes * 60
            s.breakStart = nil
        }
        if wageText.trimmingCharacters(in: .whitespaces).isEmpty {
            s.wage = nil
        } else if let w = Fmt.parseNumber(wageText) {
            s.wage = w
        } else {
            error = "התעריף לא תקין."; return
        }
        s.end = isOpen ? nil : end
        if let e = s.end {
            if e <= s.start { error = "שעת היציאה צריכה להיות אחרי שעת הכניסה."; return }
            if e.timeIntervalSince(s.start) > 48 * 3600 { error = "משמרת ארוכה מ-48 שעות. בדקו את התאריכים."; return }
            if s.breakSeconds >= e.timeIntervalSince(s.start) { error = "ההפסקה ארוכה מהמשמרת."; return }
        } else if s.start > Date() {
            error = "שעת הכניסה בעתיד."; return
        }
        if let other = store.overlap(with: s) {
            error = "המשמרת חופפת למשמרת של \(Fmt.day(other.start)) בשעה \(Fmt.time(other.start))."; return
        }
        store.upsert(s)
        dismiss()
    }
}
