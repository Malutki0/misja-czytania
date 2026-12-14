import SwiftUI
import Charts

struct DayPoint: Identifiable {
    var id: String { label }
    let label: String
    let value: Int
    var met = false
}

struct StatsView: View {
    var body: some View { ScrollView { StatsContent() }.background(Color.tlo) }
}

struct StatsContent: View {
    @EnvironmentObject var store: Store

    var year: Int { Day.year(Day.today) }

    var last14: [DayPoint] {
        (0..<14).reversed().map { i in
            let d = Day.add(Day.today, -i)
            return DayPoint(label: Day.pretty(d, "d"), value: store.pages(on: d), met: store.dayMet(d))
        }
    }

    var months: [DayPoint] {
        let names = ["sty", "lut", "mar", "kwi", "maj", "cze", "lip", "sie", "wrz", "paź", "lis", "gru"]
        let cur = Day.cal.component(.month, from: Date())
        return (0..<12).reversed().map { back in
            let date = Day.cal.date(byAdding: .month, value: -back, to: Date()) ?? Date()
            let prefix = String(Day.key(date).prefix(7))
            let m = Day.cal.component(.month, from: date)
            let v = store.logs.filter { $0.day.hasPrefix(prefix) }.reduce(0) { $0 + $1.pages }
            return DayPoint(label: names[m - 1] + (m > cur ? " ’\(String(year - 1).suffix(2))" : ""), value: v)
        }
    }

    var hours: [DayPoint] {
        let parts = [("rano", 5..<12), ("popołudnie", 12..<18), ("wieczór", 18..<22), ("noc", 22..<29)]
        return parts.map { name, range in
            let v = store.sessions.filter {
                var h = Day.cal.component(.hour, from: $0.start); if h < 5 { h += 24 }
                return range.contains(h)
            }.reduce(0) { $0 + $1.minutes }
            return DayPoint(label: name, value: v)
        }
    }

    var quarters: [(String, Int, Int)] {
        (1...4).map { q in
            let months = ((q - 1) * 3 + 1)...(q * 3)
            let inQ: (String) -> Bool = { d in Day.year(d) == year && months.contains(Int(d.dropFirst(5).prefix(2)) ?? 0) }
            let pages = store.logs.filter { inQ($0.day) }.reduce(0) { $0 + $1.pages }
            let books = store.books.filter { $0.status == .done && inQ($0.finishedOn ?? "") }.count
            return (["Zima", "Wiosna", "Lato", "Jesień"][q - 1] + " \(year)", books, pages)
        }
    }

    var body: some View {
        let done = store.booksThisYear
        let goal = max(1, store.settings.yearGoal)
        let totalPages = store.logs.reduce(0) { $0 + $1.pages }
        let donePages = store.books.filter { $0.status == .done }.reduce(0) { $0 + $1.totalPages }
        let r = store.records
        VStack(alignment: .leading, spacing: 24) {
            Text("Statystyki").font(.serif(30, .bold))

            Card {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline) {
                        SectionTitle(text: "Plan roku \(year)")
                        Spacer()
                        Text("\(Int(Double(done.count) / Double(goal) * 100))%").font(.system(size: 34, weight: .bold, design: .rounded)).foregroundStyle(Color.akcent)
                    }
                    ProgressBar(value: Double(done.count) / Double(goal), height: 14)
                    Text("\(done.count) z \(goal) książek. W tym tempie przeczytasz w rok około \(store.yearForecast) książek.").foregroundStyle(.secondary)
                }
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 12) {
                Tile(title: "Seria dni", value: "\(store.streak)", note: "rekord \(store.bestStreak)")
                Tile(title: "Ostatnie 7 dni", value: "\(store.pagesInLast(7))", note: "średnio \(store.pagesInLast(7) / 7) dziennie")
                Tile(title: "Ostatnie 30 dni", value: "\(store.pagesInLast(30))", note: "stron")
                Tile(title: "Tempo", value: store.pagesPerHour.map { "\(Int($0))" } ?? "?", note: "stron na godzinę (stoper)")
                Tile(title: "Przeczytane książki", value: "\(store.books.filter { $0.status == .done }.count)", note: "z \(store.books.count) w bibliotece")
                Tile(title: "Strony w aplikacji", value: "\(totalPages)")
                Tile(title: "Wysokość stosu", value: String(format: "%.1f cm", Double(donePages) * 0.005 + Double(store.books.filter { $0.status == .done }.count) * 0.4).replacingOccurrences(of: ".", with: ","),
                     note: "przeczytane książki jedna na drugiej")
                Tile(title: "Dni z misją 100%", value: "\(Set(store.logs.map(\.day)).filter { store.dayMet($0) }.count)")
            }

            Card {
                VStack(alignment: .leading, spacing: 12) {
                    SectionTitle(text: "Kalendarz \(year)")
                    ScrollView(.horizontal, showsIndicators: false) { YearHeatmap(year: year) }
                }
            }

            YearSummarySection()

