// Bez makra @State, bo aplikacja kompiluje się samym swiftc, bez Xcode.

import SwiftUI
import AppKit
import ServiceManagement
import UniformTypeIdentifiers

// MARK: - Nawigacja

enum Zakladka: String, Hashable, CaseIterable {
    case dzis = "Dziś", biblioteka = "Biblioteka", statystyki = "Statystyki", ustawienia = "Ustawienia"
    var icon: String {
        switch self {
        case .dzis: return "target"
        case .biblioteka: return "books.vertical"
        case .statystyki: return "chart.bar.xaxis"
        case .ustawienia: return "gearshape"
        }
    }
}

final class Nav: ObservableObject {
    @Published var section: Zakladka? = .dzis
    @Published var openBook: UUID?
    @Published var editing: Book?
    @Published var loginItem = SMAppService.mainApp.status == .enabled
    @Published var importBackup = false
    @Published var isbnAdd = false
    @Published var message = ""
    func show(_ b: Book) { openBook = b.id; section = .biblioteka }
    func newBook() { editing = Book(title: "", author: "", totalPages: 0, startPage: 0, status: .queue) }
}

// MARK: - Główne okno

struct ContentView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var nav: Nav

    var body: some View {
        NavigationSplitView {
            List(Zakladka.allCases, id: \.self, selection: $nav.section) { s in
                Label { Text(s.rawValue) } icon: { Image(systemName: s.icon).foregroundStyle(Color.akcent) }.tag(s)
            }
            .scrollContentBackground(Theme.night || Theme.sepia ? .hidden : .automatic)
            .background(Theme.night || Theme.sepia ? Color.tlo : .clear)
            .navigationSplitViewColumnWidth(min: 190, ideal: 210)
            .safeAreaInset(edge: .top) {
                HStack(spacing: 8) {
                    Image(systemName: "book.pages.fill").foregroundStyle(Color.akcent)
                    Text("Misja Czytaj").font(.serif(17, .bold))
                    Spacer()
                }
                .padding(.horizontal, 16).padding(.vertical, 8)
            }
            .safeAreaInset(edge: .bottom) { sidebarFooter }
        } detail: {
            ZStack(alignment: .top) {
                switch nav.section ?? .dzis {
                case .dzis: TodayView()
                case .biblioteka: LibraryView()
                case .statystyki: StatsView()
                case .ustawienia: SettingsView()
                }
                if let b = store.newBadge { badgeToast(b) }
            }
        }
        .frame(minWidth: 960, minHeight: 640)
        .motyw()
        .sheet(item: $nav.editing) { b in BookEditor(book: b).motyw() }
        .sheet(isPresented: $nav.isbnAdd) { IsbnAddView().motyw() }
        .disabled(store.loadError != nil)
        .overlay { if let b = store.finishedBook { VictoryView(book: b) } }
        .overlay { if let e = store.loadError { LoadErrorView(message: e) } }
        .onChange(of: nav.section) { _ in if nav.section != .biblioteka { nav.openBook = nil } }
        .onReceive(Timer.publish(every: 60, on: .main, in: .common).autoconnect()) { _ in
            if Theme.night != Theme.isNight(store.settings) { store.objectWillChange.send(); Theme.apply(store.settings) }
        }
        .onAppear { Theme.apply(store.settings); Notifier.requestPermission(); Notifier.reschedule(store) }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            store.load(); Theme.apply(store.settings); Notifier.reschedule(store)
        }
    }

    var sidebarFooter: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let b = store.activeBook, let m = store.mission(for: b), !m.notStarted {
                let today = store.pages(on: Day.today, book: b)
                HStack(spacing: 8) {
                    Ring(value: m.target > 0 ? Double(today) / Double(m.target) : 0, size: 26, line: 4)
                    Text("\(today)/\(m.target) stron dziś").font(.caption)
                }
            }
            Toggle("Uruchamiaj przy logowaniu", isOn: $nav.loginItem)
                .toggleStyle(.checkbox).font(.caption)
                .onChange(of: nav.loginItem) { on in
                    do { if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } }
                    catch { nav.loginItem = SMAppService.mainApp.status == .enabled }
                }
        }
        .padding(12)
    }

    func badgeToast(_ b: Badge) -> some View {
        HStack(spacing: 12) {
            Image(systemName: b.icon).font(.title).foregroundStyle(Color.akcent)
            VStack(alignment: .leading) {
                Text("Nowa odznaka: \(b.title)").font(.headline)
                Text(b.detail).font(.caption).foregroundStyle(.secondary)
            }
            Button { store.newBadge = nil } label: { Image(systemName: "xmark") }.buttonStyle(.borderless)
        }
        .padding(14)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
        .shadow(radius: 12, y: 4)
        .padding(.top, 16)
        .transition(.move(edge: .top).combined(with: .opacity))
        .task { try? await Task.sleep(nanoseconds: 6_000_000_000); store.newBadge = nil }
    }
}

