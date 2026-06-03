import SwiftUI
import SwiftData

// ══════════════════════════════════════════════════════════════════════
// MARK: - Étapes du wizard
// ══════════════════════════════════════════════════════════════════════

enum EtapeDevis: Int, CaseIterable {
    case client = 0
    case lignes = 1
    case recap  = 2

    var titre: String {
        switch self {
        case .client: return "Client"
        case .lignes: return "Prestations"
        case .recap:  return "Récapitulatif"
        }
    }

    var libelle: String {
        switch self {
        case .client: return "Client"
        case .lignes: return "Lignes"
        case .recap:  return "Validation"
        }
    }

    var icone: String {
        switch self {
        case .client: return "person.circle"
        case .lignes: return "list.bullet.rectangle"
        case .recap:  return "checkmark.seal"
        }
    }
}

// ══════════════════════════════════════════════════════════════════════
// MARK: - Conteneur principal
// ══════════════════════════════════════════════════════════════════════

struct NouveauDevisView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    // Brouillon 100 % en mémoire — SwiftData n'est touché qu'à la validation
    @State private var brouillon = BrouillonDevis()
    @State private var etape: EtapeDevis = .client
    @State private var avanceVersLaDroite = true

    // Partage PDF
    @State private var partagePayload:    PartagePayload? = nil
    @State private var erreurPDF:         String?         = nil
    @State private var generationEnCours                  = false

    // Confirmation annulation si brouillon non vide
    @State private var confirmerAnnulation = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // ── Indicateur d'étapes ─────────────────────────────
                StepIndicator(etapeActuelle: etape)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 14)
                    .background(DS.surface)
                Divider().background(DS.border)

                // ── Corps — transition directionnelle ────────────────
                ZStack {
                    if etape == .client {
                        Etape1ClientView(brouillon: $brouillon, onSuivant: avancer)
                            .transition(transitionEntree)
                    }
                    if etape == .lignes {
                        Etape2LignesView(brouillon: $brouillon,
                                         onPrecedent: reculer,
                                         onSuivant: avancer)
                            .transition(transitionEntree)
                    }
                    if etape == .recap {
                        Etape3RecapView(
                            brouillon: $brouillon,
                            generationEnCours: generationEnCours,
                            onPrecedent: reculer,
                            onBrouillon: { sauvegarder(partager: false) },
                            onPartager:  { sauvegarder(partager: true)  }
                        )
                        .transition(transitionEntree)
                    }
                }
                .animation(.easeInOut(duration: 0.28), value: etape)
            }
            .background(DS.background)
            .navigationTitle(etape.titre)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(DS.background, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") {
                        if brouillon.client != nil || !brouillon.lignes.isEmpty {
                            confirmerAnnulation = true
                        } else {
                            dismiss()
                        }
                    }
                }
            }
            // ── Sheets & alertes ────────────────────────────────────
            .sheet(item: $partagePayload) { payload in
                ShareSheet(items: payload.items).ignoresSafeArea()
            }
            .alert("Abandonner le devis ?", isPresented: $confirmerAnnulation) {
                Button("Continuer la saisie", role: .cancel) {}
                Button("Abandonner", role: .destructive) { dismiss() }
            } message: {
                Text("Les informations saisies seront perdues.")
            }
            .alert("Erreur PDF", isPresented: .init(
                get: { erreurPDF != nil },
                set: { if !$0 { erreurPDF = nil } }
            )) {
                Button("OK", role: .cancel) { erreurPDF = nil }
            } message: {
                Text(erreurPDF ?? "")
            }
        }
    }

    // ─── Transitions ──────────────────────────────────────────────────

    private var transitionEntree: AnyTransition {
        .asymmetric(
            insertion: .move(edge: avanceVersLaDroite ? .trailing : .leading)
                       .combined(with: .opacity),
            removal:   .move(edge: avanceVersLaDroite ? .leading  : .trailing)
                       .combined(with: .opacity)
        )
    }

    // ─── Navigation ───────────────────────────────────────────────────

    private func avancer() {
        guard let suivante = EtapeDevis(rawValue: etape.rawValue + 1) else { return }
        avanceVersLaDroite = true
        withAnimation(.easeInOut(duration: 0.28)) { etape = suivante }
    }

    private func reculer() {
        guard let precedente = EtapeDevis(rawValue: etape.rawValue - 1) else { return }
        avanceVersLaDroite = false
        withAnimation(.easeInOut(duration: 0.28)) { etape = precedente }
    }

    // ─── Validation finale ────────────────────────────────────────────

    private func sauvegarder(partager: Bool) {
        generationEnCours = partager

        // 1. Générer le numéro
        let annee  = Calendar.current.component(.year, from: Date())
        let desc   = FetchDescriptor<Devis>()
        let total  = (try? modelContext.fetchCount(desc)) ?? 0
        let numero = String(format: "DEV-%d-%03d", annee, total + 1)

        // 2. Créer et insérer le Devis
        let devis = Devis(
            numero: numero,
            client: brouillon.client,
            objet:  brouillon.objet,
            notes:  brouillon.notes,
            tauxTVAGlobal: brouillon.tauxTVA
        )
        devis.dateValidite = brouillon.dateValidite
        modelContext.insert(devis)

        // 3. Insérer les lignes
        for (index, temp) in brouillon.lignes.enumerated() {
            let ligne = LigneDevis(
                ordre: index,
                nomPrestation: temp.nom,
                descriptionTexte: temp.description,
                prixUnitaire: temp.prixUnitaire,
                unite: temp.unite,
                quantite: temp.quantite,
                tauxTVA: temp.tauxTVA
            )
            modelContext.insert(ligne)
            ligne.devis = devis
            devis.lignes.append(ligne)
        }

        // 4. Partage PDF si demandé
        if partager {
            Task { @MainActor in
                defer { generationEnCours = false }
                do {
                    let url = try PDFGenerator.sauvegarderTemp(devis: devis)
                    devis.statut = .envoye
                    partagePayload = PartagePayload(items: [url])
                } catch {
                    erreurPDF = error.localizedDescription
                }
            }
        } else {
            generationEnCours = false
            dismiss()
        }
    }
}

