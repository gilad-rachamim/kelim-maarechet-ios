import SwiftUI

struct Cell: Identifiable {
    let row, day: Int
    var id: String { "\(row)_\(day)" }
}

struct RootView: View {
    @EnvironmentObject private var store: Store
    @AppStorage("seenGuide") private var seenGuide = false
    @State private var tab = UserDefaults.standard.string(forKey: "shot") == "week" ? 1 : 0
    @State private var guide = false
    @State private var settings = false
    @State private var cell: Cell?
    @State private var day = Calendar.current.component(.weekday, from: Date()) - 1

    var body: some View {
        NavigationStack {
            ZStack {
                GraphPaper()
                VStack(spacing: 12) {
                    children
                    Picker("", selection: $tab) { Text("היום").tag(0); Text("כל השבוע").tag(1) }.pickerStyle(.segmented).padding(.horizontal)
                    if tab == 0 { today } else { week }
                }
            }
            .navigationTitle("מערכת שעות")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button { guide = true } label: { Image(systemName: "questionmark.circle") }.accessibilityLabel("הדרכה") }
                ToolbarItem(placement: .topBarTrailing) { Button { settings = true } label: { Image(systemName: "slider.horizontal.3") }.accessibilityLabel("הגדרות") }
            }
        }
        .sheet(item: $cell) { c in CellEditor(cell: c).environment(\.layoutDirection, .rightToLeft).presentationDetents([.medium, .large]) }
        .sheet(isPresented: $settings) { SettingsView().environment(\.layoutDirection, .rightToLeft) }
        .fullScreenCover(isPresented: $guide) { GuideView { seenGuide = true; guide = false }.environment(\.layoutDirection, .rightToLeft) }
        .onAppear {
            if !seenGuide { guide = true; return }
            switch UserDefaults.standard.string(forKey: "shot") {
            case "cell": cell = Cell(row: 2, day: 2)
            case "settings": settings = true
            default: break
            }
        }
    }

    private var children: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(store.data.sheets.enumerated()), id: \.element.id) { i, _ in
                    Button(store.title(i)) { store.data.current = i }
                        .font(.subheadline.weight(.bold)).padding(.horizontal, 14).padding(.vertical, 8)
                        .foregroundStyle(i == store.data.current ? Color.paper : Color.pen)
                        .background(i == store.data.current ? Color.pen : Color.paper, in: Capsule())
                        .overlay(Capsule().stroke(Color.pen, lineWidth: 1))
                }
                if store.data.sheets.count < 8 {
                    Button { store.addSheet(); tab = 1 } label: { Label("עוד ילד", systemImage: "plus") }.font(.subheadline)
                }
            }
            .padding(.horizontal).padding(.top, 8)
        }
    }

    // MARK: היום

    private var today: some View {
        let sheet = store.sheet
        let list = sheet.lessons(day)
        let isToday = day == Calendar.current.component(.weekday, from: Date()) - 1
        return ScrollView {
            VStack(spacing: 14) {
                HStack {
                    Button { day = (day + 6) % 7 } label: { Image(systemName: "chevron.backward").frame(width: 44, height: 44) }.accessibilityLabel("היום הקודם")
                    Spacer()
                    Text((isToday ? "היום · " : "") + "יום \(dayNames[day])").font(.title.weight(.heavy)).foregroundStyle(Color.pen)
                    Spacer()
                    Button { day = (day + 1) % 7 } label: { Image(systemName: "chevron.forward").frame(width: 44, height: 44) }.accessibilityLabel("היום הבא")
                }
                if list.isEmpty {
                    Text(day >= sheet.days ? "אין לימודים. יום חופשי!" : "עוד לא נכתבו מקצועות ליום הזה.").font(.title3).foregroundStyle(Color.pen).padding(.top, 30)
                    if day < sheet.days { Button("למלא את המערכת") { tab = 1 }.buttonStyle(.borderedProminent).foregroundStyle(Color.paper) }
                } else {
                    ForEach(Array(list.enumerated()), id: \.element.n) { i, l in
                        HStack(spacing: 14) {
                            Text("\(l.n)").font(.headline).foregroundStyle(Color.margin).frame(width: 26)
                            Highlight(text: l.subject, color: store.color(l.subject), delay: Double(i) * 0.1)
                            Spacer()
                            if !l.hour.isEmpty { Text(l.hour).font(.subheadline).foregroundStyle(.secondary) }
                        }
                        .padding(.vertical, 4)
                        .id("\(day)_\(l.n)_\(store.data.current)")
                    }
                    ShareLink(item: store.shareText(days: [day])) { Label("לשלוח את היום", systemImage: "square.and.arrow.up") }
                        .buttonStyle(.bordered).padding(.top, 8)
                }
            }
            .padding(.horizontal)
        }
    }

    // MARK: כל השבוע

    private var week: some View {
        let sheet = store.sheet
        return ScrollView {
            VStack(spacing: 14) {
                Grid(horizontalSpacing: 2, verticalSpacing: 2) {
                    GridRow {
                        Text("#").frame(width: 24)
                        ForEach(0..<sheet.days, id: \.self) { d in Text(dayNames[d]).font(.caption.weight(.bold)).lineLimit(1).minimumScaleFactor(0.6).frame(maxWidth: .infinity) }
                    }
                    .foregroundStyle(Color.pen)
                    ForEach(0..<sheet.rows, id: \.self) { r in
                        GridRow {
                            VStack(spacing: 0) {
                                Text("\(r + 1)").font(.caption.weight(.bold)).foregroundStyle(Color.margin)
                                if sheet.showHours, let h = sheet.hours[r] { Text(h).font(.system(size: 8)).foregroundStyle(.secondary) }
                            }
                            .frame(width: 24)
                            ForEach(0..<sheet.days, id: \.self) { d in
                                let t = sheet.text(r, d)
                                Button { cell = Cell(row: r, day: d) } label: {
                                    Text(t).font(.caption.weight(.semibold)).lineLimit(2).minimumScaleFactor(0.6)
                                        .foregroundStyle(Color.pen)
                                        .frame(maxWidth: .infinity, minHeight: 46)
                                        .background(t.isEmpty ? Color.paper : store.color(t).opacity(0.5), in: RoundedRectangle(cornerRadius: 5))
                                        .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color.grid, lineWidth: 1))
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("יום \(dayNames[d]), שיעור \(r + 1): \(t.isEmpty ? "ריק" : t)")
                            }
                        }
                    }
                }
                Text("נוגעים בתא כדי לכתוב מקצוע").font(.footnote).foregroundStyle(.secondary)
                HStack {
                    ShareLink(item: store.shareText(days: Array(0..<sheet.days))) { Label("לשלוח את השבוע", systemImage: "square.and.arrow.up") }
                    if let image = poster() {
                        ShareLink(item: image, preview: SharePreview("מערכת שעות", image: image)) { Label("תמונה להדפסה", systemImage: "printer") }
                    }
                }
                .buttonStyle(.bordered)
            }
            .padding(.horizontal, 8)
        }
    }

    private func poster() -> Image? {
        guard !store.sheet.isEmpty else { return nil }
        let renderer = ImageRenderer(content: Poster(sheet: store.sheet, color: store.color).environment(\.layoutDirection, .rightToLeft))
        renderer.scale = 2
        return renderer.uiImage.map { Image(uiImage: $0) }
    }
}

