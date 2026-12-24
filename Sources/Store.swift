import SwiftUI
import UserNotifications

/// מערכת של ילד או כיתה. אותו מבנה כמו בכלי שבאתר: תא לפי "שיעור_יום".
struct Sheet: Codable, Identifiable, Equatable {
    var id = UUID()
    var name = ""
    var rows = 8
    var friday = true
    var showHours = false
    var cells: [String: String] = [:]
    var hours: [Int: String] = [:]

    var days: Int { friday ? 6 : 5 }
    func text(_ row: Int, _ day: Int) -> String { (cells["\(row)_\(day)"] ?? "").trimmingCharacters(in: .whitespaces) }
    func lessons(_ day: Int) -> [(n: Int, subject: String, hour: String)] {
        guard day < days else { return [] }
        return (0..<rows).compactMap { r in
            let t = text(r, day)
            return t.isEmpty ? nil : (r + 1, t, hours[r] ?? "")
        }
    }
    var isEmpty: Bool { cells.values.allSatisfy { $0.trimmingCharacters(in: .whitespaces).isEmpty } }
}

struct Saved: Codable {
    var sheets = [Sheet()]
    var current = 0
    /// מקצוע ← מספר המרקר
    var markers: [String: Int] = [:]
    var remind = false
    var hour = 7
    var minute = 0
}

enum Marker {
    static let names = ["צהוב", "ורוד", "ירוק", "כחול", "כתום", "סגול"]
    static let colors: [Color] = [
        Color(red: 1, green: 0.86, blue: 0.25), Color(red: 1, green: 0.55, blue: 0.7), Color(red: 0.5, green: 0.85, blue: 0.55),
        Color(red: 0.5, green: 0.77, blue: 1), Color(red: 1, green: 0.66, blue: 0.3), Color(red: 0.76, green: 0.65, blue: 1)
    ]
}

let dayNames = ["ראשון", "שני", "שלישי", "רביעי", "חמישי", "שישי", "שבת"]
let subjects = ["חשבון", "עברית", "תורה", "נביא", "משנה", "גמרא", "אנגלית", "מדעים", "ערבית", "היסטוריה",
                "גאוגרפיה", "ספרות", "לשון", "מחשבים", "אומנות", "מוזיקה", "ספורט", "חינוך", "תפילה", "הפסקה"]

@MainActor
final class Store: ObservableObject {
    @Published var data = Saved() { didSet { save() } }
    let demo = UserDefaults.standard.bool(forKey: "demo")
    private let key = "maarechet"

    init() {
        if demo { data = Store.sample; return }
        if let raw = UserDefaults.standard.data(forKey: key), let saved = try? JSONDecoder().decode(Saved.self, from: raw), !saved.sheets.isEmpty {
            data = saved
        }
    }

    var sheet: Sheet {
        get { data.sheets[min(data.current, data.sheets.count - 1)] }
        set { data.sheets[min(data.current, data.sheets.count - 1)] = newValue }
    }

    func title(_ i: Int) -> String { data.sheets[i].name.isEmpty ? "מערכת \(i + 1)" : data.sheets[i].name }

    func color(_ subject: String) -> Color {
        if let m = data.markers[subject], Marker.colors.indices.contains(m) { return Marker.colors[m] }
        // מקצוע מהרשימה מקבל צבע לפי מקומו, כדי שהצבעים יתפזרו
        let sum = subjects.firstIndex(of: subject) ?? subject.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        return Marker.colors[sum % Marker.colors.count]
    }

    /// רווח שנשאר אחרי ההקלדה לא מפריד בין הצבע למקצוע שבתא
    func setMarker(_ i: Int, for subject: String) { data.markers[subject.trimmingCharacters(in: .whitespaces)] = i }

    func addSheet() {
        guard data.sheets.count < 8 else { return }
        data.sheets.append(Sheet())
        data.current = data.sheets.count - 1
    }

    func deleteCurrent() {
        guard data.sheets.count > 1 else { return }
        data.sheets.remove(at: min(data.current, data.sheets.count - 1))
        data.current = 0
    }

    func shareText(days: [Int]) -> String {
        var t = "🗓️ \(sheet.name.isEmpty ? "מערכת שעות" : sheet.name)\n"
        for d in days {
            let list = sheet.lessons(d)
            if list.isEmpty { continue }
            t += "\nיום \(dayNames[d]):\n" + list.map { "\($0.n). \($0.subject)" + ($0.hour.isEmpty ? "" : " (\($0.hour))") }.joined(separator: "\n") + "\n"
        }
        return t + "\nhttps://hakelim.com/kelim/hadpasa/maarechet-shaot/"
    }

    private func save() {
        guard !demo else { return }
        if let raw = try? JSONEncoder().encode(data) { UserDefaults.standard.set(raw, forKey: key) }
    }

    // MARK: תזכורת בוקר עם המקצועות של היום – חוזרת כל שבוע

    func setReminder(_ on: Bool) {
        guard on else { data.remind = false; return schedule() }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { ok, _ in
            DispatchQueue.main.async { self.data.remind = ok; self.schedule() }
        }
    }

    func schedule() {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        guard data.remind, !demo else { return }
        for day in 0..<6 {
            let parts = data.sheets.indices.compactMap { i -> String? in
                let list = data.sheets[i].lessons(day).map(\.subject)
                guard !list.isEmpty else { return nil }
                return (data.sheets.count > 1 ? "\(title(i)): " : "") + list.joined(separator: " · ")
            }
            guard !parts.isEmpty else { continue }
            let content = UNMutableNotificationContent()
            content.title = "מה יש היום? יום \(dayNames[day])"
            content.body = parts.joined(separator: "\n")
            content.sound = .default
            var comps = DateComponents()
            comps.weekday = day + 1
            comps.hour = data.hour
            comps.minute = data.minute
            center.add(UNNotificationRequest(identifier: "day\(day)", content: content,
                                             trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)))
        }
    }

    static var sample: Saved {
        var s = Sheet(name: "נועם · כיתה ד", showHours: true)
        let week = [["תפילה", "חשבון", "עברית", "מדעים", "ספורט"], ["תפילה", "תורה", "אנגלית", "חשבון", "אומנות"],
                    ["תפילה", "עברית", "ערבית", "נביא", "מוזיקה"], ["תפילה", "חשבון", "תורה", "מחשבים", "חינוך"],
                    ["תפילה", "משנה", "עברית", "אנגלית", "ספורט"], ["תפילה", "תורה", "חינוך"]]
        for (d, list) in week.enumerated() { for (r, t) in list.enumerated() { s.cells["\(r)_\(d)"] = t } }
        for (r, h) in ["8:00", "8:50", "10:00", "10:50", "12:00"].enumerated() { s.hours[r] = h }
        return Saved(sheets: [s, Sheet(name: "תמר")])
    }
}
