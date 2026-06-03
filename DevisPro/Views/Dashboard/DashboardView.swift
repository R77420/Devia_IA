import SwiftUI
import SwiftData

// ══════════════════════════════════════════════════════════════════════
// MARK: - DashboardView
// ══════════════════════════════════════════════════════════════════════

struct DashboardView: View {
    @Query(sort: \Devis.dateCreation, order: .reverse) private var tousDevis: [Devis]
    @Query(sort: \Client.nom)                          private var clients:   [Client]

    @AppStorage("artisan_prenom") private var prenom = ""
    @AppStorage("artisan_nom")    private var artisanNom = ""

    @State private var afficherNouveauDevis = false

    // ─── Données calculées ────────────────────────────────────────────

    private var debutMois: Date { Calendar.current.startOfMonth(for: Date()) }

    private var devisCeMois:      [Devis] { tousDevis.filter { $0.dateCreation >= debutMois } }
    private var devisEnAttente:   [Devis] { tousDevis.filter { $0.statut == .envoye } }
    private var devisAcceptesMois:[Devis] { devisCeMois.filter { $0.statut == .accepte } }
    private var caMois:           Double  { devisAcceptesMois.reduce(0) { $0 + $1.totalTTC } }
    private var cinqDerniersDevis:[Devis] { Array(tousDevis.prefix(5)) }

    private var tauxAcceptation: Int {
        let conclus = tousDevis.filter { $0.statut == .accepte || $0.statut == .refuse }
        guard !conclus.isEmpty else { return 0 }
        return Int(Double(conclus.filter { $0.statut == .accepte }.count) / Double(conclus.count) * 100)
    }

    // ─── Corps ────────────────────────────────────────────────────────

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    sectionBienvenue
                    boutonNouveauDevis
                    sectionStats
                    sectionEnAttente
                    sectionRecents
                }
                .padding()
                .padding(.bottom, 24)
            }
            .background(DS.background)
            .navigationTitle("Accueil")
            .navigationBarTitleDisplayMode(.large)
            .toolbarBackground(DS.background, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
        }
        .sheet(isPresented: $afficherNouveauDevis) {
            NouveauDevisView()
        }
    }

    // ─── Bienvenue ────────────────────────────────────────────────────

    private var sectionBienvenue: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(salut())
                .font(.subheadline)
                .foregroundStyle(DS.textSecondary)
            Text(prenom.isEmpty ? (artisanNom.isEmpty ? "Artisan" : artisanNom) : prenom)
                .font(.title.bold())
                .foregroundStyle(DS.textPrimary)
                .lineLimit(1)
            Text(Date().formatted(.dateTime.weekday(.wide).day().month(.wide)))
                .font(.subheadline)
                .foregroundStyle(DS.textSecondary)
                .textCase(.none)
        }
    }

    private func salut() -> String {
        switch Calendar.current.component(.hour, from: Date()) {
        case 5..<12:  return "Bonjour 👷"
        case 12..<18: return "Bon après-midi 👷"
        default:      return "Bonsoir 👷"
        }
    }

    // ─── Bouton nouveau devis ─────────────────────────────────────────

    private var boutonNouveauDevis: some View {
        Button { afficherNouveauDevis = true } label: {
            HStack {
                Image(systemName: "plus.circle.fill").font(.body)
                Text("Nouveau devis")
            }
            .dsPrimaryButton()
        }
    }

    // ─── Cartes statistiques ──────────────────────────────────────────

    private var sectionStats: some View {
        VStack(alignment: .leading, spacing: 12) {
            DSSectionHeader(titre: "Ce mois-ci")

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                MetricCard(icone: "doc.text.fill",
                           valeur: "\(devisCeMois.count)",
                           titre: "Devis émis",
                           couleur: DS.info)

                MetricCard(icone: "clock.badge.exclamationmark.fill",
                           valeur: "\(devisEnAttente.count)",
                           titre: "En attente",
                           couleur: devisEnAttente.isEmpty ? DS.success : DS.accent,
                           note: devisEnAttente.isEmpty ? "À jour ✓" : nil)

                MetricCard(icone: "eurosign.circle.fill",
                           valeur: caMois.euroFormatCourt,
                           titre: "CA accepté",
                           couleur: DS.success,
                           note: "\(devisAcceptesMois.count) devis")

                MetricCard(icone: "checkmark.seal.fill",
                           valeur: "\(tauxAcceptation) %",
                           titre: "Taux accep.",
                           couleur: tauxCouleur(tauxAcceptation))
            }
        }
    }

    private func tauxCouleur(_ t: Int) -> Color {
        t >= 70 ? DS.success : t >= 40 ? DS.accent : .red
    }

    // ─── En attente ───────────────────────────────────────────────────

    @ViewBuilder
    private var sectionEnAttente: some View {
        if !devisEnAttente.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                DSSectionHeader(titre: "En attente de réponse")

                ForEach(devisEnAttente.prefix(5)) { d in
                    NavigationLink(destination: DevisDetailView(devis: d)) {
                        DevisRowCard(devis: d, afficherJours: true)
                    }
                    .buttonStyle(.plain)
                }

                if devisEnAttente.count > 5 {
                    Text("+ \(devisEnAttente.count - 5) autres")
                        .font(.caption)
                        .foregroundStyle(DS.accent)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
            }
        }
    }

    // ─── Récents ──────────────────────────────────────────────────────

    @ViewBuilder
    private var sectionRecents: some View {
        if !cinqDerniersDevis.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                DSSectionHeader(titre: "Récemment créés")
                ForEach(cinqDerniersDevis) { d in
                    NavigationLink(destination: DevisDetailView(devis: d)) {
                        DevisRowCard(devis: d, afficherJours: false)
                    }
                    .buttonStyle(.plain)
                }
            }
        } else {
            EmptyDashboardState()
        }
    }
}

