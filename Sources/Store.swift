import Foundation
import UserNotifications

@MainActor
final class Store: ObservableObject {
    @Published private(set) var shifts: [Shift] = []
    @Published var wage: Double { didSet { defaults.set(wage, forKey: "wage") } }
    @Published var reminderOn: Bool { didSet { defaults.set(reminderOn, forKey: "reminderOn"); syncReminder() } }
    @Published var reminderHours: Double { didSet { defaults.set(reminderHours, forKey: "reminderHours"); syncReminder() } }

    private let persist: Bool
    private let defaults = UserDefaults.standard
    private let file = URL.documentsDirectory.appending(path: "shifts.json")

    init(demo: [Shift]? = nil) {
        persist = demo == nil
        wage = demo == nil ? UserDefaults.standard.double(forKey: "wage") : 45
        reminderOn = demo == nil && UserDefaults.standard.bool(forKey: "reminderOn")
        let h = UserDefaults.standard.double(forKey: "reminderHours")
        reminderHours = h > 0 ? h : 9
        if let demo { shifts = demo; return }
        guard let data = try? Data(contentsOf: file) else { return }
        if let list = try? JSONDecoder().decode([Shift].self, from: data) {
            shifts = list
        } else {
            // קובץ פגום: שומרים עותק לפני שמשהו ידרוס אותו
            try? data.write(to: URL.documentsDirectory.appending(path: "shifts-damaged-\(Int(Date().timeIntervalSince1970)).json"))
        }
    }

    var open: Shift? { shifts.first { $0.end == nil } }

    func punchIn(now: Date = Date()) {
        guard open == nil else { return }
        shifts.append(Shift(start: now))
        save()
    }

    func punchOut(now: Date = Date()) {
        guard var s = open else { return }
        s.breakSeconds = s.totalBreak(now: now)
        s.breakStart = nil
        s.end = now
        upsert(s)
    }

    func toggleBreak(now: Date = Date()) {
        guard var s = open else { return }
        if s.breakStart != nil {
            s.breakSeconds = s.totalBreak(now: now)
            s.breakStart = nil
        } else {
            s.breakStart = now
        }
        upsert(s)
    }

    func upsert(_ s: Shift) {
        if let i = shifts.firstIndex(where: { $0.id == s.id }) { shifts[i] = s } else { shifts.append(s) }
        save()
    }

    func delete(_ id: UUID) {
        shifts.removeAll { $0.id == id }
        save()
    }

    /// משמרת אחרת שחופפת בזמן
    func overlap(with s: Shift) -> Shift? {
        let far = Date.distantFuture
        return shifts.first { $0.id != s.id && s.start < ($0.end ?? far) && $0.start < (s.end ?? far) }
    }

    private func save() {
        syncReminder()
        guard persist else { return }
        if let data = try? JSONEncoder().encode(shifts) {
            try? data.write(to: file, options: .atomic)
        }
    }

    // MARK: תזכורת יציאה

    func syncReminder() {
        guard persist else { return }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["punchOut"])
        guard reminderOn, let s = open else { return }
        let delay = s.start.addingTimeInterval(reminderHours * 3600).timeIntervalSinceNow
        guard delay > 1 else { return }
        let content = UNMutableNotificationContent()
        content.title = "שכחת להחתים יציאה?"
        content.body = "נכנסת בשעה \(Fmt.time(s.start)). אם סיימת, החתימו יציאה."
        content.sound = .default
        center.add(UNNotificationRequest(identifier: "punchOut", content: content,
                                         trigger: UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)))
    }
}

final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
