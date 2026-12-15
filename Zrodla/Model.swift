import SwiftUI
#if canImport(AppKit)
import AppKit
typealias PlatformImage = NSImage
#else
import UIKit
typealias PlatformImage = UIImage
#endif

// MARK: - Typy

enum BookStatus: String, Codable, CaseIterable {
    case reading, queue, done, paused, wishlist
    var label: String {
        switch self {
        case .reading: return "Czytam"
        case .queue: return "W kolejce"
        case .done: return "Przeczytana"
        case .paused: return "Odłożona"
        case .wishlist: return "Lista życzeń"
        }
    }
}

struct Chapter: Identifiable, Codable, Hashable {
    var id = UUID()
    var title: String
    var page: Int
}

struct Book: Identifiable, Codable, Hashable {
    var id = UUID()
    var title: String
    var author: String
    var totalPages: Int
    var startPage: Int
    var status: BookStatus
    var missionStart: String?
    var missionDays: Int = 7
    var cover: String?
    var finishedOn: String?
    // opcjonalne, żeby stare dane dalej się wczytywały
    var rating: Int?
    var review: String?
    var lessons: [String]?
    var tags: [String]?
    var format: String?
    var series: String?
    var volume: Int?
    var lentTo: String?
    var lentOn: String?
    var recommendedBy: String?
    var isbn: String?
    var shopLink: String?
    var price: String?
    var chapters: [Chapter]?
    var addedOn: String?
    // jedna rzecz do wprowadzenia w życie po lekturze
    var step: String?
    var stepDone: Bool?
}

struct LogEntry: Identifiable, Codable, Hashable {
    var id = UUID()
    var day: String
    var bookID: UUID
    var pages: Int
    var target: Int
}

enum NoteKind: String, Codable, CaseIterable {
    case thought, quote, word
    var label: String {
        switch self {
        case .thought: return "Myśl"
        case .quote: return "Cytat"
        case .word: return "Słowo"
        }
    }
    var icon: String {
        switch self {
        case .thought: return "lightbulb"
        case .quote: return "quote.opening"
        case .word: return "character.book.closed"
        }
    }
}

struct Note: Identifiable, Codable, Hashable {
    var id = UUID()
    var bookID: UUID
    var kind: NoteKind
    var text: String
    var page: Int?
    var created: String
}

struct ReadingSession: Identifiable, Codable, Hashable {
    var id = UUID()
    var bookID: UUID
    var start: Date
    var end: Date
    var pages: Int
    var minutes: Int { max(1, Int(end.timeIntervalSince(start) / 60)) }
}

struct Settings: Codable, Equatable {
    var eveningReminder = true
    var eveningHour = 20
    var eveningMinute = 30
    var morningReminder = true
    var morningHour = 7
    var morningMinute = 30
    var yearGoal = 24
    var sound = true
    var theme = "system"          // system, light, dark, sepia, night
    var accent = "pomarancz"      // lista w Theme.accents
    var focusShortcut = false
    var seenBadges: [String] = []
    // opcjonalne, żeby stare dane dalej się wczytywały; brak wartości to 100
    var weekendPercent: Int?
    // formuła piętrzenia nawyków: „Po [habitCue] czytam i odhaczam kratkę”
    var habitCue: String?
    var autoNight: Bool?
}

struct DataFile: Codable {
    var books: [Book]
    var logs: [LogEntry]
    var notes: [Note]?
    var sessions: [ReadingSession]?
    var social: [String: Int]?
    var freeDays: [String]?
    var settings: Settings?
    var timerStart: Date?
    var timerBook: UUID?
}

// MARK: - Daty

