import SwiftUI
import UIKit

// MARK: - Motyw (te same kolory i nazwy co na Macu)

enum Theme {
    static var accent = "pomarancz"
    static var sepia = false
    static var night = false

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

    static func ui(_ h: Int) -> UIColor {
        UIColor(red: CGFloat((h >> 16) & 255) / 255, green: CGFloat((h >> 8) & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: 1)
    }

    static func duo(_ light: Int, _ dark: Int) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? ui(dark) : ui(light) })
    }

    static func isNight(_ s: Settings, hour: Int = Day.cal.component(.hour, from: Date())) -> Bool {
        s.theme == "night" || (s.autoNight == true && (hour >= 21 || hour < 6))
    }

    static func apply(_ s: Settings) {
        accent = s.accent
        night = isNight(s)
        sepia = s.theme == "sepia" && !night
        // Menu, kalendarze i pasek kart w iOS biorą kolor i tryb z okna, nie ze SwiftUI.
        // Bez tego po zmianie koloru część elementów zostawała w starym.
        let kolor = UIColor(accents.first { $0.id == accent }?.color ?? accents[0].color)
        let styl: UIUserInterfaceStyle = scheme(s) == .dark ? .dark : scheme(s) == .light ? .light : .unspecified
        DispatchQueue.main.async {
            for scena in UIApplication.shared.connectedScenes {
                for okno in (scena as? UIWindowScene)?.windows ?? [] {
                    okno.tintColor = kolor
                    okno.overrideUserInterfaceStyle = styl
                }
            }
        }
    }

    static func scheme(_ s: Settings) -> ColorScheme? {
        if isNight(s) || s.theme == "dark" { return .dark }
        if s.theme == "light" || s.theme == "sepia" { return .light }
        return nil
    }
}

extension Color {
    static var akcent: Color { Theme.accents.first { $0.id == Theme.accent }?.color ?? Theme.accents[0].color }
    static let sukces = Theme.duo(0x389457, 0x55A871)
    static var tekst: Color { Theme.night ? Color(red: 0.88, green: 0.78, blue: 0.65) : .primary }
    static var drugi: Color { Theme.night ? Color(red: 0.64, green: 0.55, blue: 0.45) : .secondary }
    static var karta: Color {
        if Theme.night { return Color(red: 0.16, green: 0.125, blue: 0.10) }
        if Theme.sepia { return Color(red: 0.99, green: 0.97, blue: 0.92) }
        return Color(uiColor: .secondarySystemGroupedBackground)
    }
    static var tlo: Color {
        if Theme.night { return Color(red: 0.098, green: 0.078, blue: 0.063) }
        if Theme.sepia { return Color(red: 0.95, green: 0.91, blue: 0.84) }
        return Color(uiColor: .systemGroupedBackground)
    }
    static var pusta: Color { Color.primary.opacity(Theme.night ? 0.08 : 0.07) }
}

extension Font {
    static func szeryf(_ style: Font.TextStyle, _ weight: Font.Weight = .bold) -> Font {
        .system(style, design: .serif).weight(weight)
    }
}

// MARK: - Elementy

struct Karta<Tresc: View>: View {
    var odstep: CGFloat = 14
    @ViewBuilder var tresc: Tresc
    var body: some View {
        VStack(alignment: .leading, spacing: odstep) { tresc }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .background(Color.karta, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

/// Główny przycisk: w ciemnych motywach ciemny napis na jasnym akcencie, żeby był czytelny.
struct GlownyStyl: ButtonStyle {
    var szeroki = true
    func makeBody(configuration: Configuration) -> some View { Wnetrze(c: configuration, szeroki: szeroki) }
    struct Wnetrze: View {
        let c: ButtonStyleConfiguration
        let szeroki: Bool
        @Environment(\.colorScheme) private var schemat
        @Environment(\.isEnabled) private var aktywny
        var body: some View {
            c.label
                .font(.body.weight(.semibold))
                .frame(maxWidth: szeroki ? .infinity : nil, minHeight: 50)
                .padding(.horizontal, 18)
                .foregroundStyle(schemat == .dark ? Color.black.opacity(0.85) : .white)
                .background(.tint.opacity(aktywny ? 1 : 0.4), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .scaleEffect(c.isPressed ? 0.97 : 1)
                .animation(.easeOut(duration: 0.15), value: c.isPressed)
        }
    }
}

struct DrugiStyl: ButtonStyle {
    var szeroki = true
    func makeBody(configuration c: Configuration) -> some View {
        c.label
            .font(.body.weight(.semibold))
            .frame(maxWidth: szeroki ? .infinity : nil, minHeight: 50)
            .padding(.horizontal, 14)
            .foregroundStyle(Color.tekst)
            .background(Color.pusta, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .scaleEffect(c.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.15), value: c.isPressed)
    }
}

extension ButtonStyle where Self == GlownyStyl {
    static var glowny: GlownyStyl { GlownyStyl() }
}
extension ButtonStyle where Self == DrugiStyl {
    static var drugi: DrugiStyl { DrugiStyl() }
}

struct Pasek: View {
    let wartosc: Double
    var wysokosc: CGFloat = 8
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.pusta)
                Capsule().fill(wartosc >= 1 ? AnyShapeStyle(Color.sukces) : AnyShapeStyle(.tint))
                    .frame(width: g.size.width * min(1, max(0, wartosc)))
            }
        }
        .frame(height: wysokosc)
        .animation(.spring(duration: 0.5), value: wartosc)
        .accessibilityValue("\(Int(min(1, wartosc) * 100)) procent")
    }
}

