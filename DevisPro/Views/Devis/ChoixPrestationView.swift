import SwiftUI
import SwiftData

struct ChoixPrestationView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Prestation.categorieRaw) private var prestations: [Prestation]
    @Binding var lignes: [LigneDevisTemp]

    @State private var recherche = ""

    private var groupes: [CategoriePrestation: [Prestation]] {
        let filtre = recherche.isEmpty ? prestations : prestations.filter {
            $0.nom.localizedCaseInsensitiveContains(recherche)
        }
        return Dictionary(grouping: filtre, by: \.categorie)
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(CategoriePrestation.allCases, id: \.self) { cat in
                    if let items = groupes[cat], !items.isEmpty {
                        Section("\(cat.emoji) \(cat.rawValue)") {
                            ForEach(items) { p in
                                Button {
                                    ajouterPrestation(p)
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(p.nom).font(.subheadline.bold())
                                        }
                                        Spacer()
                                        Text("\(p.prixUnitaire.euroFormat) / \(p.unite.rawValue)")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                        Image(systemName: "plus.circle")
                                            .foregroundStyle(.blue)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Catalogue")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $recherche, prompt: "Rechercher…")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Terminé") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
    }

    private func ajouterPrestation(_ p: Prestation) {
        lignes.append(.from(p))
    }
}
