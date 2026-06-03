import SwiftUI
import SwiftData

struct ClientDetailView: View {
    @Bindable var client: Client
    @State private var afficherEdition = false

    var devisTries: [Devis] {
        client.devis.sorted { $0.dateCreation > $1.dateCreation }
    }

    var body: some View {
        List {
            // Coordonnées
            Section("Coordonnées") {
                if !client.telephone.isEmpty {
                    contactRow(label: client.telephone, icone: "phone.fill", url: "tel://\(client.telephone)")
                }
                if !client.email.isEmpty {
                    contactRow(label: client.email, icone: "envelope.fill", url: "mailto:\(client.email)")
                }
                if !client.adresseComplete.isEmpty {
                    Label(client.adresseComplete, systemImage: "mappin.circle.fill")
                }
            }

            // Historique devis
            Section("Devis (\(devisTries.count))") {
                if devisTries.isEmpty {
                    Text("Aucun devis pour ce client")
                        .foregroundStyle(.secondary)
                        .font(.subheadline)
                } else {
                    ForEach(devisTries) { d in
                        NavigationLink(destination: DevisDetailView(devis: d)) {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(d.numero).font(.subheadline.bold())
                                    Text(d.dateCreation.formatted(date: .abbreviated, time: .omitted))
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 3) {
                                    Text(d.totalTTC.euroFormat).font(.subheadline.bold())
                                    StatutBadge(statut: d.statut)
                                }
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle(client.nomComplet)
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Modifier") { afficherEdition = true }
            }
        }
        .sheet(isPresented: $afficherEdition) {
            ClientFormView(client: client)
        }
    }

    private func contactRow(label: String, icone: String, url: String) -> some View {
        Button {
            if let u = URL(string: url) { UIApplication.shared.open(u) }
        } label: {
            Label(label, systemImage: icone)
                .foregroundStyle(.primary)
        }
    }
}