/// דף להדפסה ולתלייה על המקרר
struct Poster: View {
    let sheet: Sheet
    let color: (String) -> Color
    var body: some View {
        VStack(spacing: 14) {
            Text(sheet.name.isEmpty ? "מערכת שעות" : sheet.name).font(.system(size: 34, weight: .heavy))
            Grid(horizontalSpacing: 3, verticalSpacing: 3) {
                GridRow {
                    Text("#")
                    ForEach(0..<sheet.days, id: \.self) { d in Text(dayNames[d]).font(.system(size: 18, weight: .bold)).frame(width: 118) }
                }
                ForEach(0..<sheet.rows, id: \.self) { r in
                    GridRow {
                        Text("\(r + 1)").font(.system(size: 16, weight: .bold))
                        ForEach(0..<sheet.days, id: \.self) { d in
                            let t = sheet.text(r, d)
                            Text(t).font(.system(size: 18, weight: .semibold)).lineLimit(2).minimumScaleFactor(0.6)
                                .frame(width: 118, height: 52)
                                .background(t.isEmpty ? Color.white : color(t).opacity(0.55))
                                .border(Color.gray.opacity(0.4))
                        }
                    }
                }
            }
            Text("hakelim.com").font(.system(size: 14))
        }
        .foregroundStyle(.black)
        .padding(30)
        .background(Color.white)
    }
}

struct CellEditor: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    let cell: Cell
    @State private var text = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("מקצוע", text: $text).font(.title2).submitLabel(.done).onSubmit { dismiss() }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 84))], spacing: 8) {
                        ForEach(subjects, id: \.self) { s in
                            Button(s) { text = s; write(); dismiss() }
                                .buttonStyle(.plain).font(.subheadline.weight(.semibold)).foregroundStyle(Color.pen)
                                .frame(maxWidth: .infinity, minHeight: 36)
                                .background(store.color(s).opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
                        }
                    }
                }
                if !text.isEmpty {
                    Section("צבע המרקר של \(text)") {
                        HStack {
                            ForEach(Marker.colors.indices, id: \.self) { i in
                                Button { store.setMarker(i, for: text) } label: {
                                    Circle().fill(Marker.colors[i]).frame(width: 36, height: 36)
                                        .overlay { if store.color(text.trimmingCharacters(in: .whitespaces)) == Marker.colors[i] { Image(systemName: "checkmark").foregroundStyle(.black) } }
                                }
                                .buttonStyle(.plain).accessibilityLabel(Marker.names[i]).frame(maxWidth: .infinity)
                            }
                        }
                    }
                    Button("לנקות את התא", role: .destructive) { text = ""; write(); dismiss() }
                }
            }
            .navigationTitle("יום \(dayNames[cell.day]) · שיעור \(cell.row + 1)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("סיום") { dismiss() } } }
        }
        .onAppear { text = store.sheet.text(cell.row, cell.day) }
        .onDisappear { write() }
    }

    private func write() { store.sheet.cells[cell.id] = text.isEmpty ? nil : text }
}