enum Day {
    static let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.locale = Locale(identifier: "pl_PL")
        c.firstWeekday = 2
        c.minimumDaysInFirstWeek = 4
        return c
    }()
    static let keyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = cal
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()
    static func key(_ d: Date) -> String { keyFormatter.string(from: d) }
    static func date(_ k: String) -> Date { keyFormatter.date(from: k) ?? Date() }
    static var today: String { key(Date()) }
    static func add(_ k: String, _ days: Int) -> String {
        key(cal.date(byAdding: .day, value: days, to: date(k)) ?? Date())
    }
    static func between(_ a: String, _ b: String) -> Int {
        cal.dateComponents([.day], from: cal.startOfDay(for: date(a)), to: cal.startOfDay(for: date(b))).day ?? 0
    }
    static func pretty(_ k: String, _ format: String = "d MMMM") -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "pl_PL")
        f.dateFormat = format
        return f.string(from: date(k))
    }
    static func capitalized(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }
    static func weekKey(_ k: String) -> String {
        let c = cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date(k))
        return "\(c.yearForWeekOfYear ?? 0)-\(c.weekOfYear ?? 0)"
    }
    static func weekDays(of k: String = today) -> [String] {
        let monday = cal.dateInterval(of: .weekOfYear, for: date(k))?.start ?? Date()
        return (0..<7).map { key(cal.date(byAdding: .day, value: $0, to: monday) ?? Date()) }
    }
    static let shortNames = ["pn", "wt", "śr", "cz", "pt", "sb", "nd"]
    static func short(_ k: String) -> String { shortNames[(cal.component(.weekday, from: date(k)) + 5) % 7] }
    static func year(_ k: String) -> Int { Int(k.prefix(4)) ?? 0 }
}

// MARK: - Odznaki i wyzwania

struct Badge: Identifiable {
    let id: String
    let title: String
    let detail: String
    let icon: String
    let achieved: Bool
}

struct Quest: Identifiable {
    let id: String
    let title: String
    let progress: Double
    let label: String
}

struct Records {
    var maxDayPages = 0
    var maxDay = ""
    var fastestBook = ""
    var fastestDays = 0
    var longestSession = 0
    var bestStreak = 0
}

// MARK: - Magazyn

final class Store: ObservableObject {
    @Published var books: [Book] = []
    @Published var logs: [LogEntry] = []
    @Published var notes: [Note] = []
    @Published var sessions: [ReadingSession] = []
    @Published var social: [String: Int] = [:]
    @Published var freeDays: [String] = []
    // Motyw ustawiamy od razu, jeszcze zanim widoki się przerysują.
    @Published var settings = Settings() { didSet { Theme.apply(settings) } }
    @Published var timerStart: Date?
    @Published var timerBook: UUID?

    @Published var finishedBook: Book?
    @Published var newBadge: Badge?
    @Published var canUndo = false
    @Published var loadError: String?
    @Published var dataMissing = false

    let folder: URL
    let backupsFolder: URL
    var file: URL { folder.appendingPathComponent("dane.json") }
    var coversFolder: URL { folder.appendingPathComponent("okladki", isDirectory: true) }
    private var coverCache: [String: PlatformImage] = [:]
    private var placeholder: URL { folder.appendingPathComponent(".dane.json.icloud") }
    private var undoStack: [Data] = []

    init(folder custom: URL? = nil) {
        #if os(macOS)
        let icloud = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs", isDirectory: true)
        let local = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Misja czytania", isDirectory: true)
        #else
        // Na iPhonie dane leżą w Dokumentach aplikacji, widocznych w Plikach jako „Misja Czytaj”.
        let local = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let icloud = local.appendingPathComponent("brak-icloud", isDirectory: true)
        #endif
        // Folder zachowuje dawną nazwę aplikacji, żeby istniejące dane dalej się wczytywały.
        if let custom {
            folder = custom
        } else if FileManager.default.fileExists(atPath: icloud.path) {
            folder = icloud.appendingPathComponent("Misja czytania", isDirectory: true)
        } else {
            folder = local
        }
        // Kopie są poza iCloud, żeby usunięcie folderu z danymi nie skasowało też ich.
        backupsFolder = (custom ?? local).appendingPathComponent("Kopie", isDirectory: true)
        try? FileManager.default.createDirectory(at: coversFolder, withIntermediateDirectories: true)
        load()
    }

    // MARK: Zapis i odczyt

    var snapshot: DataFile {
        DataFile(books: books, logs: logs, notes: notes, sessions: sessions, social: social, freeDays: freeDays,
                 settings: settings, timerStart: timerStart, timerBook: timerBook)
    }

    func apply(_ d: DataFile) {
        books = d.books
        logs = d.logs
        notes = d.notes ?? []
        sessions = d.sessions ?? []
        social = d.social ?? [:]
        freeDays = d.freeDays ?? []
        settings = d.settings ?? Settings()
        timerStart = d.timerStart
        timerBook = d.timerBook
    }

