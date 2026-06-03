import SwiftUI
import SwiftData

struct ClientsListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Client.nom) private var clients: [Client]

    @State private var recherche       = ""
    @State private var afficherCreation = false

    private var clientsFiltres: [Client] {
        guard !recherche.isEmpty else { return clients }
        return clients.filter {
            $0.nomComplet.localizedCaseInsensitiveContains(recherche) ||
            $0.telephone.contains(recherche) ||
            $0.ville.localizedCaseInsensitiveContains(recherche)
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if clientsFiltres.isEmpty {
                    emptyState
                } else {
                    ScrollView {
                        LazyVStack(spacing: 8) {
                            ForEach(clientsFiltres) { client in
                                NavigationLink(destination: ClientDetailView(client: client)) {
                                    ClientRowDark(client: client)
                                }
                                .buttonStyle(.plain)
                                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                    Button(role: .destructive) {
                                        modelContext.delete(client)
                                    } label: {
                                        Label("Supprimer", systemImage: "trash")
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                    }
                    .background(DS.background)
                }
            }
            .background(DS.background)
            .navigationTitle("Clients")
            .searchable(text: $recherche, prompt: "Nom, ville, téléphone…")
            .toolbarBackground(DS.background, for: .navigationBar)
            .toolbarBackground(.visible,      for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { afficherCreation = true } label: {
                        Image(systemName: "person.badge.plus")
                            .fontWeight(.bold)
                            .foregroundStyle(DS.accent)
                    }
                }
            }
            .sheet(isPresented: $afficherCreation) {
                ClientFormView(client: nil)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "person.2.slash")
                .font(.system(size: 56))
                .foregroundStyle(DS.textMuted)
            Text("Aucun client")
                .font(.title3.bold())
                .foregroundStyle(DS.textPrimary)
            Text(recherche.isEmpty
                 ? "Ajoutez votre premier client avec le bouton +"
                 : "Aucun résultat pour « \(recherche) »")
                .font(.subheadline)
                .foregroundStyle(DS.textSecondary)
                .multilineTextAlignment(.center)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DS.background)
    }

    private func supprimer(at offsets: IndexSet) {
        for i in offsets { modelContext.delete(clientsFiltres[i]) }
    }
}

// ══════════════════════════════════════════════════════════════════════
// MARK: - Row client
// ══════════════════════════════════════════════════════════════════════

struct ClientRowDark: View {
    let client: Client

    private var initiale: String { client.nom.prefix(1).uppercased() }

    var body: some View {
        HStack(spacing: 14) {
            // Avatar initiale
            ZStack {
                Circle()
                    .fill(DS.accentSoft)
                    .frame(width: 46, height: 46)
                Text(initiale)
                    .font(.headline.bold())
                    .foregroundStyle(DS.accent)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(client.nomComplet)
                    .font(.subheadline.bold())
                    .foregroundStyle(DS.textPrimary)
                if !client.telephone.isEmpty {
                    Label(client.telephone, systemImage: "phone")
                        .font(.caption)
                        .foregroundStyle(DS.textSecondary)
                }
                if !client.ville.isEmpty {
                    Label(client.ville, systemImage: "mappin")
                        .font(.caption)
                        .foregroundStyle(DS.textMuted)
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 4) {
                Text("\(client.devis.count)")
                    .font(.headline.bold())
                    .foregroundStyle(DS.accent)
                Text("devis")
                    .font(.caption2)
                    .foregroundStyle(DS.textMuted)
            }

            Image(systemName: "chevron.right")
                .font(.caption.bold())
                .foregroundStyle(DS.textMuted)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(DS.surface)
        .clipShape(RoundedRectangle(cornerRadius: DS.radius))
        .overlay(RoundedRectangle(cornerRadius: DS.radius).stroke(DS.border, lineWidth: DS.borderWidth))
    }
}

// Alias rétrocompat
typealias ClientRow = ClientRowDark

#Preview {
    ClientsListView()
        .modelContainer(for: [Client.self, Devis.self, LigneDevis.self, Prestation.self],
                        inMemory: true)
}