// ══════════════════════════════════════════════════════════════════════
// MARK: - Composants partagés
// ══════════════════════════════════════════════════════════════════════

// ─── Carte métrique ───────────────────────────────────────────────────

struct MetricCard: View {
    let icone:   String
    let valeur:  String
    let titre:   String
    let couleur: Color
    var note:    String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: icone)
                    .foregroundStyle(couleur)
                    .font(.title3)
                Spacer()
                if let n = note {
                    Text(n)
                        .font(.caption2.bold())
                        .foregroundStyle(couleur)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(couleur.opacity(0.15))
                        .clipShape(Capsule())
                }
            }
            Text(valeur)
                .font(.title2.bold())
                .foregroundStyle(DS.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(titre)
                .font(.caption)
                .foregroundStyle(DS.textSecondary)
        }
        .padding(DS.paddingCard)
        .background(DS.surface)
        .clipShape(RoundedRectangle(cornerRadius: DS.radius))
        .overlay(RoundedRectangle(cornerRadius: DS.radius).stroke(DS.border, lineWidth: DS.borderWidth))
    }
}

// ─── Row devis ────────────────────────────────────────────────────────

struct DevisRowCard: View {
    let devis:         Devis
    let afficherJours: Bool

    private var joursDepuis: Int {
        Calendar.current.dateComponents([.day], from: devis.dateCreation, to: Date()).day ?? 0
    }

    var body: some View {
        HStack(spacing: 12) {
            // Trait statut
            RoundedRectangle(cornerRadius: 2)
                .fill(DS.couleur(statut: devis.statut))
                .frame(width: 3)
                .frame(height: 48)

            VStack(alignment: .leading, spacing: 3) {
                Text(devis.numero)
                    .font(.subheadline.bold())
                    .foregroundStyle(DS.textPrimary)
                Text(devis.client?.nomComplet ?? "Sans client")
                    .font(.caption)
                    .foregroundStyle(DS.textSecondary)
                    .lineLimit(1)
                if afficherJours {
                    Text("Envoyé il y a \(joursDepuis) jour\(joursDepuis > 1 ? "s" : "")")
                        .font(.caption2)
                        .foregroundStyle(joursDepuis > 7 ? DS.accent : DS.textMuted)
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 4) {
                Text(devis.totalTTC.euroFormatCourt)
                    .font(.subheadline.bold())
                    .foregroundStyle(DS.textPrimary)
                StatutBadge(statut: devis.statut)
            }
        }
        .padding(12)
        .background(DS.surface)
        .clipShape(RoundedRectangle(cornerRadius: DS.radius))
        .overlay(RoundedRectangle(cornerRadius: DS.radius).stroke(DS.border, lineWidth: DS.borderWidth))
    }
}

// ─── Badge statut ─────────────────────────────────────────────────────

struct StatutBadge: View {
    let statut: StatutDevis

