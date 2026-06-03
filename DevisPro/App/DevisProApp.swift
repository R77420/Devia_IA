import SwiftUI
import SwiftData

@main
struct DevisProApp: App {

    let container: ModelContainer

    init() {
        do {
            container = try ModelContainer(
                for: Client.self, Devis.self, LigneDevis.self, Prestation.self
            )
        } catch {
            fatalError("Impossible d'initialiser SwiftData : \(error)")
        }

        // Nettoyage des exports PDF de plus de 7 jours — exécuté en
        // background pour ne pas retarder le premier frame de l'UI.
        Task.detached(priority: .background) {
            PDFGenerator.nettoyerAnciensExports(joursMax: 7)
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .modelContainer(container)
        }
    }
}