    func load() {
        // Plik, którego iCloud jeszcze nie pobrał, też znaczy, że dane istnieją.
        let fm = FileManager.default
        guard fm.fileExists(atPath: file.path) || fm.fileExists(atPath: placeholder.path) else {
            if books.isEmpty && !dailyBackups.isEmpty {
                dataMissing = true
                loadError = "Nie ma pliku dane.json, ale na tym Macu są jego kopie."
            } else if books.isEmpty {
                startFresh()
            } else {
                loadError = nil
            }
            return
        }
        dataMissing = false
        do {
            apply(try JSONDecoder().decode(DataFile.self, from: Data(contentsOf: file)))
            loadError = nil
            backUpToday()
        } catch is DecodingError {
            loadError = "Plik dane.json jest uszkodzony albo pochodzi z innej wersji aplikacji."
        } catch {
            loadError = "Nie można otworzyć pliku dane.json. Sprawdź, czy iCloud go pobrał."
        }
    }

    func startFresh() {
        loadError = nil
        dataMissing = false
        #if os(macOS)
        books = Store.seed
        #endif
        save()
    }

    func encoded() -> Data? {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .deferredToDate
        return try? enc.encode(snapshot)
    }

    func save() {
        // Bez tego kolejny zapis skasowałby plik, którego nie udało się odczytać.
        guard loadError == nil else { return }
        backUpToday()
        if let data = encoded() { try? data.write(to: file, options: .atomic) }
        Notifier.reschedule(self)
    }

    func checkpoint() {
        if let d = encoded() { undoStack.append(d); if undoStack.count > 30 { undoStack.removeFirst() } }
        canUndo = true
    }

    func undo() {
        guard let d = undoStack.popLast(), let decoded = try? JSONDecoder().decode(DataFile.self, from: d) else { return }
        apply(decoded)
        canUndo = !undoStack.isEmpty
        save()
    }

    static let seed: [Book] = [
        Book(title: "Lalka", author: "Bolesław Prus", totalPages: 700, startPage: 0, status: .reading, missionStart: Day.today),
        Book(title: "Ziemia obiecana", author: "Władysław Reymont", totalPages: 600, startPage: 0, status: .queue),
        Book(title: "Pan Tadeusz", author: "Adam Mickiewicz", totalPages: 350, startPage: 0, status: .queue),
    ]

    func book(_ id: UUID) -> Book? { books.first { $0.id == id } }

    // MARK: Postęp

    var activeBook: Book? { books.first { $0.status == .reading } }
    var queue: [Book] { books.filter { $0.status == .queue } }
    var allTags: [String] { Array(Set(books.flatMap { $0.tags ?? [] })).sorted() }

    func logs(for b: Book) -> [LogEntry] { logs.filter { $0.bookID == b.id }.sorted { $0.day > $1.day } }
    func notes(for b: Book) -> [Note] { notes.filter { $0.bookID == b.id }.sorted { $0.created > $1.created } }
    func sessions(for b: Book) -> [ReadingSession] { sessions.filter { $0.bookID == b.id } }
    func pagesRead(_ b: Book) -> Int { logs.filter { $0.bookID == b.id }.reduce(0) { $0 + $1.pages } }
    func currentPage(_ b: Book) -> Int {
        let p = b.startPage + pagesRead(b)
        return b.totalPages > 0 ? min(b.totalPages, p) : p
    }
    func progress(_ b: Book) -> Double {
        guard b.totalPages > 0 else { return 0 }
        return Double(currentPage(b)) / Double(b.totalPages)
    }
    func pages(on day: String, book: Book? = nil) -> Int {
        logs.filter { $0.day == day && (book == nil || $0.bookID == book!.id) }.reduce(0) { $0 + $1.pages }
    }
    func lastRead(_ b: Book) -> String { logs.filter { $0.bookID == b.id }.map(\.day).max() ?? "" }

    // MARK: Misja (z dniami wolnymi)

    struct Mission {
        var dayIndex: Int
        var readingDaysLeft: Int
        var target: Int
        var endDay: String
        var notStarted: Bool
        var overdue: Bool
        var isFreeDay: Bool
        var targetPage: Int
    }

    func isFree(_ d: String) -> Bool { freeDays.contains(d) }

    var evenDays: Bool { (settings.weekendPercent ?? 100) == 100 }

    private func weight(_ day: String) -> Int {
        let weekday = Day.cal.component(.weekday, from: Day.date(day))
        return weekday == 1 || weekday == 7 ? max(1, settings.weekendPercent ?? 100) : 100
    }

    private func target(_ pages: Int, on day: String, of days: [String]) -> Int {
        let total = days.reduce(0) { $0 + weight($1) }
        guard total > 0 else { return pages }
        return (pages * weight(day) + total - 1) / total
    }

