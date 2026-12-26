import SwiftUI

struct GuideView: View {
    let done: () -> Void
    @State private var page = 0
    private let pages: [(icon: String, title: String, text: String)] = [
        ("clock.badge.checkmark", "כרטיס נוכחות בכיס",
         "לוחצים על הכפתור הגדול כשמגיעים לעבודה, ולוחצים שוב כשיוצאים. אפשר גם לסמן הפסקות."),
        ("calendar", "פנקס חודשי",
         "כל המשמרות, השעות והשכר המשוער במקום אחד. שכחתם להחתים? מוסיפים או מתקנים ידנית."),
        ("square.and.arrow.up", "דוח ותזכורת",
         "בסוף החודש שולחים דוח PDF או CSV. אם תרצו, נזכיר לכם להחתים יציאה (נבקש אישור להתראות רק כשתפעילו את זה בהגדרות).")
    ]

    var body: some View {
        VStack(spacing: 24) {
            HStack {
                Spacer()
                Button("דלג", action: done).padding()
            }
            // גלילה: בטקסט ענק התוכן ארוך מהמסך ודחף את הכפתורים אל מחוץ לו
            ScrollView {
                VStack(spacing: 24) {
                    Image(systemName: pages[page].icon)
                        .font(.system(size: 80))
                        .foregroundStyle(Theme.lime)
                        .frame(height: 100)
                        .accessibilityHidden(true)
                    Text(pages[page].title)
                        .font(.title.bold())
                        .multilineTextAlignment(.center)
                    Text(pages[page].text)
                        .font(.title3)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 28)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: .infinity)
            HStack(spacing: 8) {
                ForEach(pages.indices, id: \.self) { i in
                    Circle().fill(i == page ? Theme.lime : Color.gray.opacity(0.5)).frame(width: 9, height: 9)
                }
            }
            Button(page == pages.count - 1 ? "מתחילים" : "הבא") {
                if page == pages.count - 1 { done() } else { withAnimation { page += 1 } }
            }
            .buttonStyle(FilledButton())
            .padding(.horizontal, 24)
            Text(Legal.credit).font(.caption).foregroundStyle(.secondary).padding(.bottom, 8)
        }
        .background(Theme.coal)
    }
}