// MARK: - Błąd odczytu danych

final class LoadErrorUI: ObservableObject {
    @Published var importFile = false
    @Published var message = ""
}

struct LoadErrorView: View {
    @EnvironmentObject var store: Store
    @StateObject private var ui = LoadErrorUI()
    let message: String

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "exclamationmark.triangle.fill").font(.largeTitle).foregroundStyle(Color.akcent)
            Text("Nie udało się wczytać książek").font(.title2.bold())
            Text(message).multilineTextAlignment(.center)
            Text(store.dataMissing ? "Do czasu wczytania danych aplikacja niczego nie zapisze." : "Plik został bez zmian. Do czasu wczytania danych aplikacja niczego nie zapisze.")
                .foregroundStyle(.secondary).multilineTextAlignment(.center)
            HStack {
                Button("Spróbuj ponownie") { store.load() }.buttonStyle(.borderedProminent)
                Button("Pokaż folder") { NSWorkspace.shared.open(store.folder) }
                Button("Wczytaj kopię…") { ui.importFile = true }
            }
            HStack {
                if let last = store.dailyBackups.first {
                    Button("Przywróć stan z \(Day.pretty(last.day, "d MMMM yyyy"))") {
                        ui.message = store.restore(last) ? "" : "Nie udało się przywrócić tej kopii."
                    }
                }
                if store.dataMissing {
                    Button("Zacznij od nowa") { store.startFresh() }
                }
            }
            if !ui.message.isEmpty { Text(ui.message).font(.caption).foregroundStyle(Color.akcent) }
        }
        .padding(30)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.tlo)
        .fileImporter(isPresented: $ui.importFile, allowedContentTypes: [.json]) { r in
            guard case .success(let url) = r else { return }
            let got = url.startAccessingSecurityScopedResource()
            defer { if got { url.stopAccessingSecurityScopedResource() } }
            let ok = (try? Data(contentsOf: url)).map { store.importBackup($0) } ?? false
            ui.message = ok ? "" : "Nie udało się wczytać tej kopii. Plik dane.json został bez zmian."
        }
    }
}

// MARK: - Ekran zwycięstwa

struct VictoryView: View {
    @EnvironmentObject var store: Store
    let book: Book
    var body: some View {
        let days = Set(store.logs(for: book).map(\.day)).count
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 18) {
                Text("MISJA UKOŃCZONA NA 100%").font(.system(size: 15, weight: .heavy)).tracking(3).foregroundStyle(Color.akcent)
                CoverView(book: book, width: 170)
                Text(book.title).font(.serif(32, .bold)).multilineTextAlignment(.center)
                Text(book.author).foregroundStyle(.secondary)
                HStack(spacing: 30) {
                    stat("\(book.totalPages)", "stron")
                    stat("\(max(1, days))", days == 1 ? "dzień" : "dni")
                    stat("\(store.streak)", "dni serii")
                }
                if let next = store.activeBook {
                    Text("Kolejna misja: \(next.title), start jutro.").foregroundStyle(.secondary)
                }
                HStack {
                    Button("Karta na Instagram") { Share.save(ShareCard(store: store, book: book), name: book.title) }
                    Button("Dalej") { store.finishedBook = nil }.keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent)
                }
            }
            .padding(40)
            .frame(width: 520)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24))
            Confetti().ignoresSafeArea()
        }
    }
    func stat(_ v: String, _ l: String) -> some View {
        VStack(spacing: 2) {
            Text(v).font(.system(size: 30, weight: .bold, design: .rounded))
            Text(l).font(.caption).foregroundStyle(.secondary)
        }
    }
}

// MARK: - Ustawienia

final class SettingsUI: ObservableObject {
    @Published var evening = Date()
    @Published var morning = Date()
    @Published var importFile = false
    @Published var importBooks = false
    @Published var found: BookImport?
    @Published var backup: DailyBackup?
    @Published var bookMessage = ""
}

struct SettingsView: View {
    var body: some View { ScrollView { SettingsContent() }.background(Color.tlo) }
}

