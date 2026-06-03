import SwiftUI
import SwiftData

struct DevisDetailView: View {
    @Bindable var devis: Devis
    @Environment(\.modelContext) private var modelContext

    @State private var afficherAjoutLigne  = false
    @State private var partagePayload:     PartagePayload? = nil
    @State private var erreurPDF:          String?         = nil
    @State private var generationEnCours                   = false

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // ── Bandeau de relance (si devis envoyé > 7 jours) ──
                bandeauRelance
                headerSection
                lignesSection
                totauxSection
                if !devis.notes.isEmpty { notesSection }
            }
            .padding()
            .padding(.bottom, 32)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(devis.numero)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                statutMenu
                shareButton
            }
        }
        .sheet(item: $partagePayload) { payload in
            ShareSheet(items: payload.items).ignoresSafeArea()
        }
        .sheet(isPresented: $afficherAjoutLigne) {
            AjoutLigneView(devis: devis)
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

    // ══════════════════════════════════════════════════════════════════
    // MARK: - Bandeau de relance
    // ══════════════════════════════════════════════════════════════════

    /// Renvoie le bandeau si le devis est en attente depuis plus de 7 jours
    @ViewBuilder
    private var bandeauRelance: some View {
        let jours = Calendar.current.dateComponents([.day], from: devis.dateCreation, to: Date()).day ?? 0
        if devis.statut == .envoye && jours >= 7 {
            BandeauRelance(devis: devis, joursEcoules: jours) { texteRelance in
                partagerTexteRelance(texteRelance)
            }
        }
    }

    private func partagerTexteRelance(_ texte: String) {
        partagePayload = PartagePayload(items: [texte])
    }

    // ══════════════════════════════════════════════════════════════════
    // MARK: - En-tête
    // ══════════════════════════════════════════════════════════════════

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                StatutBadge(statut: devis.statut)
                Spacer()
                Text(devis.dateCreation.formatted(date: .long, time: .omitted))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if let client = devis.client {
                Divider()
                Label(client.nomComplet, systemImage: "person")
                    .font(.subheadline.bold())
                if !client.adresseComplete.isEmpty {
                    Label(client.adresseComplete, systemImage: "mappin")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if !client.telephone.isEmpty {
                    Label(client.telephone, systemImage: "phone")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if !devis.objet.isEmpty {
                Divider()
                Text("Objet : \(devis.objet)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Divider()
            HStack {
                Label("Valable jusqu'au", systemImage: "calendar")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(devis.dateValidite.formatted(date: .long, time: .omitted))
                    .font(.caption.bold())
                    .foregroundStyle(devis.dateValidite < Date() ? .red : .primary)
            }
        }
        .padding()
        .background(.background)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // ══════════════════════════════════════════════════════════════════
    // MARK: - Lignes
    // ══════════════════════════════════════════════════════════════════

    private var lignesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Prestations")
                    .font(.headline)
                Spacer()
                Button {
                    afficherAjoutLigne = true
                } label: {
                    Label("Ajouter", systemImage: "plus.circle.fill")
                        .font(.subheadline)
                }
            }

            if devis.lignesTriees.isEmpty {
                Text("Aucune prestation — appuyez sur Ajouter")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 8)
            } else {
                ForEach(devis.lignesTriees) { ligne in
                    LigneDevisRow(ligne: ligne)
                }
            }
        }
    }

    // ══════════════════════════════════════════════════════════════════
    // MARK: - Totaux
    // ══════════════════════════════════════════════════════════════════

    private var totauxSection: some View {
        VStack(spacing: 8) {
            TotauxRow(label: "Sous-total HT", montant: devis.totalHT, gras: false)
            TotauxRow(label: "TVA",           montant: devis.totalTVA, gras: false)
            Divider()
            TotauxRow(label: "Total TTC",     montant: devis.totalTTC, gras: true)
        }
        .padding()
        .background(.background)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // ══════════════════════════════════════════════════════════════════
    // MARK: - Notes
    // ══════════════════════════════════════════════════════════════════

    private var notesSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Notes & conditions")
                .font(.headline)
            Text(devis.notes)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.background)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // ══════════════════════════════════════════════════════════════════
    // MARK: - Toolbar
    // ══════════════════════════════════════════════════════════════════

    private var statutMenu: some View {
        Menu {
            ForEach(StatutDevis.allCases, id: \.self) { s in
                Button {
                    devis.statut = s
                } label: {
                    Label(s.rawValue, systemImage: statutIcone(s))
                }
            }
        } label: {
            Image(systemName: "pencil.circle")
        }
    }

    private var shareButton: some View {
        Button {
            partagerPDF()
        } label: {
            if generationEnCours {
                ProgressView().tint(.blue)
            } else {
                Image(systemName: "square.and.arrow.up")
            }
        }
        .disabled(generationEnCours)
    }

    // ══════════════════════════════════════════════════════════════════
    // MARK: - Actions
    // ══════════════════════════════════════════════════════════════════

    private func partagerPDF() {
        generationEnCours = true
        Task { @MainActor in
            defer { generationEnCours = false }
            do {
                let url = try PDFGenerator.sauvegarderTemp(devis: devis)
                if devis.statut == .brouillon { devis.statut = .envoye }
                partagePayload = PartagePayload(items: [url])
            } catch {
                erreurPDF = error.localizedDescription
            }
        }
    }

    private func statutIcone(_ s: StatutDevis) -> String {
        switch s {
        case .brouillon: return "pencil"
        case .envoye:    return "paperplane"
        case .accepte:   return "checkmark.circle"
        case .refuse:    return "xmark.circle"
        }
    }
}

