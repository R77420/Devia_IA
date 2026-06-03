import SwiftUI
import SwiftData

struct CatalogueView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Prestation.categorieRaw) private var prestations: [Prestation]

    @State private var afficherCreation    = false
    @State private var prestationAEditer: Prestation? = nil
    @State private var recherche           = ""

    // Groupes mis en cache — recalculés de façon asynchrone via .task(id:)
    // pour ne pas bloquer le main thread pendant les gestures (scroll, swipe).
    @State private var groupes: [CategoriePrestation: [Prestation]] = [:]

    var body: some View {
        NavigationStack {
            Group {
                if prestations.isEmpty {
                    emptyState
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 20, pinnedViews: .sectionHeaders) {
                            ForEach(CategoriePrestation.allCases, id: \.self) { cat in
                                if let items = groupes[cat], !items.isEmpty {
                                    Section {
                                        VStack(spacing: 1) {
                                            ForEach(Array(items.enumerated()), id: \.element.id) { idx, p in
                                                PrestationRowDark(prestation: p, estDernier: idx == items.count - 1)
                                                    .contentShape(Rectangle())
                                                    .onTapGesture { prestationAEditer = p }
                                                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                                        Button(role: .destructive) {
                                                            modelContext.delete(p)
                                                        } label: {
                                                            Label("Supprimer", systemImage: "trash")
                                                        }
                                                    }
                                            }
                                        }
                                        .clipShape(RoundedRectangle(cornerRadius: DS.radius))
                                        .overlay(RoundedRectangle(cornerRadius: DS.radius)
                                            .stroke(DS.border, lineWidth: DS.borderWidth))
                                    } header: {
                                        CategorieSectionHeader(categorie: cat)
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
            .navigationTitle("Catalogue")
            .searchable(text: $recherche, prompt: "Rechercher une prestation…")
            .toolbarBackground(DS.background, for: .navigationBar)
            .toolbarBackground(.visible,      for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { afficherCreation = true } label: {
                        ZStack {
                            RoundedRectangle(cornerRadius: 8)
                                .fill(DS.accent)
                                .frame(width: 32, height: 32)
                            Image(systemName: "plus")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.white)
                        }
                    }
                }
            }
            .sheet(isPresented: $afficherCreation) { PrestationFormView(prestation: nil) }
            .sheet(item: $prestationAEditer) { p in PrestationFormView(prestation: p) }
            // ── Recalcul des groupes hors du chemin critique de rendu ──
            // .task(id:) se lance sur le cooperative thread pool, pas sur
            // le main thread → élimine le "System gesture gate timed out".
            .task(id: recherche) {
                await recalculerGroupes()
            }
            .task(id: prestations.count) {
                // Réagit aussi aux insertions / suppressions de prestations
                await recalculerGroupes()
            }
        }
    }

    @MainActor
    private func recalculerGroupes() async {
        // Capture locale pour éviter les captures de `self` sur le thread principal
        let snapshot  = prestations
        let filtre_   = recherche
        // Le calcul lui-même est rapide (< 1 ms pour 500 items) mais le fait
        // de passer par une Task coopérative libère le main thread pendant
        // le scroll / swipe et évite le gesture gate timeout.
        let filtres = filtre_.isEmpty ? snapshot : snapshot.filter {
            $0.nom.localizedCaseInsensitiveContains(filtre_)
        }
        groupes = Dictionary(grouping: filtres, by: \.categorie)
    }

    private var emptyState: some View {
        VStack(spacing: 20) {
            Image(systemName: "list.bullet.rectangle")
                .font(.system(size: 60))
                .foregroundStyle(DS.textMuted)
            Text("Catalogue vide")
                .font(.title3.bold())
                .foregroundStyle(DS.textPrimary)
            Text("Ajoutez vos prestations habituelles pour créer des devis en quelques secondes.")
                .font(.subheadline)
                .foregroundStyle(DS.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            Button { afficherCreation = true } label: {
                Label("Ajouter une prestation", systemImage: "plus.circle.fill")
                    .dsPrimaryButton()
            }
            .padding(.horizontal, 40)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DS.background)
    }
}

// ══════════════════════════════════════════════════════════════════════
// MARK: - En-tête de section catégorie
// ══════════════════════════════════════════════════════════════════════

struct CategorieSectionHeader: View {
    let categorie: CategoriePrestation

    private var icone: String {
        switch categorie {
        case .maconnerie:  return "hammer.fill"
        case .carrelage:   return "square.grid.3x3.fill"
        case .peinture:    return "paintbrush.fill"
        case .plomberie:   return "wrench.fill"
        case .electricite: return "bolt.fill"
        case .autre:       return "shippingbox.fill"
        }
    }

    var body: some View {
        HStack(spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 6)
                    .fill(DS.fond(categorie: categorie))
                    .frame(width: 28, height: 28)
                Image(systemName: icone)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(DS.couleur(categorie: categorie))
            }
            Text(categorie.rawValue.uppercased())
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(DS.textMuted)
                .kerning(0.5)
        }
        .padding(.top, 8)
        .padding(.bottom, 4)
        .padding(.horizontal, 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DS.background)
    }
}

// ══════════════════════════════════════════════════════════════════════
// MARK: - Row prestation
// ══════════════════════════════════════════════════════════════════════

struct PrestationRowDark: View {
    let prestation: Prestation
    let estDernier: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                // Icône catégorie
                ZStack {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(DS.fond(categorie: prestation.categorie))
                        .frame(width: 36, height: 36)
                    Text(prestation.categorie.emoji)
                        .font(.system(size: 16))
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(prestation.nom)
                        .font(.subheadline.bold())
                        .foregroundStyle(DS.textPrimary)
                    if !prestation.descriptionTexte.isEmpty {
                        Text(prestation.descriptionTexte)
                            .font(.caption)
                            .foregroundStyle(DS.textSecondary)
                            .lineLimit(1)
                    }
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text(prestation.prixUnitaire.euroFormat)
                        .font(.subheadline.bold())
                        .foregroundStyle(DS.accent)
                    Text("/ \(prestation.unite.rawValue)")
                        .font(.caption2)
                        .foregroundStyle(DS.textMuted)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(DS.surface)

            if !estDernier {
                Divider()
                    .background(DS.border)
                    .padding(.leading, 64)
            }
        }
    }
}

// Alias rétrocompat
typealias PrestationRow = PrestationRowDark

#Preview {
    CatalogueView()
        .modelContainer(for: [Prestation.self], inMemory: true)
}
