import SwiftUI
import AppKit

@main
struct Podglad {
    @MainActor static func main() {
        _ = NSApplication.shared
        let store = Store()
        let nav = Nav()
        let out = CommandLine.arguments[1]
        func render<V: View>(_ v: V, _ name: String, _ size: CGSize, dark: Bool) {
            let view = v.environmentObject(store).environmentObject(nav).tint(.akcent)
                .frame(width: size.width, height: size.height)
                .background(Color(nsColor: .windowBackgroundColor))
                .environment(\.colorScheme, dark ? .dark : .light)
            let r = ImageRenderer(content: view)
            r.scale = 2
            if let img = r.nsImage, let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
               let png = rep.representation(using: .png, properties: [:]) {
                try? png.write(to: URL(fileURLWithPath: "\(out)/\(name)-\(dark ? "ciemny" : "jasny").png"))
            }
        }
        for dark in [false, true] {
            render(TodayContent(), "dzis", CGSize(width: 1000, height: 1400), dark: dark)
            render(LibraryContent(), "biblioteka", CGSize(width: 900, height: 620), dark: dark)
            if let b = store.books.first { render(BookDetailContent(bookID: b.id), "ksiazka", CGSize(width: 1000, height: 1900), dark: dark) }
            render(StatsContent(), "statystyki", CGSize(width: 1000, height: 2300), dark: dark)
            render(SettingsContent(), "ustawienia", CGSize(width: 900, height: 1300), dark: dark)
            render(MenuBarView(), "pasek", CGSize(width: 290, height: 230), dark: dark)
        }
        print("ok")
    }
}
