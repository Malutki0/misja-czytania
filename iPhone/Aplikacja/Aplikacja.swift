import SwiftUI
import UserNotifications

extension Store {
    /// Jeden magazyn na całą aplikację. Odpowiedź z powiadomienia trafia do tego samego miejsca co ekrany.
    static let shared = Store()
}

@main
struct MisjaCzytajApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var store = Store.shared
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            Glowny()
                .environmentObject(store)
                .preferredColorScheme(Theme.scheme(store.settings))
                .tint(Theme.accents.first { $0.id == store.settings.accent }?.color ?? Color.akcent)
        }
        .onChange(of: phase) { _, p in
            guard p == .active else { return }
            Theme.apply(store.settings)
            Notifier.reschedule(store)
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        Notifier.registerCategories()
        return true
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) {
        done([.banner, .sound])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler done: @escaping () -> Void) {
        DispatchQueue.main.async {
            Notifier.handle(response, store: .shared)
            done()
        }
    }
}

struct Glowny: View {
    @EnvironmentObject var store: Store
    @State private var karta = 0

    var body: some View {
        TabView(selection: $karta) {
            DzisEkran(karta: $karta)
                .tabItem { Label("Dziś", systemImage: "target") }.tag(0)
            BibliotekaEkran()
                .tabItem { Label("Biblioteka", systemImage: "books.vertical") }.tag(1)
            StatystykiEkran()
                .tabItem { Label("Statystyki", systemImage: "chart.bar") }.tag(2)
            UstawieniaEkran()
                .tabItem { Label("Ustawienia", systemImage: "slider.horizontal.3") }.tag(3)
        }
        .sheet(item: $store.finishedBook) { b in KoniecKsiazki(book: b) }
    }
}