    func setWeekendPercent(_ percent: Int) {
        settings.weekendPercent = percent == 100 ? nil : percent
        if let b = activeBook, let m = mission(for: b),
           let i = logs.firstIndex(where: { $0.bookID == b.id && $0.day == Day.today }) {
            logs[i].target = m.target
        }
        save()
    }

    /// Dni czytania misji: kolejne dni od startu z pominięciem dni wolnych, aż do missionDays.
    func missionDays(_ b: Book) -> [String] {
        var out: [String] = []
        var d = b.missionStart ?? Day.today
        var guardN = 0
        while out.count < b.missionDays && guardN < 400 {
            if !isFree(d) { out.append(d) }
            d = Day.add(d, 1); guardN += 1
        }
        return out
    }

    func mission(for b: Book, on day: String = Day.today) -> Mission? {
        guard b.totalPages > 0 else { return nil }
        let start = b.missionStart ?? day
        let days = missionDays(b)
        let end = days.last ?? start
        let readBefore = logs.filter { $0.bookID == b.id && $0.day < max(day, start) }.reduce(0) { $0 + $1.pages }
        let remaining = max(0, b.totalPages - b.startPage - readBefore)
        let pageBefore = min(b.totalPages, b.startPage + readBefore)
        if day < start {
            let t = target(remaining, on: days.first ?? start, of: days)
            return Mission(dayIndex: -1, readingDaysLeft: b.missionDays, target: t, endDay: end, notStarted: true, overdue: false, isFreeDay: false, targetPage: min(b.totalPages, pageBefore + t))
        }
        if isFree(day) {
            return Mission(dayIndex: Day.between(start, day), readingDaysLeft: days.filter { $0 > day }.count, target: 0, endDay: end, notStarted: false, overdue: false, isFreeDay: true, targetPage: pageBefore)
        }
        let ahead = days.filter { $0 >= day }
        let left = max(1, ahead.count)
        let overdue = day > end
        let t = target(remaining, on: day, of: ahead)
        let idx = (days.firstIndex(of: day) ?? days.count)
        return Mission(dayIndex: idx, readingDaysLeft: left, target: t, endDay: end, notStarted: false, overdue: overdue, isFreeDay: false, targetPage: min(b.totalPages, pageBefore + t))
    }

    func chapter(_ b: Book, at page: Int) -> Chapter? {
        (b.chapters ?? []).filter { $0.page <= page }.max { $0.page < $1.page }
    }

    // MARK: Seria (z zamrożeniem raz w tygodniu)

    func dayMet(_ day: String) -> Bool {
        let entries = logs.filter { $0.day == day }
        guard !entries.isEmpty else { return false }
        let target = entries.map(\.target).max() ?? 0
        return target > 0 && entries.reduce(0) { $0 + $1.pages } >= target
    }

    func streakInfo() -> (count: Int, frozen: [String]) {
        var day = dayMet(Day.today) ? Day.today : Day.add(Day.today, -1)
        var n = 0
        var frozen: [String] = []
        var usedWeeks = Set<String>()
        var guardN = 0
        while guardN < 3000 {
            guardN += 1
            if dayMet(day) { n += 1 }
            else if isFree(day) { }
            else if !usedWeeks.contains(Day.weekKey(day)), n > 0 || dayMet(Day.add(day, -1)) {
                usedWeeks.insert(Day.weekKey(day)); frozen.append(day)
            } else { break }
            day = Day.add(day, -1)
            if logs.isEmpty || day < (logs.map(\.day).min() ?? day) { break }
        }
        return (n, frozen)
    }
    var streak: Int { streakInfo().count }

    // Książki, z których krok czeka jeszcze na zrobienie.
    var openSteps: [Book] { books.filter { !($0.step ?? "").isEmpty && $0.stepDone != true } }

    // Dni z misją na 100%. Każdy to „głos” na bycie czytelnikiem (Atomowe nawyki).
    var votes: Int { Set(logs.map(\.day)).filter { dayMet($0) }.count }

    // Wczoraj przerwa, dziś jeszcze nic. Zasada: nie opuszczaj dwa razy z rzędu.
    var missedYesterday: Bool {
        let y = Day.add(Day.today, -1)
        guard let first = logs.map(\.day).min(), y >= first else { return false }
        return !dayMet(y) && !isFree(y) && !dayMet(Day.today) && !isFree(Day.today) && activeBook != nil
    }

