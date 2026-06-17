import SwiftUI

struct ContentView: View {
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            DashboardView()
                .tabItem { Label("Today", systemImage: "sun.max.fill") }
                .tag(0)

            CollectionView()
                .tabItem { Label("Plants", systemImage: "leaf.fill") }
                .tag(1)

            ProductsView()
                .tabItem { Label("Products", systemImage: "drop.fill") }
                .tag(2)

            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape.fill") }
                .tag(3)
        }
        .tint(Color.tendGreen)
        .background(Color.tendBackground)
        .onOpenURL { url in
            if url.scheme == "tend", url.host == "dashboard" {
                selectedTab = 0
            }
        }
    }
}
