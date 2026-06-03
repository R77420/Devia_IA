import SwiftUI
import SwiftData

/// Catalogue avec sélection multiple. L'utilisateur coche les prestations
/// qu'il veut, ajuste les quantités, puis appuie sur "Ajouter".
struct CatalogueMultiSelectView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Prestation.nom) private var prestations: [Prestation]

    @Binding var lignes: [LigneDevisTemp]
    let tauxTVADefaut: Double

    @State private var selection:  Set<UUID>     = []
    @State private var quantites:  [UUID: Double] = [:]
    @State private var recherche:  String         = ""

    private var prestationsFiltrees: [Prestation] {
        guard !recherche.isEmpty else { return prestations }
        return prestations.filter { $0.nom.localizedCaseInsensitiveContains(recherche) }
    }

    private var groupes: [CategoriePrestation: [Prestation]] {
        Dictionary(grouping: prestationsFiltrees, by: \.categorie)
    }

    private var nbSelection: Int { selection.count }

    var body: some View {
        NavigationStack {
            List {
                ForEach(CategoriePrestation.allCases, id: \.self) { cat in
                    if let items = groupes[cat], !items.isEmpty {
                        Section {
                            ForEach(items) { p in
                                PrestationSelectRow(
                                    prestation: p,
                                    selectionne: selection.contains(p.id),
                                    quantite: Binding(
                                        get: { quantites[p.id] ?? 1 },
                                        set: { quantites[p.id] = $0 }
                                    )
                                ) {
                                    toggleSelection(p)
                                }
                            }
                        } header: {
                            Label("\(cat.emoji) \(cat.rawValue)", systemImage: "")
                                .labelStyle(.titleOnly)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .searchable(text: $recherche, prompt: "Rechercher dans le catalogue…")
            .navigationTitle("Catalogue")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: valider) {
                        if nbSelection == 0 {
                            Text("Ajouter")
                        } else {
                            Text("Ajouter (\(nbSelection))")
                                .fontWeight(.semibold)
                        }
                    }
                    .disabled(nbSelection == 0)
                }
            }
            // Bandeau récapitulatif sélection
            .safeAreaInset(edge: .bottom) {
                if nbSelection > 0 {
                    selectionBandeau
                }
            }
        }
    }

    // ─── Bandeau bas ──────────────────────────────────────────────────

    private var selectionBandeau: some View {
        HStack {
            Text("\(nbSelection) prestation\(nbSelection > 1 ? "s" : "") sélectionnée\(nbSelection > 1 ? "s" : "")")
                .font(.subheadline.bold())
            Spacer()
            Button(action: valider) {
                Text("Ajouter")
                    .fontWeight(.semibold)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(Color.blue)
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
    }

    // ─── Logique ──────────────────────────────────────────────────────

    private func toggleSelection(_ p: Prestation) {
        if selection.contains(p.id) {
            selection.remove(p.id)
        } else {
            selection.insert(p.id)
            if quantites[p.id] == nil { quantites[p.id] = 1 }
        }
    }

    private func valider() {
        let nouvelles = prestations
            .filter  { selection.contains($0.id) }
            .map     { p -> LigneDevisTemp in
                var temp = LigneDevisTemp.from(p, tauxTVA: tauxTVADefaut)
                temp.quantite = quantites[p.id] ?? 1
                return temp
            }
        lignes.append(contentsOf: nouvelles)
        dismiss()
    }
}

// MARK: - Ligne de sélection

private struct PrestationSelectRow: View {
    let prestation: Prestation
    let selectionne: Bool
    @Binding var quantite: Double
    let onTap: () -> Void

    // ID stable du TextField — empêche SwiftUI de recrée l'InputSession
    // quand selectionne bascule (RTIInputSystemClient sessionID invalide).
    private var textFieldID: String { "qty-\(prestation.id)" }

    var body: some View {
        HStack(spacing: 12) {
            // Case à cocher
            Image(systemName: selectionne ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(selectionne ? DS.accent : DS.textSecondary)
                .font(.title3)
                .onTapGesture { onTap() }

            // Infos
            VStack(alignment: .leading, spacing: 2) {
                Text(prestation.nom)
                    .font(.subheadline.bold())
                    .foregroundStyle(DS.textPrimary)
                Text("\(prestation.prixUnitaire.euroFormat) / \(prestation.unite.rawValue)")
                    .font(.caption)
                    .foregroundStyle(DS.textSecondary)
            }
            .contentShape(Rectangle())
            .onTapGesture { onTap() }

            Spacer()

            // Quantité — visible seulement si sélectionné.
            // Toujours présent dans le layout (opacity 0) pour préserver
            // l'InputSession et éviter le RTIInputSystemClient warning.
            HStack(spacing: 6) {
                Button {
                    if quantite > 0.5 { quantite = max(0.5, quantite - 1) }
                } label: {
                    Image(systemName: "minus.circle.fill")
                        .foregroundStyle(DS.accent)
                        .font(.title3)
                }
                .buttonStyle(.plain)

                TextField("", value: $quantite, format: .number.precision(.fractionLength(2)))
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.center)
                    .frame(width: 44)
                    .padding(.vertical, 4)
                    .background(DS.surface2)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .foregroundStyle(DS.textPrimary)
                    // ID stable : ne jamais recréer ce TextField
                    .id(textFieldID)

                Button {
                    quantite += 1
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .foregroundStyle(DS.accent)
                        .font(.title3)
                }
                .buttonStyle(.plain)
            }
            // opacity au lieu de if/else : la vue reste dans le layout,
            // le TextField conserve son InputSession → plus de RTIInputSystemClient warning
            .opacity(selectionne ? 1 : 0)
            .animation(.spring(response: 0.25), value: selectionne)
        }
        .padding(.vertical, 4)
    }
}
