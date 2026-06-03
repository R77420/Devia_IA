import SwiftUI
import SwiftData

// ══════════════════════════════════════════════════════════════════════
// MARK: - DevisListView
// ══════════════════════════════════════════════════════════════════════

struct DevisListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Devis.dateCreation, order: .reverse) private var devis: [Devis]

    @State private var filtreStatut:     StatutDevis?    = nil
    @State private var afficherCreation                   = false
    @State private var recherche                          = ""
    @State private var devisFiltres:     [Devis]         = []

    // Navigation programmatique — évite que NavigationLink interfère
    // avec le SwipeAction horizontal.
    @State private var navigationTarget: Devis?          = nil

    // Sheets / alerts centralisés
    @State private var partagePayload:   PartagePayload? = nil
    @State private var devisASupprimer:  Devis?          = nil
    @State private var erreurPDF:        String?         = nil

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                filtresSection
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(DS.background)
                Divider().background(DS.border)

                if devisFiltres.isEmpty {
                    emptyState
                } else {
                    // ScrollView + LazyVStack : pas de List, pas de swipeActions
                    // natifs. On gère le swipe via SwipeAction (ScrollView horizontal).
                    ScrollView(.vertical) {
                        LazyVStack(spacing: 8) {
                            ForEach(devisFiltres) { devis in
                                SwipeAction(
                                    cornerRadius: DS.radius,
                                    direction:    .trailing
                                ) {
                                    // Tap → navigation programmatique
                                    Button {
                                        navigationTarget = devis
                                    } label: {
                                        DevisRowDark(devis: devis)
                                    }
                                    .buttonStyle(.plain)

                                } actions: {
                                    // Actions calculées selon le statut du devis
                                    buildActions(for: devis)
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
            .navigationTitle("Devis")
            .searchable(text: $recherche, prompt: "Numéro, client, chantier…")
            .toolbarBackground(DS.background, for: .navigationBar)
            .toolbarBackground(.visible,      for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { afficherCreation = true } label: {
                        Image(systemName: "plus")
                            .fontWeight(.bold)
                            .foregroundStyle(DS.accent)
                    }
                }
            }
            // Destination de navigation programmatique
            .navigationDestination(item: $navigationTarget) { devis in
                DevisDetailView(devis: devis)
            }
        }
        // ── Sheets ────────────────────────────────────────────────────
        .sheet(isPresented: $afficherCreation) { NouveauDevisView() }
        .sheet(item: $partagePayload) { p in
            ShareSheet(items: p.items).ignoresSafeArea()
        }
        // ── Alerts ────────────────────────────────────────────────────
        .alert("Supprimer ce devis ?", isPresented: .init(
            get: { devisASupprimer != nil },
            set: { if !$0 { devisASupprimer = nil } }
        )) {
            Button("Annuler", role: .cancel) { devisASupprimer = nil }
            Button("Supprimer", role: .destructive) {
                if let d = devisASupprimer { modelContext.delete(d) }
                devisASupprimer = nil
            }
        } message: {
            if let d = devisASupprimer {
                Text("Le devis \(d.numero) sera définitivement supprimé.")
            }
        }
        .alert("Erreur", isPresented: .init(
            get: { erreurPDF != nil },
            set: { if !$0 { erreurPDF = nil } }
        )) {
            Button("OK", role: .cancel) { erreurPDF = nil }
        } message: { Text(erreurPDF ?? "") }
        // ── Recalcul filtres (hors chemin critique de rendu) ──────────
        .task(id: recherche)    { await recalculerFiltres() }
        .task(id: filtreStatut) { await recalculerFiltres() }
        .task(id: devis.count)  { await recalculerFiltres() }
    }

    // ══════════════════════════════════════════════════════════════════
    // MARK: - Actions de swipe selon statut
    // ══════════════════════════════════════════════════════════════════
    // Retourne [Action] calculé → injecté dans @ActionBuilder via
    // buildExpression([Action]) défini dans ActionBuilder.

    private func buildActions(for devis: Devis) -> [Action] {
        var result: [Action] = []

        switch devis.statut {

        case .brouillon:
            result.append(Action(
                tint: DS.info, icon: "paperplane.fill", label: "Envoyer"
            ) {
                Haptique.medium()
                devis.statut = .envoye
            })
            result.append(Action(
                tint: DS.accent, icon: "doc.on.doc.fill", label: "Copier"
            ) {
                Haptique.medium()
                DevisActionsService.dupliquer(devis, dans: modelContext)
            })

        case .envoye:
            result.append(Action(
                tint: DS.success, icon: "checkmark.circle.fill", label: "Accepté"
            ) {
                Haptique.medium()
                devis.statut = .accepte
            })
            result.append(Action(
                tint: .red, icon: "xmark.circle.fill", label: "Refusé"
            ) {
                Haptique.medium()
                devis.statut = .refuse
            })
            result.append(Action(
                tint: DS.accent, icon: "bell.fill", label: "Relancer"
            ) {
                Haptique.medium()
                partagePayload = PartagePayload(
                    items: [DevisActionsService.texteRelance(devis)]
                )
            })

        case .accepte:
            result.append(Action(
                tint: DS.info, icon: "doc.richtext.fill", label: "PDF"
            ) {
                Haptique.medium()
                Task { @MainActor in
                    do {
                        let url = try PDFGenerator.sauvegarderTemp(devis: devis)
                        partagePayload = PartagePayload(items: [url])
                    } catch {
                        erreurPDF = error.localizedDescription
                    }
                }
            })
            result.append(Action(
                tint: DS.accent, icon: "doc.on.doc.fill", label: "Copier"
            ) {
                Haptique.medium()
                DevisActionsService.dupliquer(devis, dans: modelContext)
            })

        case .refuse:
            result.append(Action(
                tint: DS.accent, icon: "doc.on.doc.fill", label: "Copier"
            ) {
                Haptique.medium()
                DevisActionsService.dupliquer(devis, dans: modelContext)
            })
        }

        // Supprimer : toujours en dernier (bouton le plus à droite)
        result.append(Action(
            tint: .red, icon: "trash.fill", label: "Supprimer"
        ) {
            Haptique.medium()
            devisASupprimer = devis
        })

        return result
    }

    // ══════════════════════════════════════════════════════════════════
    // MARK: - Filtres
    // ══════════════════════════════════════════════════════════════════

    private var filtresSection: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                FiltreChip(label: "Tous", actif: filtreStatut == nil) {
                    filtreStatut = nil
                }
                ForEach(StatutDevis.allCases, id: \.self) { s in
                    FiltreChip(label: s.rawValue,
                               actif: filtreStatut == s,
                               couleur: DS.couleur(statut: s)) {
                        filtreStatut = filtreStatut == s ? nil : s
                    }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "doc.text.magnifyingglass")
                .font(.system(size: 56)).foregroundStyle(DS.textMuted)
            Text("Aucun devis")
                .font(.title3.bold()).foregroundStyle(DS.textPrimary)
            Text(recherche.isEmpty
                 ? "Appuyez sur + pour créer votre premier devis"
                 : "Aucun résultat pour « \(recherche) »")
                .font(.subheadline).foregroundStyle(DS.textSecondary)
                .multilineTextAlignment(.center)
            Spacer()
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DS.background)
    }

    @MainActor
    private func recalculerFiltres() async {
        let snapshot = devis
        let query    = recherche
        let statut   = filtreStatut
        devisFiltres = snapshot.filter { d in
            let matchStatut    = statut == nil || d.statut == statut
            let matchRecherche = query.isEmpty
                || d.numero.localizedCaseInsensitiveContains(query)
                || (d.client?.nomComplet.localizedCaseInsensitiveContains(query) ?? false)
                || d.objet.localizedCaseInsensitiveContains(query)
            return matchStatut && matchRecherche
        }
    }
}