struct SettingsView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var confirmDelete = false

    var body: some View {
        NavigationStack {
            Form {
                Section("המערכת הזאת") {
                    TextField("שם הילד או הכיתה", text: Binding(get: { store.sheet.name }, set: { store.sheet.name = $0 }))
                    Stepper("שיעורים ביום: \(store.sheet.rows)", value: Binding(get: { store.sheet.rows }, set: { store.sheet.rows = $0 }), in: 4...12)
                    Toggle("לומדים ביום שישי", isOn: Binding(get: { store.sheet.friday }, set: { store.sheet.friday = $0 }))
                    Toggle("להציג שעות", isOn: Binding(get: { store.sheet.showHours }, set: { store.sheet.showHours = $0 }))
                    if store.sheet.showHours {
                        ForEach(0..<store.sheet.rows, id: \.self) { r in
                            HStack {
                                Text("שיעור \(r + 1)")
                                TextField("8:00", text: Binding(get: { store.sheet.hours[r] ?? "" }, set: { store.sheet.hours[r] = $0.isEmpty ? nil : $0 }))
                                    .keyboardType(.numbersAndPunctuation).multilineTextAlignment(.trailing)
                            }
                        }
                    }
                }
                Section {
                    Toggle("תזכורת בוקר: מה יש היום", isOn: Binding(get: { store.data.remind }, set: { store.setReminder($0) }))
                    if store.data.remind {
                        DatePicker("שעה", selection: Binding(
                            get: { Calendar.current.date(from: DateComponents(hour: store.data.hour, minute: store.data.minute)) ?? Date() },
                            set: { d in
                                let c = Calendar.current.dateComponents([.hour, .minute], from: d)
                                store.data.hour = c.hour ?? 7
                                store.data.minute = c.minute ?? 0
                                store.schedule()
                            }), displayedComponents: .hourAndMinute)
                    }
                }
                Section {
                    if store.data.sheets.count > 1 { Button("למחוק את המערכת הזאת", role: .destructive) { confirmDelete = true } }
                } footer: {
                    Text("חלק ממיזם הכלים של גילעד רחמים. בחינם, בלי הגבלה, בלי הרשמה, בלי פרסומות. המערכת נשמרת רק בטלפון.")
                }
            }
            .navigationTitle("הגדרות")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("סיום") { dismiss() } } }
            .confirmationDialog("למחוק את המערכת? אי אפשר לשחזר.", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("למחוק", role: .destructive) { store.deleteCurrent(); dismiss() }
                Button("ביטול", role: .cancel) {}
            }
        }
    }
}

struct GuideView: View {
    let done: () -> Void
    @State private var page = 0
    private let pages = [
        ("המערכת בצבעים", "כותבים פעם אחת, וכל בוקר רואים מה יש היום.", "תורה"),
        ("נוגעים בתא וכותבים", "בוחרים מקצוע מהרשימה או כותבים בעצמכם, וצובעים במרקר.", "חשבון"),
        ("כמה ילדים", "מערכת לכל ילד, שליחה למשפחה, תמונה להדפסה ותזכורת בוקר.", "ספורט")
    ]

    var body: some View {
        ZStack {
            GraphPaper()
            VStack(spacing: 28) {
                HStack { Spacer(); Button("דלג", action: done).font(.headline) }
                Spacer()
                Highlight(text: pages[page].2, color: Marker.colors[page], font: .system(size: 56, weight: .heavy)).id(page)
                Text(pages[page].0).font(.largeTitle.weight(.heavy))
                Text(pages[page].1).font(.title3).multilineTextAlignment(.center)
                Spacer()
                Button { if page < pages.count - 1 { page += 1 } else { done() } } label: {
                    Text(page < pages.count - 1 ? "הבא" : "להתחיל").font(.title3.weight(.bold)).frame(maxWidth: .infinity, minHeight: 54)
                        .foregroundStyle(Color.paper).background(Color.pen, in: Capsule())
                }
            }
            .foregroundStyle(Color.pen)
            .padding(28)
        }
    }
}