struct SettingsContent: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var nav: Nav
    @StateObject private var ui = SettingsUI()

    func time(_ h: Int, _ m: Int) -> Date { Day.cal.date(bySettingHour: h, minute: m, second: 0, of: Date()) ?? Date() }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            Text("Ustawienia").font(.serif(30, .bold))

            Card {
                VStack(alignment: .leading, spacing: 12) {
                    SectionTitle(text: "Przypomnienia")
                    HStack {
                        Toggle("Rano: cel na dziś", isOn: $store.settings.morningReminder)
                        Spacer()
                        DatePicker("", selection: $ui.morning, displayedComponents: .hourAndMinute).labelsHidden().frame(width: 90)
                    }
                    HStack {
                        Toggle("Wieczorem: ile stron zostało", isOn: $store.settings.eveningReminder)
                        Spacer()
                        DatePicker("", selection: $ui.evening, displayedComponents: .hourAndMinute).labelsHidden().frame(width: 90)
                    }
                    Toggle("Dźwięk przy misji dnia, książce i odznace", isOn: $store.settings.sound)
                    Text("Wieczorne przypomnienie przychodzi tylko wtedy, gdy misja dnia nie jest jeszcze zrobiona.").font(.caption).foregroundStyle(.secondary)
                }
            }

            Card {
                VStack(alignment: .leading, spacing: 12) {
                    SectionTitle(text: "Cele")
                    Stepper("Cel na rok: \(store.settings.yearGoal) książek", value: $store.settings.yearGoal, in: 1...200)
                    Picker("Cel w sobotę i niedzielę", selection: Binding(
                        get: { store.settings.weekendPercent ?? 100 }, set: { store.setWeekendPercent($0) })) {
                        Text("połowa").tag(50)
                        Text("taki sam").tag(100)
                        Text("półtora raza większy").tag(150)
                        Text("dwa razy większy").tag(200)
                    }
                    .fixedSize()
                    HStack {
                        Text("Po czym czytasz?")
                        TextField("np. kolacji", text: Binding(
                            get: { store.settings.habitCue ?? "" },
                            set: { store.settings.habitCue = $0.trimmingCharacters(in: .whitespaces).isEmpty ? nil : $0 }))
                            .frame(maxWidth: 220)
                    }
                    Text("Wzór z „Atomowych nawyków”: przyczep czytanie do czegoś, co i tak robisz codziennie. Po skończonym czytaniu od razu wpisz strony.")
                        .font(.caption).foregroundStyle(.secondary)
                    Text("Dni wolne od misji ustawisz prawym klikiem na dniu w „Nie przerwij łańcucha” albo w menu przy polu stron. Cel rozkłada się wtedy na pozostałe dni.")
                        .font(.caption).foregroundStyle(.secondary)
                    Text("Seria ma jedno darmowe zamrożenie na tydzień: jeden opuszczony dzień nie przerywa serii.").font(.caption).foregroundStyle(.secondary)
                }
            }

            Card {
                VStack(alignment: .leading, spacing: 12) {
                    SectionTitle(text: "Wygląd")
                    Text("Motyw").font(.callout.weight(.medium))
                    Picker("Motyw", selection: $store.settings.theme) {
                        Text("Jak system").tag("system")
                        Text("Jasny").tag("light")
                        Text("Sepia").tag("sepia")
                        Text("Ciemny").tag("dark")
                        Text("Nocny").tag("night")
                    }
                    .labelsHidden().pickerStyle(.segmented).frame(maxWidth: 520, alignment: .leading)
                    Toggle("Włączaj tryb nocny sam od 21:00 do 6:00", isOn: Binding(
                        get: { store.settings.autoNight ?? false }, set: { store.settings.autoNight = $0 }))
                    Text("Nocny ma ciepłe, ciemne tło i przygaszony tekst zamiast białego.").font(.caption).foregroundStyle(.secondary)
                    Text("Kolor: \(Theme.accents.first { $0.id == store.settings.accent }?.name ?? "")").font(.callout.weight(.medium)).padding(.top, 4)
                    HStack(spacing: 12) {
                        ForEach(Theme.accents, id: \.id) { a in
                            Button { store.settings.accent = a.id } label: {
                                Circle().fill(a.color).frame(width: 24, height: 24)
                                    .overlay(Circle().stroke(Color.tekst, lineWidth: store.settings.accent == a.id ? 2 : 0).padding(-3))
                            }
                            .buttonStyle(.plain).help(a.name).accessibilityLabel(a.name)
                        }
                    }
                }
            }

            Card {
                VStack(alignment: .leading, spacing: 10) {
                    SectionTitle(text: "Tryb skupienia")
                    Toggle("Przy stoperze uruchamiaj skróty „Czytanie start” i „Czytanie stop”", isOn: $store.settings.focusShortcut)
                    Text("W aplikacji Skróty utwórz dwa skróty o tych nazwach: pierwszy z akcją „Ustaw tryb skupienia” (włącz Nie przeszkadzać), drugi wyłączający. Aplikacja uruchomi je sama przy starcie i końcu czytania.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }

            Card {
                VStack(alignment: .leading, spacing: 10) {
                    SectionTitle(text: "Kopia i eksport")
                    HStack {
                        Button("Zapisz kopię zapasową") {
                            if let d = store.encoded() { Share.saveData(d, name: "Misja Czytaj kopia \(Day.today).json", type: .json) }
                        }
                        Button("Wczytaj kopię…") { ui.importBooks = false; ui.importFile = true }
                        Button("Eksport historii do Numbers (CSV)") {
                            Share.saveData(Data(store.csv().utf8), name: "Misja Czytaj historia.csv", type: .commaSeparatedText)
                        }
                    }
                    Text("Dane są w folderze „Misja czytania” na iCloud Drive. Bez iCloud zapisują się na tym Macu.").font(.caption).foregroundStyle(.secondary)
                    Divider()
                    let backups = store.dailyBackups
                    HStack {
                        Menu("Przywróć kopię automatyczną") {
                            ForEach(backups) { b in Button(Day.pretty(b.day, "d MMMM yyyy")) { ui.backup = b } }
                        }
                        .disabled(backups.isEmpty).fixedSize()
                        Button("Pokaż w Finderze") { NSWorkspace.shared.open(store.backupsFolder) }.disabled(backups.isEmpty)
                    }
                    Text("Aplikacja robi jedną kopię w każdym dniu używania, przed pierwszą zmianą, i trzyma \(Store.backupLimit) ostatnich. Są tylko na tym Macu i nie ma w nich okładek.")
                        .font(.caption).foregroundStyle(.secondary)
                    if !nav.message.isEmpty { Text(nav.message).font(.caption).foregroundStyle(Color.akcent) }
                }
            }

            Card {
                VStack(alignment: .leading, spacing: 10) {
                    SectionTitle(text: "Import książek")
                    Button("Wybierz plik CSV…") { ui.importBooks = true; ui.importFile = true }
                    Text("Działa z plikiem z Goodreads i z własnym arkuszem CSV. W arkuszu potrzebna jest kolumna „Tytuł”. Możesz dodać też: Autor, Strony, ISBN, Ocena, Data przeczytania, Status, Tagi i Recenzja.")
                        .font(.caption).foregroundStyle(.secondary)
                    Text("Przed dodaniem zobaczysz podsumowanie. Książki, które już masz, zostaną pominięte. Czytane trafią do kolejki i nie zmienią obecnej misji.")
                        .font(.caption).foregroundStyle(.secondary)
                    if !ui.bookMessage.isEmpty { Text(ui.bookMessage).font(.caption).foregroundStyle(Color.akcent) }
                }
            }

            Card {
                VStack(alignment: .leading, spacing: 6) {
                    SectionTitle(text: "Skróty klawiszowe")
                    shortcut("⌘1, ⌘2, ⌘3, ⌘4", "Dziś, Biblioteka, Statystyki, Ustawienia")
                    shortcut("⌘N", "Nowa książka")
                    shortcut("⇧⌘N", "Dodaj po ISBN (wpisz, skanuj kamerą albo ze zdjęcia)")
                    shortcut("⌘R", "Start i koniec stopera")
                    shortcut("⌥⌘Z", "Cofnij ostatnią zmianę")
                    shortcut("⌥⌘M", "Mini okienko misji")
                }
            }
        }
        .padding(32)
        .onAppear {
            ui.morning = time(store.settings.morningHour, store.settings.morningMinute)
            ui.evening = time(store.settings.eveningHour, store.settings.eveningMinute)
        }
        .onChange(of: ui.morning) { d in
            store.settings.morningHour = Day.cal.component(.hour, from: d); store.settings.morningMinute = Day.cal.component(.minute, from: d)
        }
        .onChange(of: ui.evening) { d in
            store.settings.eveningHour = Day.cal.component(.hour, from: d); store.settings.eveningMinute = Day.cal.component(.minute, from: d)
        }
        .onChange(of: store.settings) { _ in store.save() }
        .alert("Dodać książki z pliku?", isPresented: Binding(get: { ui.found != nil }, set: { if !$0 { ui.found = nil } }), presenting: ui.found) { f in
            Button("Dodaj (\(f.books.count))") { store.add(f); ui.bookMessage = "Dodane książki: \(f.books.count). Cofniesz to skrótem ⌥⌘Z." }
            Button("Anuluj", role: .cancel) { }
        } message: { f in
            Text("Przeczytane: \(f.count(.done)). W kolejce: \(f.count(.queue)). Lista życzeń: \(f.count(.wishlist)). Odłożone: \(f.count(.paused)).\nPominięte, bo już są: \(f.duplicates). Wiersze bez tytułu: \(f.withoutTitle).")
        }
        .alert("Przywrócić tę kopię?", isPresented: Binding(get: { ui.backup != nil }, set: { if !$0 { ui.backup = nil } }), presenting: ui.backup) { b in
            Button("Przywróć") { nav.message = store.restore(b) ? "Kopia przywrócona." : "Nie udało się przywrócić kopii." }
            Button("Anuluj", role: .cancel) { }
        } message: { b in
            Text("Wrócą dane z \(Day.pretty(b.day, "d MMMM yyyy")). Obecne dane zapiszą się najpierw obok kopii automatycznych.")
        }
        .fileImporter(isPresented: $ui.importFile, allowedContentTypes: ui.importBooks ? [.commaSeparatedText, .tabSeparatedText, .plainText] : [.json]) { r in
            guard case .success(let url) = r else { return }
            let got = url.startAccessingSecurityScopedResource()
            defer { if got { url.stopAccessingSecurityScopedResource() } }
            if ui.importBooks { readBooks(url); return }
            if let d = try? Data(contentsOf: url) { nav.message = store.importBackup(d) ? "Kopia wczytana." : "To nie jest kopia Misji Czytaj." }
        }
    }

    func readBooks(_ url: URL) {
        ui.bookMessage = ""
        do {
            let found = try BookImport(Data(contentsOf: url), existing: store.books)
            if found.books.isEmpty {
                ui.bookMessage = found.duplicates > 0 ? "Wszystkie książki z tego pliku już są w bibliotece." : "W tym pliku nie ma książek."
            } else {
                ui.found = found
            }
        } catch BookImport.Failure.noTitle {
            ui.bookMessage = "W pierwszym wierszu pliku nie ma kolumny „Title” ani „Tytuł”."
        } catch {
            ui.bookMessage = "Nie udało się odczytać tego pliku."
        }
    }

    func shortcut(_ k: String, _ v: String) -> some View {
        HStack { Text(k).font(.callout.monospaced()).frame(width: 150, alignment: .leading); Text(v).foregroundStyle(.secondary) }
    }
}