// ══════════════════════════════════════════════════════════════════════
// MARK: - Indicateur d'étapes
// ══════════════════════════════════════════════════════════════════════

private struct StepIndicator: View {
    let etapeActuelle: EtapeDevis

    var body: some View {
        HStack(spacing: 0) {
            ForEach(EtapeDevis.allCases, id: \.self) { etape in
                // Pastille + libellé
                VStack(spacing: 4) {
                    ZStack {
                        Circle()
                            .fill(couleurFond(etape))
                            .frame(width: 32, height: 32)
                        if etape.rawValue < etapeActuelle.rawValue {
                            Image(systemName: "checkmark")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(.white)
                        } else {
                            Text("\(etape.rawValue + 1)")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(etape == etapeActuelle ? .white : DS.textMuted)
                        }
                    }
                    Text(etape.libelle)
                        .font(.caption2)
                        .fontWeight(etape == etapeActuelle ? .semibold : .regular)
                        .foregroundStyle(etape == etapeActuelle ? DS.textPrimary : DS.textSecondary)
                }
                .frame(maxWidth: .infinity)

                if etape != EtapeDevis.allCases.last {
                    Rectangle()
                        .fill(etape.rawValue < etapeActuelle.rawValue ? DS.accent : DS.border)
                        .frame(height: 2)
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, 20)
                }
            }
        }
    }

    private func couleurFond(_ etape: EtapeDevis) -> Color {
        if etape == etapeActuelle                  { return DS.accent }
        if etape.rawValue < etapeActuelle.rawValue { return DS.accent.opacity(0.6) }
        return DS.surface2
    }
}

// ══════════════════════════════════════════════════════════════════════
// MARK: - Étape 1 : Sélection client
// ══════════════════════════════════════════════════════════════════════

private struct Etape1ClientView: View {
    @Binding var brouillon: BrouillonDevis
    let onSuivant: () -> Void

    @Query(sort: \Client.nom) private var clients: [Client]
    @State private var recherche       = ""
    @State private var afficherCreation = false

    private var clientsFiltres: [Client] {
        guard !recherche.isEmpty else { return clients }
        return clients.filter {
            $0.nomComplet.localizedCaseInsensitiveContains(recherche) ||
            $0.ville.localizedCaseInsensitiveContains(recherche)
        }
    }

