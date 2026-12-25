import SwiftUI

extension Color {
    static func dyn(_ light: UInt, _ dark: UInt) -> Color {
        Color(uiColor: UIColor { t in
            let h = t.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((h >> 16) & 255) / 255, green: CGFloat((h >> 8) & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: 1)
        })
    }
    static let paper = dyn(0xFDFCF6, 0x14161C)
    static let grid = dyn(0xC9DCF0, 0x252D3C)
    static let pen = dyn(0x17336B, 0xD8E4FF)
    static let margin = Color(red: 0.89, green: 0.28, blue: 0.28)
}

/// רקע נייר משבצות – הסימן של האפליקציה
struct GraphPaper: View {
    var body: some View {
        Canvas { ctx, size in
            var lines = Path()
            for x in stride(from: 0, through: size.width, by: 22) { lines.move(to: CGPoint(x: x, y: 0)); lines.addLine(to: CGPoint(x: x, y: size.height)) }
            for y in stride(from: 0, through: size.height, by: 22) { lines.move(to: CGPoint(x: 0, y: y)); lines.addLine(to: CGPoint(x: size.width, y: y)) }
            ctx.stroke(lines, with: .color(.grid), lineWidth: 0.8)
        }
        .background(Color.paper)
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// פס מרקר מאחורי טקסט, נמרח מימין לשמאל
struct Highlight: View {
    let text: String
    let color: Color
    var font: Font = .title2.weight(.bold)
    var delay = 0.0
    @State private var drawn = false
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        Text(text).font(font).foregroundStyle(Color.pen)
            .padding(.horizontal, 8).padding(.vertical, 2)
            .background(alignment: .leading) {
                RoundedRectangle(cornerRadius: 6).fill(color.opacity(0.55))
                    .scaleEffect(x: drawn || still ? 1 : 0, anchor: .leading)
                    .rotationEffect(.degrees(-1.2))
            }
            .onAppear { withAnimation(.easeOut(duration: 0.45).delay(delay)) { drawn = true } }
    }
}

@main
struct MaarechetApp: App {
    @StateObject private var store = Store()
    @Environment(\.scenePhase) private var phase
    #if DEBUG
    // בדיקות UI: מתחילים ממצב נקי
    init() {
        guard ProcessInfo.processInfo.environment["UITEST_RESET"] == "1", let id = Bundle.main.bundleIdentifier else { return }
        UserDefaults.standard.removePersistentDomain(forName: id)
    }
    #endif

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environment(\.layoutDirection, .rightToLeft)
                .environment(\.locale, Locale(identifier: "he_IL"))
                .tint(.pen)
                .onChange(of: phase) { _, now in if now != .active { store.schedule() } }
        }
    }
}