// ══════════════════════════════════════════════════════════════════════
// MARK: - DevisActionsService
// ══════════════════════════════════════════════════════════════════════

enum DevisActionsService {

    static func dupliquer(_ original: Devis, dans context: ModelContext) {
        let annee  = Calendar.current.component(.year, from: Date())
        let desc   = FetchDescriptor<Devis>()
        let total  = (try? context.fetchCount(desc)) ?? 0
        let numero = String(format: "DEV-%d-%03d", annee, total + 1)

        let copie = Devis(
            numero: numero,
            client: original.client,
            objet:  original.objet.isEmpty ? "" : "\(original.objet) (copie)",
            notes:  original.notes,
            tauxTVAGlobal: original.tauxTVAGlobal
        )
        copie.statut = .brouillon
        context.insert(copie)

        for (idx, ligne) in original.lignesTriees.enumerated() {
            let l = LigneDevis(
                ordre:            idx,
                nomPrestation:    ligne.nomPrestation,
                descriptionTexte: ligne.descriptionTexte,
                prixUnitaire:     ligne.prixUnitaire,
                unite:            ligne.unite,
                quantite:         ligne.quantite,
                tauxTVA:          ligne.tauxTVA
            )
            context.insert(l)
            l.devis = copie
            copie.lignes.append(l)
        }
    }