    var body: some View {
        List {
            // Bouton créer nouveau client
            Section {
                Button {
                    afficherCreation = true
                } label: {
                    Label("Nouveau client", systemImage: "person.badge.plus")
                        .foregroundStyle(.blue)
                        .font(.subheadline.bold())
                }
            }

            // Liste clients existants
            Section(clients.isEmpty ? "" : "Clients récents") {
                if clientsFiltres.isEmpty && !recherche.isEmpty {
                    Text("Aucun résultat pour « \(recherche) »")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else if clients.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "person.slash")
                            .font(.largeTitle)
                            .foregroundStyle(.tertiary)
                        Text("Aucun client enregistré")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                } else {
                    ForEach(clientsFiltres) { client in
                        ClientSelectRow(
                            client: client,
                            selectionne: brouillon.client?.id == client.id
                        ) {
                            brouillon.client = client
                            onSuivant()
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .searchable(text: $recherche, prompt: "Nom, ville…")
        .scrollDismissesKeyboard(.interactively)
        .sheet(isPresented: $afficherCreation) {
            ClientFormView(client: nil)
        }
    }
}

private struct ClientSelectRow: View {
    let client: Prestation? = nil   // juste pour éviter les ambiguïtés de nom
    let _client: Client
    let selectionne: Bool
    let onTap: () -> Void

    init(client: Client, selectionne: Bool, onTap: @escaping () -> Void) {
        self._client = client
        self.selectionne = selectionne
        self.onTap = onTap
    }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 14) {
                // Avatar initiale
                Circle()
                    .fill(selectionne ? DS.accent : DS.accentSoft)
                    .frame(width: 42, height: 42)
                    .overlay {
                        Text(_client.nom.prefix(1).uppercased())
                            .font(.headline)
                            .foregroundStyle(selectionne ? .white : DS.accent)
                    }

                VStack(alignment: .leading, spacing: 3) {
                    Text(_client.nomComplet)
                        .font(.subheadline.bold())
                        .foregroundStyle(DS.textPrimary)
                    if !_client.ville.isEmpty {
                        Text(_client.ville)
                            .font(.caption)
                            .foregroundStyle(DS.textSecondary)
                    }
                    if !_client.telephone.isEmpty {
                        Text(_client.telephone)
                            .font(.caption)
                            .foregroundStyle(DS.textSecondary)
                    }
                }

                Spacer()

                if selectionne {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(DS.accent)
                        .font(.title3)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// ══════════════════════════════════════════════════════════════════════
// MARK: - Étape 2 : Lignes de devis
// ══════════════════════════════════════════════════════════════════════

private struct Etape2LignesView: View {
    @Binding var brouillon: BrouillonDevis
    let onPrecedent: () -> Void
    let onSuivant:   () -> Void

    @State private var afficherCatalogue  = false
    @State private var afficherLigneLibre = false
    @State private var ligneAEditer: LigneDevisTemp? = nil
    @State private var modeEdition: EditMode          = .inactive

    private var tauxTVADefaut: Double {
        UserDefaults.standard.double(forKey: "artisan_tva_defaut").nonZero ?? 20
    }

    var body: some View {
        VStack(spacing: 0) {
            // ── Liste des lignes ─────────────────────────────────────
            List {
                // En-tête chantier
                Section("Chantier") {
                    TextField("Ex : Rénovation salle de bain", text: $brouillon.objet)
                }

                // Lignes existantes
                Section {
                    ForEach($brouillon.lignes) { $ligne in
                        LigneTempRow(ligne: $ligne)
                            // .id stable = SwiftUI ne recrée pas le TextField
                            // quand le tableau change → élimine RTIInputSystemClient sessionID error
                            .id(ligne.id)
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    supprimer(ligne: ligne)
                                } label: {
                                    Label("Supprimer", systemImage: "trash")
                                }
                            }
                            .swipeActions(edge: .leading) {
                                Button {
                                    ligneAEditer = ligne
                                } label: {
                                    Label("Modifier", systemImage: "pencil")
                                }
                                .tint(DS.accent)
                            }
                    }
                    .onMove { from, to in
                        brouillon.lignes.move(fromOffsets: from, toOffset: to)
                        // Recalcule l'ordre
                        for (i, _) in brouillon.lignes.enumerated() {
                            brouillon.lignes[i].id = brouillon.lignes[i].id // force refresh
                        }
                    }
                } header: {
                    HStack {
                        Text("Prestations (\(brouillon.lignes.count))")
                        Spacer()
                        if !brouillon.lignes.isEmpty {
                            Button(modeEdition == .active ? "Terminé" : "Réorganiser") {
                                withAnimation {
                                    modeEdition = modeEdition == .active ? .inactive : .active
                                }
                            }
                            .font(.caption)
                            .foregroundStyle(.blue)
                        }
                    }
                }

                // Boutons d'ajout
                Section {
                    Button {
                        afficherCatalogue = true
                    } label: {
                        Label("Depuis le catalogue", systemImage: "list.bullet.rectangle.fill")
                            .foregroundStyle(.blue)
                    }
                    Button {
                        ligneAEditer = nil
                        afficherLigneLibre = true
                    } label: {
                        Label("Ligne libre", systemImage: "square.and.pencil")
                            .foregroundStyle(.blue)
                    }
                }

                // Mini-total en bas de liste
                if !brouillon.lignes.isEmpty {
                    Section {
                        HStack {
                            Text("Sous-total HT")
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(brouillon.totalHT.euroFormat)
                                .font(.subheadline.bold())
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .environment(\.editMode, $modeEdition)
            .scrollDismissesKeyboard(.interactively)
            .animation(.easeInOut, value: brouillon.lignes.count)

            // ── Barre de navigation bas ──────────────────────────────
            BarreNavigationBas(
                labelPrecedent: "← Client",
                labelSuivant:   "Récapitulatif →",
                peutAvancer: !brouillon.lignes.isEmpty,
                onPrecedent: onPrecedent,
                onSuivant:   onSuivant
            )
        }
        .sheet(isPresented: $afficherCatalogue) {
            CatalogueMultiSelectView(lignes: $brouillon.lignes, tauxTVADefaut: tauxTVADefaut)
        }
        .sheet(isPresented: $afficherLigneLibre) {
            LigneLibreFormView(
                lignes: $brouillon.lignes,
                tauxTVADefaut: tauxTVADefaut,
                ligneExistante: nil
            )
        }
        .sheet(item: $ligneAEditer) { ligne in
            LigneLibreFormView(
                lignes: $brouillon.lignes,
                tauxTVADefaut: tauxTVADefaut,
                ligneExistante: ligne
            )
        }
    }

    private func supprimer(ligne: LigneDevisTemp) {
        brouillon.lignes.removeAll { $0.id == ligne.id }
    }
}

// Cellule d'une ligne dans l'étape 2
private struct LigneTempRow: View {
    @Binding var ligne: LigneDevisTemp

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(ligne.nom)
                    .font(.subheadline.bold())
                    .lineLimit(1)
                Text("\(ligne.prixUnitaire.euroFormat) / \(ligne.unite.rawValue)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            // Quantité inline — grand tap target pour les doigts d'artisan
            HStack(spacing: 2) {
                Button {
                    if ligne.quantite > 0.5 {
                        ligne.quantite = max(0.5, ligne.quantite - stepFor(ligne.unite))
                    }
                } label: {
                    Image(systemName: "minus.circle.fill")
                        .foregroundStyle(ligne.quantite <= 0.5 ? Color.secondary : Color.blue)
                }
                .buttonStyle(.plain)

                Text(ligne.quantite.formatted(.number.precision(.fractionLength(2))))
                    .font(.subheadline.bold())
                    .frame(minWidth: 32)
                    .multilineTextAlignment(.center)

                Button {
                    ligne.quantite += stepFor(ligne.unite)
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .foregroundStyle(.blue)
                }
                .buttonStyle(.plain)
            }

            Text(ligne.totalHT.euroFormat)
                .font(.subheadline.bold())
                .frame(minWidth: 60, alignment: .trailing)
        }
        .padding(.vertical, 4)
    }

    private func stepFor(_ unite: UnitePrestation) -> Double {
        switch unite {
        case .m2, .ml: return 0.5
        default:       return 1.0
        }
    }
}

// ══════════════════════════════════════════════════════════════════════
// MARK: - Étape 3 : Récapitulatif
// ══════════════════════════════════════════════════════════════════════

private struct Etape3RecapView: View {
    @Binding var brouillon: BrouillonDevis
    let generationEnCours: Bool
    let onPrecedent: () -> Void
    let onBrouillon: () -> Void
    let onPartager:  () -> Void

    private let tauxTVAOptions: [Double] = [0, 10, 20]

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // ── Résumé ───────────────────────────────────────────
                recapClient
                recapLignes
                recapTotaux
                recapOptions
                recapNotes

                // ── Boutons d'action ─────────────────────────────────
                VStack(spacing: 12) {
                    // Primaire : Enregistrer et partager
                    Button(action: onPartager) {
                        HStack {
                            if generationEnCours {
                                ProgressView().tint(.white)
                            } else {
                                Image(systemName: "square.and.arrow.up")
                            }
                            Text("Enregistrer et partager")
                                .fontWeight(.semibold)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(brouillon.estValide ? DS.accent : DS.textMuted)
                        .foregroundStyle(DS.textPrimary)
                        .clipShape(RoundedRectangle(cornerRadius: DS.radius))
                    }
                    .disabled(!brouillon.estValide || generationEnCours)

                    // Secondaire : Enregistrer en brouillon
                    Button(action: onBrouillon) {
                        Text("Enregistrer en brouillon")
                            .dsSecondaryButton()
                    }
                    .disabled(!brouillon.estValide || generationEnCours)
                }
                .padding(.top, 4)

                // Message validation
                if !brouillon.estValide {
                    Label(
                        brouillon.client == nil
                            ? "Sélectionnez un client à l'étape 1"
                            : "Ajoutez au moins une prestation à l'étape 2",
                        systemImage: "exclamationmark.triangle"
                    )
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .padding(.horizontal)
                }
            }
            .padding()
            .padding(.bottom, 32)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            BarreNavigationBas(
                labelPrecedent: "← Prestations",
                labelSuivant:   nil,
                peutAvancer: false,
                onPrecedent: onPrecedent,
                onSuivant: {}
            )
        }
    }

    // ─── Blocs résumé ─────────────────────────────────────────────────

    private var recapClient: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Client", systemImage: "person.circle.fill")
                .font(.headline)
                .foregroundStyle(DS.accent)

            if let c = brouillon.client {
                HStack(spacing: 12) {
                    Circle()
                        .fill(DS.accentSoft)
                        .frame(width: 44, height: 44)
                        .overlay {
                            Text(c.nom.prefix(1).uppercased())
                                .font(.headline).foregroundStyle(DS.accent)
                        }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(c.nomComplet).font(.subheadline.bold()).foregroundStyle(DS.textPrimary)
                        if !c.adresseComplete.isEmpty {
                            Text(c.adresseComplete).font(.caption).foregroundStyle(DS.textSecondary)
                        }
                        if !c.telephone.isEmpty {
                            Text(c.telephone).font(.caption).foregroundStyle(DS.textSecondary)
                        }
                    }
                }
            }
        }
        .carteStyle()
    }

    private var recapLignes: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("\(brouillon.lignes.count) prestation\(brouillon.lignes.count > 1 ? "s" : "")",
                  systemImage: "list.bullet.rectangle.fill")
                .font(.headline)
                .foregroundStyle(DS.accent)

            ForEach(brouillon.lignes) { l in
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(l.nom).font(.subheadline).lineLimit(1)
                        Text("\(l.quantite.formatted(.number.precision(.fractionLength(2)))) \(l.unite.rawValue) × \(l.prixUnitaire.euroFormat)")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(l.totalHT.euroFormat)
                        .font(.subheadline.bold())
                }
                Divider()
            }
        }
        .carteStyle()
    }

    private var recapTotaux: some View {
        VStack(spacing: 10) {
            // Picker TVA global
            HStack {
                Text("TVA applicable")
                    .font(.subheadline)
                Spacer()
                Picker("TVA", selection: $brouillon.tauxTVA) {
                    Text("0 %").tag(0.0)
                    Text("10 %").tag(10.0)
                    Text("20 %").tag(20.0)
                }
                .pickerStyle(.segmented)
                .frame(width: 180)
            }

            Divider()

            RecapLigneTotaux(label: "Sous-total HT", valeur: brouillon.totalHT.euroFormat, gras: false)
            RecapLigneTotaux(
                label: "TVA (\(Int(brouillon.tauxTVA)) %)",
                valeur: brouillon.totalTVA.euroFormat,
                gras: false
            )
            Divider()
            RecapLigneTotaux(label: "Total TTC", valeur: brouillon.totalTTC.euroFormat, gras: true)
        }
        .carteStyle()
        .onChange(of: brouillon.tauxTVA) { _, nouvTaux in
            // Applique le taux global à toutes les lignes
            for i in brouillon.lignes.indices {
                brouillon.lignes[i].tauxTVA = nouvTaux
            }
        }
    }

    private var recapOptions: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Validité du devis", systemImage: "calendar.badge.clock")
                .font(.headline).foregroundStyle(.blue)

            DatePicker(
                "Valable jusqu'au",
                selection: $brouillon.dateValidite,
                in: Date()...,
                displayedComponents: .date
            )
            .datePickerStyle(.compact)
        }
        .carteStyle()
    }

    private var recapNotes: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Notes & conditions", systemImage: "text.alignleft")
                .font(.headline).foregroundStyle(.blue)

            TextField(
                "Ex : Acompte 30 % à la commande, solde à réception…",
                text: $brouillon.notes,
                axis: .vertical
            )
            .lineLimit(3...8)
            .font(.subheadline)
        }
        .carteStyle()
    }
}