// MARK: - Mini okienko

struct MiniView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        Group {
            if let b = store.activeBook, let m = store.mission(for: b) {
                let today = store.pages(on: Day.today, book: b)
                HStack(spacing: 14) {
                    ZStack {
                        Ring(value: m.notStarted || m.target == 0 ? 0 : Double(today) / Double(m.target), size: 64, line: 8)
                        Text(m.notStarted ? "–" : "\(today)").font(.system(.title2, design: .rounded).weight(.bold))
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text(b.title).font(.serif(14, .semibold)).lineLimit(1)
                        Text(m.notStarted ? "Start \(Day.pretty(b.missionStart ?? Day.today))" : "Cel: \(m.target) · do s. \(m.targetPage)").font(.caption).foregroundStyle(.secondary)
                        if !m.notStarted {
                            HStack(spacing: 4) {
                                ForEach([5, 10, 20], id: \.self) { n in Button("+\(n)") { store.setToday(today + n) }.controlSize(.small) }
                                Button { store.timerStart == nil ? store.startTimer() : store.cancelTimer() } label: {
                                    Image(systemName: store.timerStart == nil ? "timer" : "stop.fill")
                                }.controlSize(.small)
                            }
                        }
                    }
                }
            } else {
                Text("Brak aktywnej misji").padding()
            }
        }
        .padding(14)
        .frame(width: 300)
        .motyw()
    }
}

