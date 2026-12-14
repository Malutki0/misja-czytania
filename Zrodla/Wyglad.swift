import SwiftUI
import AppKit

// MARK: - Motyw

enum Theme {
    static var accent = "pomarancz"
    static var sepia = false
    static var night = false

    // Druga wartość to jaśniejszy odcień na ciemne tło, żeby napisy w kolorze były czytelne.
    static let accents: [(id: String, name: String, color: Color)] = [
        ("pomarancz", "Pomarańczowy", duo(0xCC612B, 0xE0804C)),
        ("czerwony", "Ceglasty", duo(0xB23A34, 0xE07A70)),
        ("roz", "Różowy", duo(0xB83B6B, 0xE07BA0)),
        ("sliwka", "Śliwkowy", duo(0x85427A, 0xC081B6)),
        ("fiolet", "Fioletowy", duo(0x5F4BB0, 0x9C8BE0)),
        ("niebieski", "Niebieski", duo(0x336BB8, 0x6E9FE0)),
        ("morski", "Morski", duo(0x1F7480, 0x4DA6B2)),
        ("zielony", "Zielony", duo(0x338561, 0x57AB86)),
        ("oliwka", "Oliwkowy", duo(0x6B7327, 0x9FA84E)),
        ("miod", "Miodowy", duo(0x9A6A0C, 0xCF9A3A)),
        ("grafit", "Grafitowy", duo(0x55606B, 0x96A2AE)),
    ]

    static func duo(_ light: Int, _ dark: Int) -> Color {
        func ns(_ h: Int) -> NSColor {
            NSColor(srgbRed: CGFloat((h >> 16) & 255) / 255, green: CGFloat((h >> 8) & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: 1)
        }
        return Color(nsColor: NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? ns(dark) : ns(light) })
    }

    // Wieczorem (21:00 do 6:00) tryb nocny może włączać się sam.
    static func isNight(_ s: Settings, hour: Int = Day.cal.component(.hour, from: Date())) -> Bool {
        s.theme == "night" || (s.autoNight == true && (hour >= 21 || hour < 6))
    }

    static func apply(_ s: Settings) {
        accent = s.accent
        night = isNight(s)
        sepia = s.theme == "sepia" && !night
        let look: NSAppearance? = night || s.theme == "dark" ? NSAppearance(named: .darkAqua)
            : s.theme == "light" || sepia ? NSAppearance(named: .aqua) : nil
        if let app = NSApp, app.appearance?.name != look?.name { app.appearance = look }
    }
}

extension Color {
    static var akcent: Color { Theme.accents.first { $0.id == Theme.accent }?.color ?? Theme.accents[0].color }
    static let sukces = Theme.duo(0x389457, 0x55A871)
    static var wolny: Color { Theme.night ? Color(red: 0.62, green: 0.56, blue: 0.72) : .blue }
    static var tekst: Color { Theme.night ? Color(red: 0.88, green: 0.78, blue: 0.65) : .primary }
    static var karta: Color {
        if Theme.night { return Color(red: 0.95, green: 0.75, blue: 0.52).opacity(0.07) }
        return Theme.sepia ? Color(red: 0.36, green: 0.27, blue: 0.16).opacity(0.07) : Color.primary.opacity(0.05)
    }
    static var tlo: Color {
        if Theme.night { return Color(red: 0.098, green: 0.078, blue: 0.063) }
        return Theme.sepia ? Color(red: 0.97, green: 0.94, blue: 0.88) : Color(nsColor: .windowBackgroundColor)
    }
}

extension View {
    // Tło i kolor tekstu z wybranego motywu. Dla okien i arkuszy.
    func motyw() -> some View { foregroundStyle(Color.tekst).background(Color.tlo).tint(.akcent) }
}

