import SwiftUI

enum Theme {
    static let lime = Color(red: 0.75, green: 0.95, blue: 0.16)
    static let coal = Color(red: 0.075, green: 0.086, blue: 0.098)
    static let card = Color(red: 0.13, green: 0.148, blue: 0.165)
}

/// כפתור מלא: צבעים מפורשים, כדי שהכיתוב לא ייעלם
struct FilledButton: ButtonStyle {
    var fill = Theme.lime
    var text = Theme.coal
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(text)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(fill, in: RoundedRectangle(cornerRadius: 14))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
