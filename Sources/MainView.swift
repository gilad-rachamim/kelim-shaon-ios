import SwiftUI

struct MainView: View {
    @EnvironmentObject var store: Store
    @Environment(\.scenePhase) private var phase
    @AppStorage("seenGuide") private var seenGuide = false
    @State private var month = Date()
    @State private var editing: Shift?
    @State private var toDelete: Shift?
    @State private var showGuide = false
    @State private var showSettings = false
    @State private var showReport = false

    private var list: [Shift] { store.shifts.inMonth(month) }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    PunchCard()
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
                Section {
                    monthBar
                    summary
                    Button { editing = newShift() } label: {
                        Label("הוספת משמרת ידנית", systemImage: "plus")
                    }
                    Button { showReport = true } label: {
                        Label("דוח חודשי: PDF או CSV", systemImage: "square.and.arrow.up")
                    }
                    .disabled(list.allSatisfy { $0.end == nil })
                } header: {
                    Text("הפנקס החודשי")
                }
                .listRowBackground(Theme.card)
                Section {
                    if list.isEmpty {
                        Text("עדיין אין משמרות בחודש הזה.").foregroundStyle(.secondary)
                    }
                    ForEach(list.reversed()) { s in
                        Button { editing = s } label: { ShiftRow(shift: s, wage: store.wage) }
                            .swipeActions {
                                Button { toDelete = s } label: { Label("מחיקה", systemImage: "trash") }
                                    .tint(.red)
                            }
                    }
                } footer: {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(Legal.estimate)
                        Text("בחינם, בלי הרשמה ובלי פרסומות. \(Legal.credit).")
                    }
                }
                .listRowBackground(Theme.card)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.coal)
            .navigationTitle("שעון נוכחות")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showGuide = true } label: { Image(systemName: "questionmark.circle") }
                        .accessibilityLabel("מדריך")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: { Image(systemName: "gearshape") }
                        .accessibilityLabel("הגדרות")
                }
            }
        }
        .sheet(item: $editing) { EditView(shift: $0).rtlSheet() }
        .sheet(isPresented: $showSettings) { SettingsView().rtlSheet() }
        .sheet(isPresented: $showReport) { ReportView(month: month).rtlSheet() }
        .fullScreenCover(isPresented: $showGuide) {
            GuideView { seenGuide = true; showGuide = false }.rtlSheet()
        }
        .confirmationDialog("למחוק את המשמרת?", isPresented: Binding(get: { toDelete != nil }, set: { if !$0 { toDelete = nil } }),
                            titleVisibility: .visible, presenting: toDelete) { s in
            Button("מחיקה", role: .destructive) { store.delete(s.id) }
            Button("ביטול", role: .cancel) {}
        }
        .onChange(of: phase) { _, p in if p == .active { store.syncReminder() } }
        // החתמת כניסה כשמוצג חודש אחר (למשל אחרי שהחודש התחלף): עוברים לחודש של המשמרת
        .onChange(of: store.open?.id) { _, _ in if let s = store.open { month = s.start } }
        .onAppear {
            #if DEBUG
            let args = ProcessInfo.processInfo.arguments
            if args.contains("-edit") { editing = store.shifts.first }
            if args.contains("-settings") { showSettings = true }
            if args.contains("-report") { showReport = true }
            if args.contains("-demo") { return }
            #endif
            if !seenGuide { showGuide = true }
        }
    }

    private var monthBar: some View {
        HStack {
            Button { move(-1) } label: { Image(systemName: "chevron.backward").frame(width: 44, height: 32) }
                .accessibilityLabel("החודש הקודם")
            Spacer()
            Text(verbatim: Fmt.month(month)).font(.headline)
            Spacer()
            Button { move(1) } label: { Image(systemName: "chevron.forward").frame(width: 44, height: 32) }
                .accessibilityLabel("החודש הבא")
        }
        .buttonStyle(.borderless)
    }

    private var summary: some View {
        let t = list.totals(defaultWage: store.wage)
        return VStack(spacing: 10) {
            HStack {
                Stat(title: "שעות", value: Fmt.hours(t.seconds))
                Stat(title: "ימי עבודה", value: "\(t.days)")
                Stat(title: "שכר משוער", value: t.pay > 0 ? Fmt.money(t.pay) : "-")
            }
            if store.wage == 0 {
                Button("הגדירו שכר לשעה כדי לראות אומדן") { showSettings = true }
                    .font(.footnote)
                    .buttonStyle(.borderless)
            }
        }
        .padding(.vertical, 4)
    }

    private func move(_ by: Int) {
        month = Calendar(identifier: .gregorian).date(byAdding: .month, value: by, to: month) ?? month
    }

    private func newShift() -> Shift {
        // ברירת מחדל: היום (או ה-1 בחודש המוצג), 09:00 עד 17:00
        let cal = Calendar(identifier: .gregorian)
        var day = Date()
        if !cal.isDate(month, equalTo: day, toGranularity: .month) {
            day = cal.dateInterval(of: .month, for: month)?.start ?? month
        }
        let start = cal.date(bySettingHour: 9, minute: 0, second: 0, of: day) ?? day
        return Shift(start: start, end: start.addingTimeInterval(8 * 3600))
    }
}

