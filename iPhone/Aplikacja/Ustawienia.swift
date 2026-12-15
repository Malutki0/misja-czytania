import SwiftUI
import UniformTypeIdentifiers

struct UstawieniaEkran: View {
    @EnvironmentObject var store: Store
    @State private var wczytaj = false
    @State private var plik: URL?
    @State private var komunikat: String?

    private func ustaw<T>(_ sciezka: WritableKeyPath<Settings, T>) -> Binding<T> {
        Binding(get: { store.settings[keyPath: sciezka] }, set: { v in
            store.settings[keyPath: sciezka] = v
            store.save()
        })
    }

    private func godzina(_ h: WritableKeyPath<Settings, Int>, _ m: WritableKeyPath<Settings, Int>) -> Binding<Date> {
        Binding(get: {
            Day.cal.date(bySettingHour: store.settings[keyPath: h], minute: store.settings[keyPath: m], second: 0, of: Date()) ?? Date()
        }, set: { d in
            let c = Day.cal.dateComponents([.hour, .minute], from: d)
            store.settings[keyPath: h] = c.hour ?? 20
            store.settings[keyPath: m] = c.minute ?? 0
            store.save()
        })
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Pytanie wieczorem", isOn: ustaw(\.eveningReminder))
                    if store.settings.eveningReminder {
                        DatePicker("Godzina", selection: godzina(\.eveningHour, \.eveningMinute), displayedComponents: .hourAndMinute)
                    }
                    Toggle("Cel rano", isOn: ustaw(\.morningReminder))
                    if store.settings.morningReminder {
                        DatePicker("Godzina", selection: godzina(\.morningHour, \.morningMinute), displayedComponents: .hourAndMinute)
                    }
                    Button("Pokaż próbne pytanie za 5 sekund") {
                        Notifier.requestPermission { ok in
                            if ok { Notifier.probne(); komunikat = "Zablokuj telefon i poczekaj chwilę" }
                            else { komunikat = "Włącz powiadomienia w ustawieniach iPhone'a" }
                        }
                    }
                } header: { Text("Powiadomienia") } footer: {
                    Text("Wieczorne pytanie „Ile dziś przeczytałeś?” przytrzymaj na ekranie blokady, wpisz liczbę stron i stuknij Zapisz. Nie przyjdzie, jeśli misja dnia jest już zrobiona.")
                }

                Section("Wygląd") {
                    Picker("Motyw", selection: Binding(get: { store.settings.theme }, set: { v in
                        store.settings.theme = v
                        if v != "night" { store.settings.autoNight = nil }
                        store.save()
                    })) {
                        Text("Jak system").tag("system")
                        Text("Jasny").tag("light")
                        Text("Sepia").tag("sepia")
                        Text("Ciemny").tag("dark")
                        Text("Nocny").tag("night")
                    }
                    .id("\(store.settings.accent)-Motyw")
                    Toggle("Nocny sam od 21:00 do 6:00", isOn: Binding(get: { store.settings.autoNight == true }, set: { v in
                        store.settings.autoNight = v ? true : nil
                        store.save()
                    }))
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 44), spacing: 8)], spacing: 8) {
                        ForEach(Theme.accents, id: \.id) { k in
                            Button {
                                store.settings.accent = k.id
                                store.save()
                            } label: {
                                Circle().fill(k.color).frame(width: 32, height: 32)
                                    .overlay(Circle().strokeBorder(Color.tekst, lineWidth: store.settings.accent == k.id ? 2.5 : 0).padding(-5))
                                    .frame(width: 44, height: 44)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(k.name)
                            .accessibilityAddTraits(store.settings.accent == k.id ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section {
                    LabeledContent("Czytam po") {
                        TextField("np. kolacji", text: Binding(get: { store.settings.habitCue ?? "" }, set: { v in
                            let t = v.trimmingCharacters(in: .whitespaces)
                            store.settings.habitCue = t.isEmpty ? nil : t
                            store.save()
                        }))
                        .multilineTextAlignment(.trailing)
                    }
                    Stepper("Książek w roku: \(store.settings.yearGoal)", value: ustaw(\.yearGoal), in: 1...365)
                    Picker("Sobota i niedziela", selection: Binding(get: { store.settings.weekendPercent ?? 100 }, set: { store.setWeekendPercent($0) })) {
                        Text("Połowa celu").tag(50)
                        Text("Taki sam cel").tag(100)
                        Text("Półtora raza").tag(150)
                        Text("Dwa razy więcej").tag(200)
                    }
                    .id("\(store.settings.accent)-Sobot")
                    Toggle("Wibracja po misji", isOn: ustaw(\.sound))
                } header: { Text("Cele") } footer: {
                    Text("Jeden opuszczony dzień w tygodniu nie przerywa serii. Dzień wolny ustawisz, stukając w kratkę łańcucha.")
                }

                Section {
                    Button("Zapisz kopię") { plik = Kopia.plik(store) }
                    Button("Wczytaj kopię") { wczytaj = true }
                } header: { Text("Kopia danych") } footer: {
                    Text("Dane są tylko na tym iPhonie. Ten sam plik działa na Macu: tam to dane.json w folderze „Misja czytania” na iCloud Drive. Codzienne kopie są w Plikach, w folderze Misja Czytaj.")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.tlo)
            .navigationTitle("Ustawienia")
            .fileImporter(isPresented: $wczytaj, allowedContentTypes: [.json]) { w in
                if case let .success(url) = w { komunikat = Kopia.wczytaj(url, store) }
            }
            .sheet(item: Binding(get: { plik.map(PlikKopii.init) }, set: { plik = $0?.url })) { p in
                Udostepnij(url: p.url).presentationDetents([.medium, .large])
            }
            .dymek($komunikat)
        }
    }
}

private struct PlikKopii: Identifiable {
    let url: URL
    var id: String { url.path }
}

enum Kopia {
    static func plik(_ store: Store) -> URL? {
        guard let d = store.encoded() else { return nil }
        let u = FileManager.default.temporaryDirectory.appendingPathComponent("Misja Czytaj kopia \(Day.today).json")
        return (try? d.write(to: u, options: .atomic)) != nil ? u : nil
    }

    static func wczytaj(_ url: URL, _ store: Store) -> String {
        let dostep = url.startAccessingSecurityScopedResource()
        defer { if dostep { url.stopAccessingSecurityScopedResource() } }
        guard let d = try? Data(contentsOf: url) else { return "Nie udało się otworzyć pliku" }
        return store.importBackup(d) ? "Kopia wczytana" : "To nie jest kopia Misji Czytaj"
    }
}

struct Udostepnij: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }
    func updateUIViewController(_ v: UIActivityViewController, context: Context) {}
}
