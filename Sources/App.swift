import SwiftUI

@main
struct GestaltViewerApp: App {
    @StateObject private var store = OverrideStore()
    @StateObject private var model = GestaltViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .environmentObject(model)
        }
    }
}

final class GestaltViewModel: ObservableObject {
    @Published var rows: [(GestaltKeyInfo, GestaltValue)] = []
    @Published var loaded = false

    var successCount: Int { rows.filter { $0.1.succeeded }.count }

    func reload() {
        DispatchQueue.global(qos: .userInitiated).async {
            let result = GestaltReader.readAll()
            DispatchQueue.main.async {
                self.rows = result
                self.loaded = true
            }
        }
    }

    func value(for key: String) -> GestaltValue? {
        rows.first { $0.0.key == key }?.1
    }
}

struct ContentView: View {
    var body: some View {
        TabView {
            MobileGestaltView()
                .tabItem { Label("MobileGestalt", systemImage: "slider.horizontal.3") }
            PosterBoardView()
                .tabItem { Label("PosterBoard", systemImage: "photo.on.rectangle.angled") }
            RestoreView()
                .tabItem { Label("恢复", systemImage: "archivebox") }
            SettingsView()
                .tabItem { Label("设置", systemImage: "gearshape") }
        }
    }
}