            HStack(alignment: .top, spacing: 18) {
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionTitle(text: "Ostatnie 14 dni")
                        Chart(last14) { p in
                            BarMark(x: .value("Dzień", p.label), y: .value("Strony", p.value)).foregroundStyle(p.met ? Color.sukces : Color.akcent).cornerRadius(3)
                        }
                        .frame(height: 180)
                        Text("Zielony słupek to misja na 100%.").font(.caption).foregroundStyle(.secondary)
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionTitle(text: "Miesiąc do miesiąca")
                        Chart(months) { p in
                            BarMark(x: .value("Miesiąc", p.label), y: .value("Strony", p.value)).foregroundStyle(Color.akcent.gradient).cornerRadius(3)
                        }
                        .frame(height: 180)
                    }
                }
            }

            HStack(alignment: .top, spacing: 18) {
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionTitle(text: "Kiedy czytasz")
                        if store.sessions.isEmpty {
                            Text("Włącz stoper przy czytaniu, a zobaczysz, o jakiej porze czytasz najwięcej.").foregroundStyle(.secondary)
                        } else {
                            Chart(hours) { p in
                                BarMark(x: .value("Pora", p.label), y: .value("Minuty", p.value)).foregroundStyle(Color.akcent).cornerRadius(3)
                            }
                            .frame(height: 150)
                        }
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionTitle(text: "Rekordy")
                        record("Najwięcej stron w dniu", r.maxDayPages > 0 ? "\(r.maxDayPages) (\(Day.pretty(r.maxDay, "d.MM")))" : "brak")
                        record("Najszybsza książka", r.fastestDays > 0 ? "\(r.fastestBook), \(r.fastestDays) dni" : "brak")
                        record("Najdłuższa sesja", r.longestSession > 0 ? "\(r.longestSession) min" : "brak")
                        record("Najdłuższa seria", "\(r.bestStreak) dni")
                    }
                }
            }

            HStack(alignment: .top, spacing: 18) {
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionTitle(text: "Sezony")
                        ForEach(quarters, id: \.0) { q in
                            HStack {
                                Text(q.0)
                                Spacer()
                                Text("\(q.1) książek · \(q.2) stron").font(.callout.monospacedDigit()).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                Card { socialVsReading }
            }

            studyVsFun

            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(text: "Odznaki")
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 14)], spacing: 14) {
                    ForEach(store.badges) { b in
                        VStack(spacing: 8) {
                            Image(systemName: b.icon).font(.system(size: 30))
                                .foregroundStyle(b.achieved ? Color.akcent : Color.secondary.opacity(0.4))
                                .frame(width: 64, height: 64)
                                .background(Circle().fill(b.achieved ? Color.akcent.opacity(0.14) : Color.primary.opacity(0.05)))
                            Text(b.title).font(.callout.weight(.semibold))
                            Text(b.detail).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(14)
                        .background(Color.karta, in: RoundedRectangle(cornerRadius: 14))
                        .opacity(b.achieved ? 1 : 0.7)
                    }
                }
            }
        }
        .padding(32)
    }

    func record(_ k: String, _ v: String) -> some View {
        HStack { Text(k); Spacer(); Text(v).font(.callout.weight(.semibold)) }
    }

    var socialVsReading: some View {
        let week = Day.weekDays()
        let social = week.reduce(0) { $0 + (store.social[$1] ?? 0) }
        let reading = store.sessions.filter { week.contains(Day.key($0.start)) }.reduce(0) { $0 + $1.minutes }
        let pph = store.pagesPerHour ?? 30
        return VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: "Social media a czytanie")
            HStack {
                VStack(alignment: .leading) { Text("\(social) min").font(.title2.weight(.semibold)); Text("social media w tym tygodniu").font(.caption).foregroundStyle(.secondary) }
                Spacer()
                VStack(alignment: .trailing) { Text("\(reading) min").font(.title2.weight(.semibold)).foregroundStyle(Color.akcent); Text("czytania ze stopera").font(.caption).foregroundStyle(.secondary) }
            }
            ProgressBar(value: social + reading > 0 ? Double(reading) / Double(social + reading) : 0, height: 10)
            if social > 0 {
                Text("Czas z social mediów to około \(Int(Double(social) / 60 * pph)) stron.").font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    var studyVsFun: some View {
        let study = Set(["studia", "nauka", "podręcznik"])
        let isStudy: (UUID) -> Bool = { id in (store.book(id)?.tags ?? []).contains { study.contains($0.lowercased()) } }
        let s = store.logs.filter { isStudy($0.bookID) }.reduce(0) { $0 + $1.pages }
        let f = store.logs.reduce(0) { $0 + $1.pages } - s
        return Card {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(text: "Nauka a przyjemność")
                HStack {
                    Text("Nauka: \(s) stron")
                    Spacer()
                    Text("Przyjemność: \(f) stron")
                }
                .font(.callout)
                ProgressBar(value: s + f > 0 ? Double(s) / Double(s + f) : 0, height: 8, color: .wolny)
                Text("Książki do nauki oznacz tagiem „Studia” albo „Nauka”.").font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}