    var body: some View {
        Text(statut.rawValue)
            .font(.caption2.bold())
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(DS.fond(statut: statut))
            .foregroundStyle(DS.couleur(statut: statut))
            .clipShape(Capsule())
    }
}

// ─── SectionTitre (rétrocompat avec DashboardView précédent) ──────────

struct SectionTitre: View {
    let icone:   String
    let titre:   String
    let couleur: Color
    var body: some View {
        Label(titre, systemImage: icone).font(.headline).foregroundStyle(couleur)
    }
}

// ─── StatCard (rétrocompat) ───────────────────────────────────────────

struct StatCard: View {
    let titre: String; let valeur: String; let icone: String
    let couleur: Color; var tendance: String? = nil
    var body: some View {
        MetricCard(icone: icone, valeur: valeur, titre: titre, couleur: couleur, note: tendance)
    }
}

// ─── Empty state ──────────────────────────────────────────────────────

struct EmptyDashboardState: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "hammer.circle")
                .font(.system(size: 56))
                .foregroundStyle(DS.textMuted)
            Text("Prêt à travailler !")
                .font(.title3.bold())
                .foregroundStyle(DS.textPrimary)
            Text("Créez votre premier devis depuis l'onglet Devis.")
                .font(.subheadline)
                .foregroundStyle(DS.textSecondary)
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 32)
        .frame(maxWidth: .infinity)
    }
}

// ══════════════════════════════════════════════════════════════════════
// MARK: - Extensions partagées
// ══════════════════════════════════════════════════════════════════════

extension Double {
    /// Format monétaire complet : "1 234,56 €"
    /// Retourne "—" si la valeur n'est pas un nombre fini (NaN, ±∞)
    /// pour éviter de propager des valeurs invalides dans CoreGraphics.
    var euroFormat: String {
        guard isFinite else { return "— €" }
        let f = NumberFormatter()
        f.numberStyle = .currency; f.currencyCode = "EUR"
        f.locale = Locale(identifier: "fr_FR")
        return f.string(from: NSNumber(value: self)) ?? "\(self) €"
    }

    /// Format court : "1 234 €" — sans centimes si valeur entière
    var euroFormatCourt: String {
        guard isFinite else { return "— €" }
        let f = NumberFormatter()
        f.numberStyle = .currency; f.currencyCode = "EUR"
        f.locale = Locale(identifier: "fr_FR")
        // truncatingRemainder sur NaN retourne NaN → comparaison == 0 toujours false
        // Le guard ci-dessus protège déjà ce cas, mais on ajoute aussi isNaN explicite
        f.maximumFractionDigits = (!isNaN && truncatingRemainder(dividingBy: 1) == 0) ? 0 : 2
        return f.string(from: NSNumber(value: self)) ?? "\(self) €"
    }
}

extension Calendar {
    func startOfMonth(for date: Date) -> Date {
        let c = dateComponents([.year, .month], from: date)
        return self.date(from: c) ?? date
    }
}

// ══════════════════════════════════════════════════════════════════════
// MARK: - Preview
// ══════════════════════════════════════════════════════════════════════

#Preview {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(
        for: Client.self, Devis.self, LigneDevis.self, Prestation.self,
        configurations: config)
    let ctx = container.mainContext
    let c1 = Client(nom: "Durand", prenom: "Jean")
    let c2 = Client(nom: "Martin", prenom: "Sophie")
    ctx.insert(c1); ctx.insert(c2)
    let d1 = Devis(numero: "DEV-2025-001", client: c1, objet: "Rénovation SdB")
    d1.statut = .envoye
    d1.dateCreation = Calendar.current.date(byAdding: .day, value: -10, to: Date())!
    let d2 = Devis(numero: "DEV-2025-002", client: c2, objet: "Carrelage cuisine")
    d2.statut = .accepte
    ctx.insert(d1); ctx.insert(d2)
    let l = LigneDevis(ordre: 0, nomPrestation: "Pose carrelage",
                       prixUnitaire: 24, unite: .m2, quantite: 15, tauxTVA: 10)
    ctx.insert(l); l.devis = d2; d2.lignes = [l]
    return DashboardView().modelContainer(container)
}