    var bestStreak: Int {
        let days = Set(logs.map(\.day)).sorted()
        var best = 0, run = 0
        var prev: String?
        for d in days {
            if dayMet(d) {
                run = (prev != nil && Day.between(prev!, d) <= 2) ? run + 1 : 1
                best = max(best, run)
                prev = d
            }
        }
        return max(best, streak)
    }

    func pagesInLast(_ days: Int) -> Int {
        let from = Day.add(Day.today, -(days - 1))
        return logs.filter { $0.day >= from && $0.day <= Day.today }.reduce(0) { $0 + $1.pages }
    }

    // MARK: Tempo i prognozy

    var pagesPerHour: Double? {
        let s = sessions.filter { $0.pages > 0 }
        guard !s.isEmpty else { return nil }
        let pages = s.reduce(0) { $0 + $1.pages }
        let minutes = s.reduce(0) { $0 + $1.minutes }
        return Double(pages) / (Double(minutes) / 60)
    }

    func timeLeft(_ b: Book) -> String? {
        guard let pph = pagesPerHour, pph > 0, b.totalPages > 0 else { return nil }
        let minutes = Int(Double(b.totalPages - currentPage(b)) / pph * 60)
        return minutes >= 60 ? "\(minutes / 60) h \(minutes % 60) min" : "\(minutes) min"
    }

    var booksThisYear: [Book] { books.filter { $0.status == .done && Day.year($0.finishedOn ?? "") == Day.year(Day.today) } }

    var yearForecast: Int {
        let perDay = Double(pagesInLast(30)) / 30
        let doneBooks = books.filter { $0.status == .done && $0.totalPages > 0 }
        let avgBook = doneBooks.isEmpty ? 300.0 : Double(doneBooks.reduce(0) { $0 + $1.totalPages }) / Double(doneBooks.count)
        return Int((perDay * 365 / avgBook).rounded())
    }

    // MARK: Rekordy

    var records: Records {
        var r = Records()
        var perDay: [String: Int] = [:]
        for l in logs { perDay[l.day, default: 0] += l.pages }
        if let m = perDay.max(by: { $0.value < $1.value }) { r.maxDayPages = m.value; r.maxDay = m.key }
        for b in books where b.status == .done {
            let days = Set(logs.filter { $0.bookID == b.id }.map(\.day))
            if let first = days.min(), let last = days.max() {
                let n = Day.between(first, last) + 1
                if r.fastestDays == 0 || n < r.fastestDays { r.fastestDays = n; r.fastestBook = b.title }
            }
        }
        r.longestSession = sessions.map(\.minutes).max() ?? 0
        r.bestStreak = bestStreak
        return r
    }

    // MARK: Odznaki

    var badges: [Badge] {
        let totalPages = logs.reduce(0) { $0 + $1.pages }
        let done = books.filter { $0.status == .done }
        let perDay = Dictionary(grouping: logs, by: \.day).mapValues { $0.reduce(0) { $0 + $1.pages } }
        let early = sessions.contains { Day.cal.component(.hour, from: $0.start) < 7 }
        let late = sessions.contains { Day.cal.component(.hour, from: $0.end) >= 23 }
        let month = String(Day.today.prefix(7))
        let doneThisMonth = done.filter { ($0.finishedOn ?? "").hasPrefix(month) }.count
        let beforeTime = done.contains { b in
            guard b.missionStart != nil, let f = b.finishedOn, let end = missionDays(b).last else { return false }
            return f < end
        }
        let quotes = notes.filter { $0.kind == .quote }.count
        return [
            Badge(id: "pierwsza", title: "Pierwsza misja", detail: "Ukończ pierwszą książkę", icon: "book.closed.fill", achieved: !done.isEmpty),
            Badge(id: "seria7", title: "Tydzień ognia", detail: "7 dni z rzędu z misją na 100%", icon: "flame.fill", achieved: bestStreak >= 7),
            Badge(id: "seria30", title: "Miesiąc ognia", detail: "30 dni z rzędu", icon: "flame.circle.fill", achieved: bestStreak >= 30),
            Badge(id: "sto", title: "Setka", detail: "100 stron jednego dnia", icon: "bolt.fill", achieved: (perDay.values.max() ?? 0) >= 100),
            Badge(id: "tysiac", title: "Tysiąc stron", detail: "Przeczytaj w aplikacji 1000 stron", icon: "books.vertical.fill", achieved: totalPages >= 1000),
            Badge(id: "piec", title: "Pięć w miesiąc", detail: "5 książek w jednym miesiącu", icon: "star.circle.fill", achieved: doneThisMonth >= 5),
            Badge(id: "przed", title: "Przed czasem", detail: "Skończ misję przed terminem", icon: "hare.fill", achieved: beforeTime),
            Badge(id: "ranny", title: "Ranny ptaszek", detail: "Czytaj przed 7:00 (stoper)", icon: "sunrise.fill", achieved: early),
            Badge(id: "nocny", title: "Nocny marek", detail: "Czytaj po 23:00 (stoper)", icon: "moon.stars.fill", achieved: late),
            Badge(id: "cytaty", title: "Kolekcjoner", detail: "Zapisz 10 cytatów", icon: "quote.bubble.fill", achieved: quotes >= 10),
            Badge(id: "piecksiazek", title: "Półka pięciu", detail: "5 przeczytanych książek", icon: "square.stack.3d.up.fill", achieved: done.count >= 5),
            Badge(id: "rok", title: "Cel roku", detail: "Zrealizuj roczny cel książek", icon: "trophy.fill", achieved: booksThisYear.count >= settings.yearGoal && settings.yearGoal > 0),
        ]
    }