extension Font {
    static func serif(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font { .system(size: size, weight: weight, design: .serif) }
}

// MARK: - Elementy

struct CoverView: View {
    @EnvironmentObject var store: Store
    let book: Book
    var width: CGFloat = 90
    var shadow = true
    var body: some View {
        Group {
            if let img = store.coverImage(book) {
                Image(nsImage: img).resizable().aspectRatio(contentMode: .fill)
            } else {
                ZStack {
                    Color.akcent.opacity(0.14)
                    VStack(spacing: width * 0.05) {
                        Text(book.title.isEmpty ? "Nowa książka" : book.title).font(.serif(max(9, width * 0.13), .bold)).multilineTextAlignment(.center)
                        Rectangle().fill(Color.akcent).frame(width: width * 0.25, height: max(1, width * 0.012))
                        Text(book.author).font(.system(size: max(7, width * 0.08))).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }
                    .padding(width * 0.1)
                    .foregroundStyle(Color.akcent)
                }
            }
        }
        .frame(width: width, height: width * 1.5)
        .clipShape(RoundedRectangle(cornerRadius: max(3, width * 0.035)))
        .overlay(RoundedRectangle(cornerRadius: max(3, width * 0.035)).stroke(.primary.opacity(0.07)))
        .shadow(color: .black.opacity(shadow ? 0.22 : 0), radius: width * 0.06, y: width * 0.03)
    }
}

struct ProgressBar: View {
    let value: Double
    var height: CGFloat = 8
    var color: Color? = nil
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(.primary.opacity(0.08))
                Capsule().fill(value >= 1 ? Color.sukces : (color ?? Color.akcent))
                    .frame(width: value <= 0 ? 0 : max(height, g.size.width * min(1, value)))
                    .animation(.easeOut(duration: 0.6), value: value)
            }
        }
        .frame(height: height)
    }
}

struct Ring: View {
    let value: Double
    var size: CGFloat = 150
    var line: CGFloat = 14
    var body: some View {
        ZStack {
            Circle().stroke(.primary.opacity(0.08), lineWidth: line)
            Circle().trim(from: 0, to: min(1, max(0, value)))
                .stroke(value >= 1 ? Color.sukces : Color.akcent, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.spring(response: 0.6, dampingFraction: 0.8), value: value)
        }
        .frame(width: size, height: size)
    }
}

struct Chip: View {
    let text: String
    var color: Color = .secondary
    var body: some View {
        Text(text).font(.caption.weight(.medium)).foregroundStyle(color)
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(color.opacity(0.12), in: Capsule())
    }
}

struct Tile: View {
    let title: String
    let value: String
    var note: String = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            Text(value).font(.system(size: 26, weight: .semibold, design: .rounded)).lineLimit(1).minimumScaleFactor(0.6)
            Text(note.isEmpty ? " " : note).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color.karta, in: RoundedRectangle(cornerRadius: 12))
    }
}

struct Card<C: View>: View {
    @ViewBuilder var content: C
    var body: some View {
        content
            .padding(22)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.karta, in: RoundedRectangle(cornerRadius: 16))
    }
}

struct SectionTitle: View {
    let text: String
    var body: some View { Text(text).font(.serif(20)) }
}

struct Stars: View {
    let rating: Int
    var size: CGFloat = 16
    var onSet: ((Int) -> Void)? = nil
    var body: some View {
        HStack(spacing: 3) {
            ForEach(1...5, id: \.self) { i in
                Image(systemName: i <= rating ? "star.fill" : "star")
                    .font(.system(size: size))
                    .foregroundStyle(i <= rating ? Color.akcent : Color.secondary.opacity(0.5))
                    .onTapGesture { onSet?(i == rating ? 0 : i) }
            }
        }
    }
}

extension BookStatus {
    var color: Color {
        switch self {
        case .reading: return .akcent
        case .queue, .paused: return .secondary
        case .done: return .sukces
        case .wishlist: return .wolny
        }
    }
}

// MARK: - Konfetti