// ══════════════════════════════════════════════════════════════════════
// MARK: - Bandeau de relance
// ══════════════════════════════════════════════════════════════════════

struct BandeauRelance: View {
    let devis:          Devis
    let joursEcoules:   Int
    let onRelancer:     (String) -> Void

    @State private var afficherConfirmation = false
    @State private var messageRelance       = ""

    private var urgence: Color {
        joursEcoules >= 14 ? .red : .orange
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Ligne d'alerte
            HStack(spacing: 10) {
                Image(systemName: "clock.badge.exclamationmark.fill")
                    .foregroundStyle(urgence)
                    .font(.title3)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Pas de réponse depuis \(joursEcoules) jour\(joursEcoules > 1 ? "s" : "")")
                        .font(.subheadline.bold())
                        .foregroundStyle(urgence)
                    Text("Devis envoyé le \(devis.dateCreation.formatted(date: .abbreviated, time: .omitted))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()
            }

            // Bouton relance
            Button {
                messageRelance = texteRelancePrerempli()
                afficherConfirmation = true
            } label: {
                Label("Relancer le client", systemImage: "arrow.uturn.right.circle.fill")
                    .font(.subheadline.bold())
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(urgence)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }
        }
        .padding(14)
        .background(urgence.opacity(0.08))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(urgence.opacity(0.3), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 12))
        // Sheet de confirmation avec édition du message
        .sheet(isPresented: $afficherConfirmation) {
            RelanceMessageView(message: $messageRelance) {
                onRelancer(messageRelance)
            }
        }
    }

    /// Génère le message de relance pré-rempli
    private func texteRelancePrerempli() -> String {
        let nomClient   = devis.client?.prenom.isEmpty == false
            ? devis.client!.prenom
            : devis.client?.nomComplet ?? "Madame, Monsieur"
        let dateEnvoi   = devis.dateCreation.formatted(date: .long, time: .omitted)
        let montant     = devis.totalTTC.euroFormat

        let artisanNom  = UserDefaults.standard.string(forKey: "artisan_nom")    ?? ""
        let artisanPren = UserDefaults.standard.string(forKey: "artisan_prenom") ?? ""
        let signature   = "\(artisanPren) \(artisanNom)".trimmingCharacters(in: .whitespaces)

        return """
        Bonjour \(nomClient),

        Je me permets de revenir vers vous concernant le devis \(devis.numero) \
        d'un montant de \(montant) que je vous ai transmis le \(dateEnvoi)\
        \(devis.objet.isEmpty ? "" : " pour : \(devis.objet)").

        Restez-vous intéressé(e) par cette prestation ? Je suis disponible pour \
        en discuter et m'adapter à vos contraintes si besoin.

        Cordialement,
        \(signature.isEmpty ? "Votre artisan" : signature)
        """
    }
}

