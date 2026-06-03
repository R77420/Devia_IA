import SwiftUI
import SwiftData

/// Ajoute des lignes à un devis existant depuis le catalogue
struct AjoutLigneView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Bindable var devis: Devis
    @Query(sort: \Prestation.categorieRaw) private var prestations: [Prestation]

    @State private var recherche = ""

    var body: some View {
        NavigationStack {
            List {
                ForEach(CategoriePrestation.allCases, id: \.self) { cat in
                    let items = prestations.filter { $0.categorie == cat }
                    if !items.isEmpty {
                        Section("\(cat.emoji) \(cat.rawValue)") {
                            ForEach(items) { p in
                                Button {
                                    ajouterLigne(from: p)
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(p.nom).font(.subheadline.bold())
                                        }
                                        Spacer()
                                        Text("\(p.prixUnitaire.euroFormat) / \(p.unite.rawValue)")
                                            .font(.caption).foregroundStyle(.secondary)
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
            .navigationTitle("Ajouter une ligne")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Terminé") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
    }

    private func ajouterLigne(from prestation: Prestation) {
        let ligne = LigneDevis(
            ordre: devis.lignes.count,
            nomPrestation: prestation.nom,
            descriptionTexte: prestation.descriptionTexte,
            prixUnitaire: prestation.prixUnitaire,
            unite: prestation.unite,
            quantite: 1,
            tauxTVA: 20
        )
        modelContext.insert(ligne)
        ligne.devis = devis
        devis.lignes.append(ligne)
    }
}