struct Confetti: View {
    let start = Date()
    struct Piece { let x: Double; let speed: Double; let size: Double; let hue: Double; let spin: Double; let delay: Double }
    let pieces: [Piece] = (0..<140).map { _ in
        Piece(x: .random(in: 0...1), speed: .random(in: 0.25...0.6), size: .random(in: 5...10),
              hue: [0.04, 0.10, 0.35, 0.58, 0.85].randomElement()!, spin: .random(in: 2...8), delay: .random(in: 0...0.8))
    }
    var body: some View {
        TimelineView(.animation) { tl in
            Canvas { ctx, size in
                let t = tl.date.timeIntervalSince(start)
                for p in pieces {
                    let tt = t - p.delay
                    guard tt > 0 else { continue }
                    let y = -20 + tt * p.speed * size.height
                    guard y < size.height + 20 else { continue }
                    let x = p.x * size.width + sin(tt * p.spin) * 18
                    var c = ctx
                    c.translateBy(x: x, y: y)
                    c.rotate(by: .radians(tt * p.spin))
                    c.fill(Path(CGRect(x: -p.size / 2, y: -p.size / 4, width: p.size, height: p.size / 2)),
                           with: .color(Color(hue: p.hue, saturation: 0.75, brightness: 0.95)))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Kalendarz roku (jak na GitHubie)

struct YearHeatmap: View {
    @EnvironmentObject var store: Store
    var year: Int = Day.year(Day.today)
    var body: some View {
        let first = "\(year)-01-01"
        let start = Day.weekDays(of: first).first ?? first
        let weeks = 53
        let perDay = Dictionary(grouping: store.logs, by: \.day).mapValues { $0.reduce(0) { $0 + $1.pages } }
        let maxP = max(1, perDay.values.max() ?? 1)
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 3) {
                VStack(spacing: 3) {
                    ForEach(0..<7, id: \.self) { r in
                        Text(r % 2 == 0 ? Day.shortNames[r] : "").font(.system(size: 9)).foregroundStyle(.secondary).frame(width: 16, height: 11)
                    }
                }
                ForEach(0..<weeks, id: \.self) { w in
                    VStack(spacing: 3) {
                        ForEach(0..<7, id: \.self) { r in
                            let d = Day.add(start, w * 7 + r)
                            let p = perDay[d] ?? 0
                            RoundedRectangle(cornerRadius: 2)
                                .fill(Day.year(d) != year ? Color.clear
                                      : p == 0 ? Color.primary.opacity(d > Day.today ? 0.03 : 0.07)
                                      : Color.akcent.opacity(0.25 + 0.75 * Double(p) / Double(maxP)))
                                .frame(width: 11, height: 11)
                                .overlay(RoundedRectangle(cornerRadius: 2).stroke(d == Day.today ? Color.primary.opacity(0.6) : .clear, lineWidth: 1))
                                .help(p > 0 ? "\(Day.pretty(d, "d MMMM")): \(p) stron" : Day.pretty(d, "d MMMM"))
                        }
                    }
                }
            }
            HStack(spacing: 4) {
                Text("mniej").font(.caption2).foregroundStyle(.secondary)
                ForEach([0.0, 0.3, 0.55, 0.8, 1.0], id: \.self) { o in
                    RoundedRectangle(cornerRadius: 2).fill(o == 0 ? Color.primary.opacity(0.07) : Color.akcent.opacity(0.25 + 0.75 * o)).frame(width: 11, height: 11)
                }
                Text("więcej").font(.caption2).foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Karta do udostępnienia

struct ShareCard: View {
    let store: Store
    let book: Book
    var body: some View {
        let days = Set(store.logs(for: book).map(\.day)).count
        VStack(spacing: 22) {
            Text("MISJA UKOŃCZONA").font(.system(size: 14, weight: .bold)).tracking(4).foregroundStyle(Color.akcent)
            CoverView(book: book, width: 220).environmentObject(store)
            Text(book.title).font(.serif(34, .bold)).multilineTextAlignment(.center)
            Text(book.author).font(.title3).foregroundStyle(.secondary)
            HStack(spacing: 34) {
                stat("\(book.totalPages)", "stron")
                stat("\(max(1, days))", days == 1 ? "dzień" : "dni")
                stat("\(store.streak)", "dni serii")
            }
            Text("Misja Czytaj").font(.serif(15)).foregroundStyle(.secondary)
        }
        .padding(48)
        .frame(width: 540, height: 860)
        .foregroundStyle(Color.black)
        .background(Color(red: 0.97, green: 0.94, blue: 0.88))
        .environment(\.colorScheme, .light)
    }
    func stat(_ v: String, _ l: String) -> some View {
        VStack(spacing: 2) {
            Text(v).font(.system(size: 30, weight: .bold, design: .rounded))
            Text(l).font(.caption).foregroundStyle(.secondary)
        }
    }
}