private struct RecapLigneTotaux: View {
    let label:  String
    let valeur: String
    let gras:   Bool

    var body: some View {
        HStack {
            Text(label).font(gras ? .subheadline.bold() : .subheadline)
            Spacer()
            Text(valeur).font(gras ? .subheadline.bold() : .subheadline)
        }
    }
}

// ══════════════════════════════════════════════════════════════════════
// MARK: - Composants partagés intra-fichier
// ══════════════════════════════════════════════════════════════════════

/// Barre Précédent / Suivant en bas de chaque étape
private struct BarreNavigationBas: View {
    let labelPrecedent: String
    let labelSuivant:   String?     // nil = bouton caché
    let peutAvancer:    Bool
    let onPrecedent:    () -> Void
    let onSuivant:      () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onPrecedent) {
                Text(labelPrecedent)
                    .dsSecondaryButton()
            }

            if let labelS = labelSuivant {
                Button(action: onSuivant) {
                    Text(labelS)
                        .dsPrimaryButton(disabled: !peutAvancer)
                }
                .disabled(!peutAvancer)
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 12)
        .background(DS.background)
    }
}

// MARK: - Modificateur carte

extension View {
    fileprivate func carteStyle() -> some View {
        self
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(DS.surface)
            .clipShape(RoundedRectangle(cornerRadius: DS.radius))
            .overlay(RoundedRectangle(cornerRadius: DS.radius).stroke(DS.border, lineWidth: DS.borderWidth))
    }
}

