import SwiftUI
import SwiftData

struct ChoixClientView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Client.nom) private var clients: [Client]
    @Binding var clientSelectionne: Client?

    @State private var recherche = ""
    @State private var afficherCreation = false

    private var clientsFiltres: [Client] {
        guard !recherche.isEmpty else { return clients }
        return clients.filter {
            $0.nomComplet.localizedCaseInsensitiveContains(recherche)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(clientsFiltres) { c in
                    Button {
                        clientSelectionne = c
                        dismiss()
                    } label: {
                        HStack {
                            ClientRow(client: c)
                            Spacer()
                            if clientSelectionne?.id == c.id {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.blue)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    afficherCreation = true
                } label: {
                    Label("Nouveau client", systemImage: "person.badge.plus")
                }
            }
            .navigationTitle("Choisir un client")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $recherche, prompt: "Rechercher…")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
            }
            .sheet(isPresented: $afficherCreation) {
                ClientFormView(client: nil)
            }
        }
    }
}