struct Okladka: View {
    @EnvironmentObject var store: Store
    let book: Book
    var szerokosc: CGFloat = 80

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6, style: .continuous).fill(.tint.opacity(0.16))
            Text(book.title)
                .font(.system(size: szerokosc * 0.13, weight: .bold, design: .serif))
                .foregroundStyle(.tint)
                .multilineTextAlignment(.center)
                .padding(szerokosc * 0.09)
            if let img = store.coverImage(book) {
                Image(uiImage: img).resizable().scaledToFill()
            }
        }
        .frame(width: szerokosc, height: szerokosc * 1.5)
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .shadow(color: .black.opacity(0.18), radius: 6, y: 3)
        .accessibilityHidden(true)
    }
}

/// Krótki komunikat na dole ekranu, z „Cofnij” gdy da się cofnąć.
struct Dymek: ViewModifier {
    @Binding var tekst: String?
    var cofnij: (() -> Void)?

    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            if let t = tekst {
                HStack(spacing: 16) {
                    Text(t).font(.subheadline.weight(.medium))
                    if let cofnij {
                        Button("Cofnij") { cofnij(); tekst = nil }
                            .font(.subheadline.weight(.bold))
                    }
                }
                .padding(.horizontal, 18).padding(.vertical, 13)
                .background(.regularMaterial, in: Capsule())
                .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
                .padding(.bottom, 12)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .task(id: t) {
                    try? await Task.sleep(for: .seconds(4))
                    withAnimation { tekst = nil }
                }
            }
        }
        .animation(.spring(duration: 0.35), value: tekst)
    }
}

extension View {
    func dymek(_ tekst: Binding<String?>, cofnij: (() -> Void)? = nil) -> some View {
        modifier(Dymek(tekst: tekst, cofnij: cofnij))
    }
}

enum Odmiana {
    static func stron(_ n: Int) -> String { "\(n) \(slowo(n, "strona", "strony", "stron"))" }
    static func dni(_ n: Int) -> String { "\(n) \(n == 1 ? "dzień" : "dni")" }
    static func slowo(_ n: Int, _ a: String, _ b: String, _ c: String) -> String {
        if n == 1 { return a }
        let d = n % 10, s = n % 100
        return (2...4).contains(d) && !(12...14).contains(s) ? b : c
    }
}

/// Wiersz z wyborem jednej opcji z listy. Zamiast systemowego Pickera, bo na nowszym iOS
/// jego napis nie zmieniał koloru razem z aplikacją.
struct Wybor<Wartosc: Hashable>: View {
    @EnvironmentObject var store: Store
    let tytul: String
    @Binding var wartosc: Wartosc
    let opcje: [(String, Wartosc)]

    init(_ tytul: String, wartosc: Binding<Wartosc>, opcje: [(String, Wartosc)]) {
        self.tytul = tytul
        self._wartosc = wartosc
        self.opcje = opcje
    }

    var body: some View {
        let kolor = Theme.accents.first { $0.id == store.settings.accent }?.color ?? Color.akcent
        HStack {
            Text(tytul)
            Spacer()
            Menu {
                ForEach(opcje, id: \.1) { o in
                    Button { wartosc = o.1 } label: {
                        if o.1 == wartosc { Label(o.0, systemImage: "checkmark") } else { Text(o.0) }
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Text(opcje.first { $0.1 == wartosc }?.0 ?? "")
                    Image(systemName: "chevron.up.chevron.down").font(.footnote.weight(.semibold))
                }
                .foregroundStyle(kolor)
            }
        }
    }
}

