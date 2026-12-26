import SwiftUI
import UserNotifications

@main
struct ShaonApp: App {
    @StateObject private var store: Store
    private let delegate = NotificationDelegate()

    init() {
        var demo: [Shift]? = nil
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if ProcessInfo.processInfo.environment["UITEST_RESET"] != nil {
            UserDefaults.standard.removePersistentDomain(forName: Bundle.main.bundleIdentifier!)
            try? FileManager.default.removeItem(at: URL.documentsDirectory.appending(path: "shifts.json"))
        }
        if args.contains("-selftest") { SelfTest.run() }
        if args.contains("-demo") { demo = SelfTest.demo(open: !args.contains("-closed")) }
        #endif
        _store = StateObject(wrappedValue: Store(demo: demo))
        UNUserNotificationCenter.current().delegate = delegate
    }

    var body: some Scene {
        WindowGroup {
            MainView()
                .environmentObject(store)
                .environment(\.layoutDirection, .rightToLeft)
                .environment(\.locale, Fmt.locale)
                .preferredColorScheme(.dark)
                .tint(Theme.lime)
        }
    }
}