    func checkBadges() {
        for b in badges where b.achieved && !settings.seenBadges.contains(b.id) {
            settings.seenBadges.append(b.id)
            newBadge = b
            Effects.play(self, .badge)
        }
    }

    // MARK: Wyzwania tygodnia

    var quests: [Quest] {
        let week = Day.weekDays()
        let weekLogs = logs.filter { week.contains($0.day) }
        let pagesWeek = weekLogs.reduce(0) { $0 + $1.pages }
        let daysRead = Set(weekLogs.map(\.day)).count
        let metDays = week.filter { dayMet($0) }
        var maxRun = 0, run = 0
        for d in week { if dayMet(d) { run += 1; maxRun = max(maxRun, run) } else { run = 0 } }
        let weekSessions = sessions.filter { week.contains(Day.key($0.start)) }
        let morning = weekSessions.filter { Day.cal.component(.hour, from: $0.start) < 9 }.reduce(0) { $0 + $1.pages }
        let longSession = weekSessions.map(\.minutes).max() ?? 0
        let weekNotes = notes.filter { week.contains($0.created) }.count
        let socialLess = week.filter { (social[$0] ?? 999) <= 60 }.count
        let pool: [Quest] = [
            Quest(id: "150", title: "Przeczytaj 150 stron w tym tygodniu", progress: Double(pagesWeek) / 150, label: "\(pagesWeek)/150"),
            Quest(id: "5dni", title: "Czytaj 5 dni w tym tygodniu", progress: Double(daysRead) / 5, label: "\(daysRead)/5"),
            Quest(id: "3zrzedu", title: "3 dni z rzędu z misją na 100%", progress: Double(maxRun) / 3, label: "\(maxRun)/3"),
            Quest(id: "rano", title: "20 stron przed 9:00 (stoper)", progress: Double(morning) / 20, label: "\(morning)/20"),
            Quest(id: "sesja", title: "Jedna sesja dłuższa niż 45 minut", progress: Double(longSession) / 45, label: "\(longSession)/45 min"),
            Quest(id: "notatki", title: "Zapisz 3 cytaty albo myśli", progress: Double(weekNotes) / 3, label: "\(weekNotes)/3"),
            Quest(id: "social", title: "3 dni z social mediami do 60 minut", progress: Double(socialLess) / 3, label: "\(socialLess)/3"),
            Quest(id: "misje", title: "Misja dnia na 100% przez 4 dni", progress: Double(metDays.count) / 4, label: "\(metDays.count)/4"),
        ]
        let seed = abs(Day.weekKey(Day.today).hashValue)
        var picked: [Quest] = []
        var i = Int(Day.weekKey(Day.today).split(separator: "-").last ?? "0") ?? seed
        while picked.count < 3 { let q = pool[i % pool.count]; if !picked.contains(where: { $0.id == q.id }) { picked.append(q) }; i += 3 }
        return picked
    }

    // MARK: Akcje

    func setToday(_ pages: Int) {
        guard let b = activeBook, let m = mission(for: b) else { return }
        checkpoint()
        logs.removeAll { $0.day == Day.today && $0.bookID == b.id }
        if pages > 0 { logs.append(LogEntry(day: Day.today, bookID: b.id, pages: pages, target: m.target)) }
        afterChange(b.id, metBefore: false)
    }