// ──────────────────────────────────────────────────────────────────────
// Vue d'édition du message de relance avant envoi

private struct RelanceMessageView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var message: String
    let onEnvoyer: () -> Void

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("Personnalisez le message avant de l'envoyer.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal)

                TextEditor(text: $message)
                    .padding(10)
                    .background(Color(.secondarySystemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .padding(.horizontal)
                    .frame(minHeight: 260)

                Spacer()

                Button {
                    onEnvoyer()
                    dismiss()
                } label: {
                    Label("Envoyer via…", systemImage: "square.and.arrow.up")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.blue)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .padding(.horizontal)
                .padding(.bottom, 8)
            }
            .padding(.top)
            .navigationTitle("Message de relance")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
            }
        }
    }
}

// ══════════════════════════════════════════════════════════════════════
// MARK: - Sous-vues réutilisables
// ══════════════════════════════════════════════════════════════════════

struct LigneDevisRow: View {
    let ligne: LigneDevis

    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                Text(ligne.nomPrestation)
                    .font(.subheadline.bold())
                Text(
                    "\(ligne.quantite.formatted(.number.precision(.fractionLength(2)))) \(ligne.unite.rawValue) × \(ligne.prixUnitaire.euroFormat)"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
                if !ligne.descriptionTexte.isEmpty {
                    Text(ligne.descriptionTexte)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .lineLimit(2)
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(ligne.totalHT.euroFormat)
                    .font(.subheadline.bold())
                Text("TVA \(Int(ligne.tauxTVA))%")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(12)
        .background(.background)
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}

struct TotauxRow: View {
    let label:   String
    let montant: Double
    let gras:    Bool

    var body: some View {
        HStack {
            Text(label)
                .font(gras ? .subheadline.bold() : .subheadline)
            Spacer()
            Text(montant.euroFormat)
                .font(gras ? .subheadline.bold() : .subheadline)
        }
    }
}

// ══════════════════════════════════════════════════════════════════════
// MARK: - Preview
// ══════════════════════════════════════════════════════════════════════

#Preview("Avec bandeau relance") {
    let config    = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(
        for: Client.self, Devis.self, LigneDevis.self, Prestation.self,
        configurations: config
    )
    let ctx = container.mainContext
    let client = Client(nom: "Durand", prenom: "Jean", telephone: "06 12 34 56 78")
    ctx.insert(client)

    let devis = Devis(numero: "DEV-2025-001", client: client, objet: "Rénovation salle de bain")
    devis.statut = .envoye
    // Simuler un envoi il y a 10 jours
    devis.dateCreation = Calendar.current.date(byAdding: .day, value: -10, to: Date()) ?? Date()
    ctx.insert(devis)

    let l1 = LigneDevis(ordre: 0, nomPrestation: "Pose carrelage sol",
                        prixUnitaire: 24, unite: .m2, quantite: 12, tauxTVA: 10)
    let l2 = LigneDevis(ordre: 1, nomPrestation: "Fourniture carrelage",
                        prixUnitaire: 35, unite: .m2, quantite: 12, tauxTVA: 20)
    ctx.insert(l1); ctx.insert(l2)
    l1.devis = devis; l2.devis = devis
    devis.lignes = [l1, l2]

    return NavigationStack {
        DevisDetailView(devis: devis)
    }
    .modelContainer(container)
}

#Preview("Standard") {
    let config    = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(
        for: Client.self, Devis.self, LigneDevis.self, Prestation.self,
        configurations: config
    )
    let ctx = container.mainContext
    let client = Client(nom: "Martin", prenom: "Sophie")
    ctx.insert(client)
    let devis = Devis(numero: "DEV-2025-002", client: client, objet: "Peinture façade",
                      notes: "Acompte 30 % à la commande.")
    devis.statut = .accepte
    ctx.insert(devis)
    let l1 = LigneDevis(ordre: 0, nomPrestation: "Peinture façade",
                        prixUnitaire: 18, unite: .m2, quantite: 80, tauxTVA: 10)
    ctx.insert(l1); l1.devis = devis; devis.lignes = [l1]

    return NavigationStack { DevisDetailView(devis: devis) }
        .modelContainer(container)
}
