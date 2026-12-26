import SwiftUI
import UserNotifications

struct SettingsView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var wageText = ""
    @State private var denied = false
    @FocusState private var wageFocused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("שכר לשעה (₪)") {
                        TextField("0", text: $wageText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .focused($wageFocused)
                            .onChange(of: wageText) { _, v in
                                if v.isEmpty { store.wage = 0 } else if let w = Fmt.parseNumber(v) { store.wage = w }
                            }
                    }
                } header: {
                    Text("שכר")
                } footer: {
                    Text(Legal.estimate)
                }
                Section {
                    Toggle("תזכורת להחתים יציאה", isOn: Binding(get: { store.reminderOn }, set: setReminder))
                    if store.reminderOn {
                        Stepper(value: $store.reminderHours, in: 1...16, step: 0.5) {
                            Text(verbatim: "אחרי \(String(format: "%g", store.reminderHours)) שעות מהכניסה")
                        }
                    }
                    if denied {
                        Text("ההתראות חסומות. אפשר לאשר אותן בהגדרות האייפון.").foregroundStyle(.orange)
                        Button("פתיחת ההגדרות") {
                            if let u = URL(string: UIApplication.openSettingsURLString) { openURL(u) }
                        }
                    }
                } header: {
                    Text("תזכורת")
                }
                Section("אודות") {
                    Text("בחינם, בלי הגבלה, בלי הרשמה, בלי פרסומות. הכול נשמר במכשיר בלבד.")
                    Text(Legal.credit)
                }
            }
            .navigationTitle("הגדרות")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("סגור") { dismiss() } }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("סיום") { wageFocused = false }
                }
            }
            .onAppear { wageText = store.wage > 0 ? String(format: "%g", store.wage) : "" }
        }
    }

    private func setReminder(_ on: Bool) {
        guard on else { store.reminderOn = false; denied = false; return }
        Task { @MainActor in
            let ok = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
            store.reminderOn = ok
            denied = !ok
        }
    }
}