struct Stat: View {
    let title: String
    let value: String
    var body: some View {
        VStack(spacing: 2) {
            Text(verbatim: value)
                .font(.title3.weight(.bold).monospacedDigit())
                .foregroundStyle(Theme.lime)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

struct ShiftRow: View {
    let shift: Shift
    let wage: Double
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // בטקסט ענק שלוש עמודות לא נכנסות לרוחב, והשעות נשברות באמצע: עוברים לשורות
        let big = typeSize.isAccessibilitySize
        let layout = big ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 12))
        layout {
            if big {
                Text(verbatim: "\(Fmt.day(shift.start)) · \(weekday)").font(.headline)
            } else {
                VStack(spacing: 2) {
                    Text(verbatim: Fmt.day(shift.start)).font(.headline.monospacedDigit())
                    Text(verbatim: weekday).font(.caption2).foregroundStyle(.secondary)
                }
                .frame(width: 52)
            }
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(verbatim: Fmt.time(shift.start))
                    Text("עד").foregroundStyle(.secondary)
                    Text(verbatim: shift.end.map(Fmt.time) ?? "עכשיו")
                }
                .font(.body.monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                if shift.breakSeconds >= 60 {
                    Text(verbatim: "הפסקה \(Int(shift.breakSeconds / 60)) דק׳").font(.caption).foregroundStyle(.secondary)
                }
                if !shift.note.isEmpty {
                    Text(verbatim: shift.note).font(.caption).foregroundStyle(.secondary).lineLimit(big ? 3 : 1)
                }
            }
            if !big { Spacer() }
            if shift.end != nil {
                VStack(alignment: big ? .leading : .trailing, spacing: 2) {
                    Text(verbatim: Fmt.hours(shift.worked())).font(.headline.monospacedDigit()).foregroundStyle(Theme.lime)
                    if shift.pay(defaultWage: wage) > 0 {
                        Text(verbatim: Fmt.money(shift.pay(defaultWage: wage))).font(.caption).foregroundStyle(.secondary)
                    }
                }
            } else {
                Text("פתוחה").font(.caption.bold()).foregroundStyle(Theme.lime)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(.white)
        .contentShape(Rectangle())
    }

    private var weekday: String { Fmt.weekday(shift.start).replacingOccurrences(of: "יום ", with: "") }
}

extension View {
    func rtlSheet() -> some View {
        self.environment(\.layoutDirection, .rightToLeft)
            .environment(\.locale, Fmt.locale)
            .preferredColorScheme(.dark)
            .tint(Theme.lime)
    }
}
