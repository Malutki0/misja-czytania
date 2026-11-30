import SwiftUI

struct YearSummary {
    let year: Int
    var books: [Book] = []
    var pages = 0
    var days = 0
    var bestMonth: String?
    var longest: Book?
    var favouriteAuthor: String?
    var averageRating: Double?
    var isEmpty: Bool { books.isEmpty && pages == 0 }
}

func plural(_ n: Int, _ one: String, _ few: String, _ many: String) -> String {
    if n == 1 { return one }
    return (2...4).contains(n % 10) && !(12...14).contains(n % 100) ? few : many
}

extension Store {
    func summary(of year: Int) -> YearSummary {
        let entries = logs.filter { Day.year($0.day) == year }
        let logged = Set(logs.map(\.bookID))
        var s = YearSummary(year: year)
        s.books = books.filter { $0.status == .done && Day.year($0.finishedOn ?? "") == year }
            .sorted { ($0.finishedOn ?? "") < ($1.finishedOn ?? "") }
        // Książki z importu nie mają wpisów z każdego dnia, więc liczę je w całości.
        s.pages = entries.reduce(0) { $0 + $1.pages } + s.books.filter { !logged.contains($0.id) }.reduce(0) { $0 + $1.totalPages }
        s.days = Set(entries.map(\.day)).count

        var months: [String: Int] = [:]
        for e in entries { months[String(e.day.prefix(7)), default: 0] += e.pages }
        if let best = months.max(by: { ($0.value, $1.key) < ($1.value, $0.key) }) {
            s.bestMonth = Day.capitalized(Day.pretty(best.key + "-01", "LLLL"))
        }
        s.longest = s.books.filter { $0.totalPages > 0 }.max { $0.totalPages < $1.totalPages }
        let authors = Dictionary(grouping: s.books.map(\.author).filter { !$0.isEmpty }, by: { $0 }).mapValues(\.count)
        if let top = authors.max(by: { ($0.value, $1.key) < ($1.value, $0.key) }), top.value > 1 { s.favouriteAuthor = top.key }
        let ratings = s.books.compactMap(\.rating).filter { $0 > 0 }
        if !ratings.isEmpty { s.averageRating = Double(ratings.reduce(0, +)) / Double(ratings.count) }
        return s
    }

    var summaryYears: [Int] {
        let finished = books.filter { $0.status == .done }.compactMap(\.finishedOn)
        let years = Set((logs.map(\.day) + finished).map(Day.year)).filter { $0 > 0 }
        return years.union([Day.year(Day.today)]).sorted(by: >)
    }
}

final class YearUI: ObservableObject {
    @Published var year = Day.year(Day.today)
}

struct YearSummarySection: View {
    @EnvironmentObject var store: Store
    @StateObject private var ui = YearUI()

    var body: some View {
        let s = store.summary(of: ui.year)
        Card {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    SectionTitle(text: "Podsumowanie roku")
                    Spacer()
                    Picker("", selection: $ui.year) {
                        ForEach(store.summaryYears, id: \.self) { Text(String($0)).tag($0) }
                    }
                    .labelsHidden().frame(width: 100)
                }
                if s.isEmpty {
                    Text("Za ten rok nie ma jeszcze wpisów ani skończonych książek.").foregroundStyle(.secondary)
                } else {
                    HStack(alignment: .bottom, spacing: 24) {
                        YearCard(store: store, summary: s)
                            .scaleEffect(0.5, anchor: .topLeading)
                            .frame(width: 270, height: 480, alignment: .topLeading)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                        VStack(alignment: .leading, spacing: 10) {
                            Button("Zapisz grafikę") { Share.save(YearCard(store: store, summary: s), name: "Rok \(String(s.year)) w książkach") }
                                .buttonStyle(.borderedProminent)
                            Text("Plik PNG 1080 × 1920, w sam raz na relację. Grafika trafi też do schowka.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }
}

struct YearCard: View {
    let store: Store
    let summary: YearSummary
    private let ink = Color(red: 0.16, green: 0.13, blue: 0.10)

    var body: some View {
        let n = summary.books.count
        VStack(alignment: .leading, spacing: 0) {
            Text("Mój rok w książkach").font(.serif(26))
            Text(String(summary.year)).font(.serif(92, .bold)).foregroundStyle(Color.akcent)
            HStack(alignment: .top, spacing: 36) {
                number(n, plural(n, "książka", "książki", "książek"))
                number(summary.pages, plural(summary.pages, "strona", "strony", "stron"))
                if summary.days > 0 { number(summary.days, summary.days == 1 ? "dzień z książką" : "dni z książką") }
            }
            .padding(.top, 18)

            if !summary.books.isEmpty {
                HStack(spacing: 14) {
                    ForEach(summary.books.suffix(4)) { CoverView(book: $0, width: 98, shadow: false).environmentObject(store) }
                }
                .padding(.top, 44)
            }

            VStack(alignment: .leading, spacing: 18) {
                if let b = summary.longest { fact("Najdłuższa książka", b.title) }
                if let a = summary.favouriteAuthor { fact("Najczęściej czytany autor", a) }
                if let m = summary.bestMonth { fact("Miesiąc z największą liczbą stron", m) }
                if let r = summary.averageRating {
                    fact("Średnia ocena", String(format: "%.1f na 5", r).replacingOccurrences(of: ".", with: ","))
                }
            }
            .padding(.top, 40)

            Spacer(minLength: 20)
            Text("Misja czytania").font(.serif(16)).opacity(0.6)
        }
        .foregroundStyle(ink)
        .padding(.horizontal, 48)
        .padding(.vertical, 72)
        .frame(width: 540, height: 960, alignment: .topLeading)
        .background(Color(red: 0.97, green: 0.94, blue: 0.88))
        .environment(\.colorScheme, .light)
    }

    func number(_ n: Int, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(n.formatted(.number.locale(Locale(identifier: "pl_PL"))))
                .font(.system(size: 40, weight: .bold, design: .rounded)).lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(.system(size: 16)).opacity(0.7).lineLimit(1)
        }
    }

    func fact(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.system(size: 15)).opacity(0.7)
            Text(value).font(.serif(24)).lineLimit(2).minimumScaleFactor(0.7)
        }
    }
}