// MARK: - Pasek menu

struct MenuBarView: View {
    @EnvironmentObject var store: Store
    @Environment(\.openWindow) var openWindow
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let b = store.activeBook, let m = store.mission(for: b) {
                let today = store.pages(on: Day.today, book: b)
                HStack(alignment: .top, spacing: 12) {
                    CoverView(book: b, width: 46, shadow: false)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(b.title).font(.serif(15, .semibold)).lineLimit(2)
                        Text("Książka: \(Int(store.progress(b) * 100))%").font(.caption).foregroundStyle(.secondary)
                        Label("\(store.streak) dni z rzędu", systemImage: "flame.fill").font(.caption).foregroundStyle(Color.akcent)
                    }
                }
                HStack(spacing: 14) {
                    ZStack {
                        Ring(value: m.notStarted || m.target == 0 ? 0 : Double(today) / Double(m.target), size: 58, line: 7)
                        Text(m.notStarted ? "–" : "\(today)").font(.system(.title3, design: .rounded).weight(.bold))
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text(m.notStarted ? "Start \(Day.pretty(b.missionStart ?? Day.today))" : m.isFreeDay ? "Dzień wolny" : "Cel dziś: \(m.target) stron").font(.callout)
                        if !m.notStarted && !m.isFreeDay {
                            HStack(spacing: 6) {
                                ForEach([5, 10, 20], id: \.self) { n in Button("+\(n)") { store.setToday(today + n) }.controlSize(.small) }
                            }.disabled(store.loadError != nil)
                        }
                    }
                }
            } else if store.loadError != nil {
                Text("Nie udało się wczytać książek").font(.headline)
            } else {
                Text("Brak aktywnej misji").font(.headline)
            }
            Divider()
            Button("Otwórz Misję Czytaj") { openWindow(id: "main"); NSApp.activate(ignoringOtherApps: true) }
            Button("Mini okienko") { openWindow(id: "mini") }
            Button("Zakończ") { NSApp.terminate(nil) }
        }
        .padding(14)
        .frame(width: 290)
        .motyw()
    }
}

