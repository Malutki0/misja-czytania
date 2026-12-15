import SwiftUI
import Charts

struct StatystykiEkran: View {
    @EnvironmentObject var store: Store

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    planRoku
                    kafle
                    wykres
                    kalendarz
                    odznaki
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 30)
            }
            .background(Color.tlo)
            .navigationTitle("Statystyki")
        }
    }

    private var planRoku: some View {
        let gotowe = store.booksThisYear.count, cel = max(1, store.settings.yearGoal)
        return Karta {
            HStack(alignment: .firstTextBaseline) {
                Text("Plan roku \(String(Day.year(Day.today)))").font(.szeryf(.title3))
                Spacer()
                Text("\(gotowe) z \(cel)").font(.headline).foregroundStyle(Color.akcent).monospacedDigit()
            }
            Pasek(wartosc: Double(gotowe) / Double(cel))
            Text("W tempie z ostatnich 30 dni przeczytasz w rok około \(store.yearForecast) \(Odmiana.slowo(store.yearForecast, "książkę", "książki", "książek")).")
                .font(.subheadline).foregroundStyle(Color.drugi)
        }
    }

    private var kafle: some View {
        let tydzien = store.pagesInLast(7)
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
            kafel("Seria", "\(store.streak)", "rekord: \(Odmiana.dni(store.bestStreak))")
            kafel("Ostatnie 7 dni", "\(tydzien)", "średnio \(tydzien / 7) dziennie")
            kafel("Ostatnie 30 dni", "\(store.pagesInLast(30))", "stron")
            kafel("Tempo", store.pagesPerHour.map { "\(Int($0))" } ?? "?", store.pagesPerHour == nil ? "włącz stoper" : "stron na godzinę")
        }
    }

    private func kafel(_ nazwa: String, _ wartosc: String, _ opis: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(nazwa).font(.footnote).foregroundStyle(Color.drugi)
            Text(wartosc).font(.system(size: 28, weight: .semibold, design: .rounded)).monospacedDigit()
            Text(opis).font(.caption).foregroundStyle(Color.drugi)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color.karta, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var wykres: some View {
        let dni = (0..<14).map { Day.add(Day.today, $0 - 13) }
        return VStack(alignment: .leading, spacing: 12) {
            Text("Ostatnie 14 dni").font(.szeryf(.title3))
            Chart(dni, id: \.self) { d in
                BarMark(x: .value("Dzień", Day.date(d), unit: .day), y: .value("Strony", store.pages(on: d)))
                    .foregroundStyle(store.dayMet(d) ? Color.sukces : Color.akcent)
                    .cornerRadius(4)
            }
            .chartXAxis { AxisMarks(values: .stride(by: .day, count: 2)) { _ in AxisValueLabel(format: .dateTime.day()) } }
            .frame(height: 160)
            Text("Zielony słupek to misja dnia na 100%.").font(.footnote).foregroundStyle(Color.drugi)
        }
    }

    private var kalendarz: some View {
        let rok = Day.year(Day.today)
        let poczatek = Day.weekDays(of: "\(rok)-01-01")[0]
        let ile = Day.between(poczatek, Day.weekDays(of: Day.today)[6]) + 1
        var naDzien: [String: Int] = [:]
        for l in store.logs { naDzien[l.day, default: 0] += l.pages }
        let szczyt = max(1, naDzien.values.max() ?? 1)
        let dni = (0..<ile).map { Day.add(poczatek, $0) }
        return VStack(alignment: .leading, spacing: 12) {
            Text("Kalendarz \(String(rok))").font(.szeryf(.title3))
            ScrollViewReader { przewin in
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHGrid(rows: Array(repeating: GridItem(.fixed(13), spacing: 3), count: 7), spacing: 3) {
                        ForEach(dni, id: \.self) { d in
                            let n = naDzien[d] ?? 0
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(n > 0 ? Color.akcent.opacity(0.25 + 0.75 * Double(n) / Double(szczyt)) : Color.pusta)
                                .frame(width: 13, height: 13)
                                .opacity(Day.year(d) != rok || d > Day.today ? 0 : 1)
                                .id(d)
                        }
                    }
                }
                .onAppear { przewin.scrollTo(Day.today, anchor: .trailing) }
            }
            .accessibilityLabel("Dni z czytaniem w tym roku: \(dni.filter { (naDzien[$0] ?? 0) > 0 }.count)")
        }
    }

    private var odznaki: some View {
        let lista = store.badges.sorted { $0.achieved && !$1.achieved }
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Odznaki").font(.szeryf(.title3))
                Spacer()
                Text("\(lista.filter(\.achieved).count) z \(lista.count)").foregroundStyle(Color.drugi)
            }
            Karta(odstep: 0) {
                ForEach(Array(lista.enumerated()), id: \.element.id) { i, o in
                    HStack(spacing: 14) {
                        Image(systemName: o.icon).font(.title3)
                            .foregroundStyle(o.achieved ? Color.akcent : Color.drugi.opacity(0.5))
                            .frame(width: 30)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(o.title).fontWeight(.semibold).foregroundStyle(o.achieved ? Color.tekst : Color.drugi)
                            Text(o.detail).font(.footnote).foregroundStyle(Color.drugi)
                        }
                        Spacer()
                        if o.achieved { Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.sukces) }
                    }
                    .padding(.vertical, 10)
                    if i < lista.count - 1 { Divider() }
                }
            }
        }
    }
}