    /// „Jestem na stronie X”: różnica od aktualnej strony trafia do dzisiejszego dnia.
    func setCurrentPage(_ b: Book, page: Int) {
        let delta = page - currentPage(b)
        guard delta != 0 else { return }
        if delta > 0 { addLog(b, day: Day.today, pages: delta) } else {
            checkpoint()
            if let i = logs.firstIndex(where: { $0.bookID == b.id && $0.day == Day.today }) {
                logs[i].pages = max(0, logs[i].pages + delta)
                if logs[i].pages == 0 { logs.remove(at: i) }
            }
            afterChange(b.id, metBefore: false)
        }
    }

    func addLog(_ b: Book, day: String, pages: Int) {
        guard pages > 0 else { return }
        checkpoint()
        let metBefore = dayMet(day)
        let target = mission(for: b, on: day)?.target ?? 0
        if let i = logs.firstIndex(where: { $0.bookID == b.id && $0.day == day }) {
            logs[i].pages += pages
        } else {
            logs.append(LogEntry(day: day, bookID: b.id, pages: pages, target: target))
        }
        afterChange(b.id, metBefore: metBefore, day: day)
    }

    func deleteLog(_ e: LogEntry) {
        checkpoint()
        logs.removeAll { $0.id == e.id }
        afterChange(e.bookID, metBefore: true)
    }

    private func afterChange(_ id: UUID, metBefore: Bool, day: String = Day.today) {
        refreshStatus(id)
        if !metBefore && dayMet(day) && day == Day.today { Effects.play(self, .mission) }
        checkBadges()
        save()
    }

    private func refreshStatus(_ id: UUID) {
        guard let i = books.firstIndex(where: { $0.id == id }) else { return }
        let b = books[i]
        guard b.totalPages > 0 else { return }
        if currentPage(b) >= b.totalPages, b.status != .done {
            let wasReading = b.status == .reading
            books[i].status = .done
            books[i].finishedOn = Day.today
            finishedBook = books[i]
            Effects.play(self, .book)
            if wasReading, let n = books.firstIndex(where: { $0.status == .queue }) {
                books[n].status = .reading
                books[n].missionStart = Day.add(Day.today, 1)
            }
        } else if currentPage(b) < b.totalPages, b.status == .done {
            books[i].status = activeBook == nil ? .reading : .queue
            books[i].finishedOn = nil
        }
    }

    func startNow(_ b: Book) {
        checkpoint()
        for i in books.indices where books[i].status == .reading { books[i].status = .queue }
        if let i = books.firstIndex(where: { $0.id == b.id }) {
            books[i].status = .reading
            books[i].missionStart = Day.today
            let moved = books.remove(at: i)
            books.insert(moved, at: 0)
        }
        save()
    }

    func setStatus(_ b: Book, _ s: BookStatus) {
        if s == .reading { startNow(b); return }
        checkpoint()
        if let i = books.firstIndex(where: { $0.id == b.id }) {
            books[i].status = s
            if s == .done && books[i].finishedOn == nil { books[i].finishedOn = Day.today }
        }
        if activeBook == nil, let n = books.firstIndex(where: { $0.status == .queue }) {
            books[n].status = .reading; books[n].missionStart = Day.add(Day.today, 1)
        }
        save()
    }

    func move(_ b: Book, by delta: Int) {
        guard let i = books.firstIndex(where: { $0.id == b.id }) else { return }
        let j = i + delta
        guard books.indices.contains(j) else { return }
        checkpoint()
        books.swapAt(i, j)
        save()
    }

    func upsert(_ b: Book) {
        checkpoint()
        var nb = b
        if nb.addedOn == nil { nb.addedOn = Day.today }
        // Książka bez wpisów jest przeczytana w całości, inaczej edycja cofnęłaby jej status.
        if nb.status == .done && pagesRead(nb) == 0 { nb.startPage = nb.totalPages }
        if nb.status == .reading {
            for i in books.indices where books[i].status == .reading && books[i].id != nb.id { books[i].status = .queue }
            if nb.missionStart == nil { nb.missionStart = Day.today }
        }
        if let i = books.firstIndex(where: { $0.id == nb.id }) { books[i] = nb } else {
            if activeBook == nil && nb.status == .queue { nb.status = .reading; nb.missionStart = Day.today }
            books.append(nb)
        }
        refreshStatus(nb.id)
        checkBadges()
        save()
    }