// MARK: - Aplikacja

struct MiniCommand: View {
    @Environment(\.openWindow) var openWindow
    var body: some View {
        Button("Mini okienko") { openWindow(id: "mini") }.keyboardShortcut("m", modifiers: [.command, .option])
    }
}

#if !SNAPSHOT
@main
#endif
struct MisjaCzytaniaApp: App {
    @StateObject private var store = Store()
    @StateObject private var nav = Nav()

    var body: some Scene {
        Window("Misja Czytaj", id: "main") {
            ContentView().environmentObject(store).environmentObject(nav).tint(.akcent)
        }
        .defaultSize(width: 1120, height: 780)
        .commands {
            CommandGroup(after: .newItem) {
                Group {
                    Button("Nowa książka") { nav.newBook(); NSApp.activate(ignoringOtherApps: true) }.keyboardShortcut("n")
                    Button("Dodaj po ISBN") { nav.isbnAdd = true; NSApp.activate(ignoringOtherApps: true) }.keyboardShortcut("n", modifiers: [.command, .shift])
                }.disabled(store.loadError != nil)
            }
            CommandMenu("Misja") {
                Button("Dziś") { nav.section = .dzis }.keyboardShortcut("1")
                Button("Biblioteka") { nav.section = .biblioteka }.keyboardShortcut("2")
                Button("Statystyki") { nav.section = .statystyki }.keyboardShortcut("3")
                Button("Ustawienia") { nav.section = .ustawienia }.keyboardShortcut("4")
                Divider()
                Button(store.timerStart == nil ? "Start stopera" : "Anuluj stoper") {
                    if store.timerStart == nil { store.startTimer() } else { store.cancelTimer() }
                }.keyboardShortcut("r").disabled(store.loadError != nil)
                Button("Cofnij ostatnią zmianę") { store.undo() }.keyboardShortcut("z", modifiers: [.command, .option]).disabled(!store.canUndo || store.loadError != nil)
                MiniCommand()
            }
        }

        Window("Misja dnia", id: "mini") {
            MiniView().environmentObject(store).tint(.akcent).disabled(store.loadError != nil)
        }
        .windowResizability(.contentSize)
        .windowLevel(.floating)
        .defaultPosition(.topTrailing)

        MenuBarExtra {
            MenuBarView().environmentObject(store)
        } label: {
            let b = store.activeBook
            let m = b.flatMap { store.mission(for: $0) }
            let today = b.map { store.pages(on: Day.today, book: $0) } ?? 0
            if let m, !m.notStarted, !m.isFreeDay {
                Label("\(today)/\(m.target)", systemImage: today >= m.target ? "book.closed.fill" : "book.closed")
            } else {
                Image(systemName: "book.closed")
            }
        }
        .menuBarExtraStyle(.window)
    }
}
