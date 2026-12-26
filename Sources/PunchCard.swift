import SwiftUI

/// כרטיס הנוכחות: חותמת שעה וכפתור החתמה ענק
struct PunchCard: View {
    @EnvironmentObject var store: Store
    @State private var stamp: (title: String, time: Date)?
    @State private var stamped = true
    @State private var punches = 0

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            content(now: context.date)
        }
        .sensoryFeedback(.impact(weight: .heavy), trigger: punches)
    }

    private func content(now: Date) -> some View {
        let open = store.open
        let onBreak = open?.breakStart != nil
        return VStack(spacing: 16) {
            HStack(spacing: 14) {
                ForEach(0..<7, id: \.self) { _ in
                    Circle().fill(Theme.coal).frame(width: 9, height: 9)
                }
            }
            Text(verbatim: "\(Fmt.weekday(now)), \(Fmt.date(now, "d בMMMM"))")
                .font(.subheadline).foregroundStyle(.secondary)
            ZStack {
                if let open {
                    VStack(spacing: 4) {
                        Text(verbatim: clock(open.worked(now: now), since: open, now: now))
                            .font(.system(size: 52, weight: .heavy, design: .monospaced))
                            .foregroundStyle(onBreak ? Color.orange : .white)
                        Text(verbatim: onBreak ? "בהפסקה (\(Int(open.totalBreak(now: now) / 60)) דק׳)" : "בעבודה מאז \(Fmt.time(open.start))")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                } else {
                    VStack(spacing: 4) {
                        Text(verbatim: Fmt.time(now))
                            .font(.system(size: 52, weight: .heavy, design: .monospaced))
                        Text("לא בעבודה כרגע").font(.callout).foregroundStyle(.secondary)
                    }
                }
            }
            .frame(minHeight: 84)

            stampView

            Button {
                punch(isIn: open == nil)
            } label: {
                VStack(spacing: 6) {
                    Image(systemName: open == nil ? "arrow.down.to.line" : "arrow.up.to.line")
                        .font(.system(size: 34, weight: .bold))
                    Text(open == nil ? "החתמת כניסה" : "החתמת יציאה")
                        .font(.system(size: 28, weight: .heavy))
                }
                .foregroundStyle(Theme.coal)
                .frame(maxWidth: .infinity)
                .frame(height: 130)
                .background(open == nil ? Theme.lime : Color.white, in: RoundedRectangle(cornerRadius: 28))
                .shadow(color: (open == nil ? Theme.lime : .white).opacity(0.35), radius: 14)
            }
            .buttonStyle(.plain)

            if open != nil {
                Button { store.toggleBreak() } label: {
                    Label(onBreak ? "סיום הפסקה" : "יציאה להפסקה", systemImage: onBreak ? "play.fill" : "pause.fill")
                }
                .buttonStyle(FilledButton(fill: onBreak ? .orange : Theme.coal, text: onBreak ? Theme.coal : .white))
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(Theme.lime.opacity(0.35), lineWidth: 1))
    }

    @ViewBuilder private var stampView: some View {
        if let stamp {
            Text(verbatim: "\(stamp.title) · \(Fmt.time(stamp.time))")
                .font(.system(.headline, design: .monospaced).weight(.heavy))
                .foregroundStyle(Theme.lime)
                .padding(.horizontal, 14).padding(.vertical, 6)
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.lime, lineWidth: 3))
                .rotationEffect(.degrees(-5))
                .scaleEffect(stamped ? 1 : 2.4)
                .opacity(stamped ? 1 : 0)
        }
    }

    private func clock(_ worked: Double, since s: Shift, now: Date) -> String {
        let raw = max(0, Int(now.timeIntervalSince(s.start) - s.totalBreak(now: now)))
        return String(format: "%d:%02d:%02d", raw / 3600, raw / 60 % 60, raw % 60)
    }

    private func punch(isIn: Bool) {
        let now = Date()
        if isIn { store.punchIn(now: now) } else { store.punchOut(now: now) }
        stamp = (isIn ? "כניסה" : "יציאה", now)
        punches += 1
        stamped = false
        withAnimation(.spring(response: 0.3, dampingFraction: 0.55).delay(0.05)) { stamped = true }
    }
}