    func update(_ id: UUID, _ change: (inout Book) -> Void) {
        guard let i = books.firstIndex(where: { $0.id == id }) else { return }
        change(&books[i])
        save()
    }

    func delete(_ b: Book) {
        checkpoint()
        books.removeAll { $0.id == b.id }
        logs.removeAll { $0.bookID == b.id }
        notes.removeAll { $0.bookID == b.id }
        sessions.removeAll { $0.bookID == b.id }
        save()
    }

    func addNote(_ b: Book, kind: NoteKind, text: String, page: Int?) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        checkpoint()
        notes.append(Note(bookID: b.id, kind: kind, text: t, page: page, created: Day.today))
        checkBadges()
        save()
    }

    func deleteNote(_ n: Note) { checkpoint(); notes.removeAll { $0.id == n.id }; save() }

    var quoteOfTheDay: (Note, Book)? {
        let q = notes.filter { $0.kind == .quote }
        guard !q.isEmpty else { return nil }
        let n = q[(Day.between("2026-01-01", Day.today) % q.count + q.count) % q.count]
        guard let b = book(n.bookID) else { return nil }
        return (n, b)
    }

    func toggleFreeDay(_ d: String) {
        checkpoint()
        if let i = freeDays.firstIndex(of: d) { freeDays.remove(at: i) } else { freeDays.append(d) }
        save()
    }

    func setSocial(_ day: String, minutes: Int) {
        social[day] = minutes > 0 ? minutes : nil
        save()
    }

    // MARK: Stoper

    func startTimer() {
        guard let b = activeBook else { return }
        timerStart = Date()
        timerBook = b.id
        if settings.focusShortcut { Focus.run("Czytanie start") }
        save()
    }

    func stopTimer(atPage page: Int?) {
        guard let s = timerStart, let id = timerBook, let b = book(id) else { timerStart = nil; return }
        let before = currentPage(b)
        let pages = max(0, (page ?? before) - before)
        timerStart = nil
        timerBook = nil
        sessions.append(ReadingSession(bookID: id, start: s, end: Date(), pages: pages))
        if settings.focusShortcut { Focus.run("Czytanie stop") }
        if pages > 0 { addLog(b, day: Day.today, pages: pages) } else { checkBadges(); save() }
    }

    func cancelTimer() { timerStart = nil; timerBook = nil; save() }

    // MARK: Okładki

    func saveCover(data: Data, ext: String) -> String? {
        let name = UUID().uuidString + "." + ext
        do { try data.write(to: coversFolder.appendingPathComponent(name)); return name } catch { return nil }
    }

    func importCover(from url: URL) -> String? {
        let got = url.startAccessingSecurityScopedResource()
        defer { if got { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { return nil }
        return saveCover(data: data, ext: url.pathExtension.isEmpty ? "jpg" : url.pathExtension.lowercased())
    }

    func coverImage(_ b: Book) -> PlatformImage? {
        guard let c = b.cover else { return nil }
        if let img = coverCache[c] { return img }
        let img = PlatformImage(contentsOfFile: coversFolder.appendingPathComponent(c).path)
        coverCache[c] = img
        return img
    }

    // MARK: Eksport

    func csv() -> String {
        var rows = ["data;książka;autor;strony;cel"]
        for l in logs.sorted(by: { $0.day < $1.day }) {
            let b = book(l.bookID)
            rows.append("\(l.day);\(b?.title ?? "");\(b?.author ?? "");\(l.pages);\(l.target)")
        }
        return rows.joined(separator: "\n")
    }

    func importBackup(_ data: Data) -> Bool {
        guard let d = try? JSONDecoder().decode(DataFile.self, from: data) else { return false }
        if loadError != nil {
            guard keepUnreadableFile() else { return false }
            undoStack.removeAll()
            canUndo = false
            loadError = nil
            dataMissing = false
        } else {
            checkpoint()
        }
        apply(d)
        save()
        return true
    }

    private func keepUnreadableFile() -> Bool {
        guard FileManager.default.fileExists(atPath: file.path) else {
            return !FileManager.default.fileExists(atPath: placeholder.path)
        }
        let stamp = Int(Date().timeIntervalSince1970)
        let copy = folder.appendingPathComponent("dane-nieodczytane-\(stamp)-\(UUID().uuidString.prefix(4)).json")
        return (try? FileManager.default.moveItem(at: file, to: copy)) != nil
    }
}
