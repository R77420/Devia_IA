import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            DashboardView()
                .tabItem { Label("Accueil",   systemImage: "house.fill") }

            DevisListView()
                .tabItem { Label("Devis",     systemImage: "doc.text.fill") }

            ClientsListView()
                .tabItem { Label("Clients",   systemImage: "person.2.fill") }

            CatalogueView()
                .tabItem { Label("Catalogue", systemImage: "list.bullet.rectangle.fill") }

            SettingsView()
                .tabItem { Label("Réglages",  systemImage: "gearshape.fill") }
        }
        // ── Thème global ─────────────────────────────────────────────
        .tint(DS.accent)                             // accent orange partout
        .preferredColorScheme(.dark)                 // force le dark mode
        // Barre de tabulation sombre
        .background(DS.background)
        .onAppear {
            // Fond de la TabBar
            let appearance = UITabBarAppearance()
            appearance.configureWithOpaqueBackground()
            appearance.backgroundColor = UIColor(DS.surface)
            appearance.shadowColor = UIColor(DS.border)
            UITabBar.appearance().standardAppearance   = appearance
            UITabBar.appearance().scrollEdgeAppearance = appearance

            // NavigationBar sombre
            let navAppearance = UINavigationBarAppearance()
            navAppearance.configureWithOpaqueBackground()
            navAppearance.backgroundColor          = UIColor(DS.background)
            navAppearance.titleTextAttributes      = [.foregroundColor: UIColor.white]
            navAppearance.largeTitleTextAttributes = [.foregroundColor: UIColor.white]
            navAppearance.shadowColor              = UIColor(DS.border)
            UINavigationBar.appearance().standardAppearance   = navAppearance
            UINavigationBar.appearance().compactAppearance    = navAppearance
            UINavigationBar.appearance().scrollEdgeAppearance = navAppearance
            UINavigationBar.appearance().tintColor            = UIColor(DS.accent)
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [Client.self, Devis.self, LigneDevis.self, Prestation.self],
                        inMemory: true)
}