    static func texteRelance(_ devis: Devis) -> String {
        let prenom    = devis.client?.prenom.isEmpty == false
            ? devis.client!.prenom
            : devis.client?.nomComplet ?? "Madame, Monsieur"
        let dateEnvoi = devis.dateCreation.formatted(date: .long, time: .omitted)
        let montant   = devis.totalTTC.euroFormat
        let artNom    = UserDefaults.standard.string(forKey: "artisan_nom")    ?? ""
        let artPren   = UserDefaults.standard.string(forKey: "artisan_prenom") ?? ""
        let signature = "\(artPren) \(artNom)".trimmingCharacters(in: .whitespaces)

        return """
        Bonjour \(prenom),

        Je me permets de revenir vers vous au sujet du devis \(devis.numero) \
        d'un montant de \(montant), transmis le \(dateEnvoi)\
        \(devis.objet.isEmpty ? "" : " pour : \(devis.objet)").

        Avez-vous eu l'occasion d'en prendre connaissance ? \
        Je reste disponible pour en discuter ou ajuster la proposition.

        Cordialement,
        \(signature.isEmpty ? "Votre artisan" : signature)
        """
    }
}

// ══════════════════════════════════════════════════════════════════════
// MARK: - Haptique
// ══════════════════════════════════════════════════════════════════════

enum Haptique {
    static func medium()  { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
    static func light()   { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    static func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
}

// ══════════════════════════════════════════════════════════════════════
// MARK: - Row visuelle
// ══════════════════════════════════════════════════════════════════════

struct DevisRowDark: View {
    let devis: Devis

    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 2)
                .fill(DS.couleur(statut: devis.statut))
                .frame(width: 3, height: 52)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(devis.numero)
                        .font(.subheadline.bold()).foregroundStyle(DS.textPrimary)
                    StatutBadge(statut: devis.statut)
                }
                Text(devis.client?.nomComplet ?? "Sans client")
                    .font(.caption).foregroundStyle(DS.textSecondary).lineLimit(1)
                if !devis.objet.isEmpty {
                    Text(devis.objet)
                        .font(.caption2).foregroundStyle(DS.textMuted).lineLimit(1)
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 4) {
                Text(devis.totalTTC.euroFormat)
                    .font(.subheadline.bold()).foregroundStyle(DS.textPrimary)
                Text(devis.dateCreation.formatted(date: .abbreviated, time: .omitted))
                    .font(.caption2).foregroundStyle(DS.textMuted)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .background(DS.surface)
        .clipShape(RoundedRectangle(cornerRadius: DS.radius))
        .overlay(RoundedRectangle(cornerRadius: DS.radius)
            .stroke(DS.border, lineWidth: DS.borderWidth))
    }
}

// ══════════════════════════════════════════════════════════════════════
// MARK: - FiltreChip
// ══════════════════════════════════════════════════════════════════════

struct FiltreChip: View {
    let label:   String
    let actif:   Bool
    var couleur: Color = DS.accent
    let action:  () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.subheadline)
                .padding(.horizontal, 14).padding(.vertical, 7)
                .background(actif ? couleur.opacity(0.2) : DS.surface)
                .foregroundStyle(actif ? couleur : DS.textSecondary)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(actif ? couleur : DS.border,
                                          lineWidth: DS.borderWidth))
        }
    }
}

typealias DevisRowView = DevisRowDark

// ══════════════════════════════════════════════════════════════════════
// MARK: - Preview
// ══════════════════════════════════════════════════════════════════════

#Preview {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(
        for: Client.self, Devis.self, LigneDevis.self, Prestation.self,
        configurations: config)
    let ctx = container.mainContext
    let client = Client(nom: "Durand", prenom: "Jean")
    ctx.insert(client)
    for (num, statut, objet) in [
        ("DEV-2025-001", StatutDevis.brouillon, "Rénovation salle de bain"),
        ("DEV-2025-002", StatutDevis.envoye,    "Pose carrelage cuisine"),
        ("DEV-2025-003", StatutDevis.accepte,   "Peinture façade"),
        ("DEV-2025-004", StatutDevis.refuse,    "Extension terrasse"),
    ] {
        let d = Devis(numero: num, client: client, objet: objet); d.statut = statut
        ctx.insert(d)
        let l = LigneDevis(ordre: 0, nomPrestation: "Prestation",
                           prixUnitaire: 120, unite: .m2, quantite: 10, tauxTVA: 10)
        ctx.insert(l); l.devis = d; d.lignes = [l]
    }
    return DevisListView().modelContainer(container)
}