// MARK: - Extension Double helpers

private extension Double {
    /// Retourne nil si la valeur est zéro (pour éviter les taux TVA à 0 par défaut de UserDefaults)
    var nonZero: Double? { self == 0 ? nil : self }
}

// ══════════════════════════════════════════════════════════════════════
// MARK: - Previews
// ══════════════════════════════════════════════════════════════════════

#Preview("Wizard complet") {
    let config    = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(
        for: Client.self, Devis.self, LigneDevis.self, Prestation.self,
        configurations: config
    )
    // Données de preview
    let ctx = container.mainContext
    let c1 = Client(nom: "Durand",   prenom: "Jean",    telephone: "06 12 34 56 78", ville: "Lyon")
    let c2 = Client(nom: "Martin",   prenom: "Sophie",  telephone: "07 98 76 54 32", ville: "Paris")
    ctx.insert(c1); ctx.insert(c2)

    let p1 = Prestation(nom: "Pose carrelage sol",   prixUnitaire: 24, unite: .m2,      categorie: .carrelage)
    let p2 = Prestation(nom: "Fourniture faïence",   prixUnitaire: 45, unite: .m2,      categorie: .carrelage)
    let p3 = Prestation(nom: "Dépose ancienne pose", prixUnitaire: 12, unite: .m2,      categorie: .maconnerie)
    let p4 = Prestation(nom: "Joint époxy",          prixUnitaire: 85, unite: .forfait, categorie: .carrelage)
    ctx.insert(p1); ctx.insert(p2); ctx.insert(p3); ctx.insert(p4)

    return NouveauDevisView()
        .modelContainer(container)
}

#Preview("Étape indicateur") {
    VStack(spacing: 24) {
        ForEach(EtapeDevis.allCases, id: \.self) { e in
            StepIndicator(etapeActuelle: e).padding(.horizontal)
        }
    }
}
