import SwiftUI
import PhotosUI
import SwiftData

// ══════════════════════════════════════════════════════════════════════
// MARK: - SettingsView
// ══════════════════════════════════════════════════════════════════════

struct SettingsView: View {
    var body: some View {
        NavigationStack {
            Form {
                ProfilSection()
                LogoSection()
                DevisSection()
                PDFSection()
                VersionSection()
            }
            .navigationTitle("Paramètres")
            .scrollDismissesKeyboard(.interactively)
        }
    }
}

// ══════════════════════════════════════════════════════════════════════
// MARK: - Section Profil
// ══════════════════════════════════════════════════════════════════════

private struct ProfilSection: View {
    @AppStorage("artisan_nom")              private var nom = ""
    @AppStorage("artisan_prenom")           private var prenom = ""
    @AppStorage("artisan_nom_commercial")   private var nomCommercial = ""
    @AppStorage("artisan_siret")            private var siret = ""
    @AppStorage("artisan_tva_intra")        private var tvaIntra = ""
    @AppStorage("artisan_telephone")        private var telephone = ""
    @AppStorage("artisan_email")            private var email = ""
    @AppStorage("artisan_rue")              private var rue = ""
    @AppStorage("artisan_code_postal")      private var codePostal = ""
    @AppStorage("artisan_ville")            private var ville = ""

    // Validation SIRET : 14 chiffres
    private var siretValide: Bool {
        let chiffres = siret.filter { $0.isNumber }
        return chiffres.count == 14
    }
    private var siretVide: Bool { siret.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        Section {
            TextField("Nom *", text: $nom)
            TextField("Prénom", text: $prenom)
            TextField("Nom commercial / Raison sociale", text: $nomCommercial)
        } header: {
            Text("Mon profil")
        }

        Section {
            // SIRET avec validation inline
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    TextField("14 chiffres", text: $siret)
                        .keyboardType(.numberPad)
                        .onChange(of: siret) { _, v in
                            // Limite à 14 chiffres
                            siret = String(v.filter { $0.isNumber }.prefix(14))
                        }
                    if !siretVide {
                        Image(systemName: siretValide ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .foregroundStyle(siretValide ? .green : .red)
                    }
                }
                if !siretVide && !siretValide {
                    Text("Le SIRET doit contenir 14 chiffres (\(siret.count)/14)")
                        .font(.caption2)
                        .foregroundStyle(.red)
                }
            }
            .padding(.vertical, 2)

            TextField("N° TVA intracommunautaire (optionnel)", text: $tvaIntra)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.characters)
        } header: {
            Text("Identification")
        }

        Section("Contact") {
            HStack {
                Image(systemName: "phone").foregroundStyle(.secondary)
                TextField("Téléphone", text: $telephone)
                    .keyboardType(.phonePad)
            }
            HStack {
                Image(systemName: "envelope").foregroundStyle(.secondary)
                TextField("Email", text: $email)
                    .keyboardType(.emailAddress)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
            }
        }

        Section("Adresse") {
            TextField("Rue, n°", text: $rue)
            HStack(spacing: 10) {
                TextField("Code postal", text: $codePostal)
                    .keyboardType(.numberPad)
                    .frame(maxWidth: 110)
                    .onChange(of: codePostal) { _, v in
                        codePostal = String(v.filter { $0.isNumber }.prefix(5))
                    }
                TextField("Ville", text: $ville)
            }
        }
    }
}

// ══════════════════════════════════════════════════════════════════════
// MARK: - Section Logo
// ══════════════════════════════════════════════════════════════════════

private struct LogoSection: View {
    @State private var photoItem:      PhotosPickerItem? = nil
    @State private var logoUIImage:    UIImage?          = nil
    @State private var afficherPreview                   = false

    private let logoKey = "artisan_logo"

    var body: some View {
        Section {
            // Aperçu logo actuel
            HStack(spacing: 16) {
                logoActuelView
                    .frame(width: 72, height: 72)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(Color(.separator), lineWidth: 0.5)
                    )

                VStack(alignment: .leading, spacing: 8) {
                    PhotosPicker(selection: $photoItem,
                                 matching: .images,
                                 photoLibrary: .shared()) {
                        Label("Choisir depuis la galerie", systemImage: "photo.badge.plus")
                            .font(.subheadline)
                            .foregroundStyle(.blue)
                    }

                    if logoUIImage != nil || UserDefaults.standard.data(forKey: logoKey) != nil {
                        Button(role: .destructive) {
                            supprimerLogo()
                        } label: {
                            Label("Supprimer le logo", systemImage: "trash")
                                .font(.subheadline)
                        }
                    }
                }
            }
            .padding(.vertical, 4)

            // Préview simulée rendu PDF
            Button {
                afficherPreview = true
            } label: {
                HStack {
                    Image(systemName: "doc.richtext")
                        .foregroundStyle(.blue)
                    Text("Aperçu rendu PDF")
                        .foregroundStyle(.blue)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
            .buttonStyle(.plain)
        } header: {
            Text("Logo")
        } footer: {
            Text("Format recommandé : PNG carré, fond transparent, min. 200×200 px.")
                .font(.caption)
        }
        .onChange(of: photoItem) { _, item in
            Task { await chargerPhoto(item) }
        }
        .sheet(isPresented: $afficherPreview) {
            LogoPDFPreviewView()
        }
        .onAppear { chargerLogoExistant() }
    }

    // ─── Vues ─────────────────────────────────────────────────────────

    @ViewBuilder
    private var logoActuelView: some View {
        if let img = logoUIImage {
            Image(uiImage: img)
                .resizable()
                .scaledToFit()
        } else {
            RoundedRectangle(cornerRadius: 10)
                .fill(Color(.tertiarySystemFill))
                .overlay {
                    VStack(spacing: 4) {
                        Image(systemName: "photo")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                        Text("Aucun logo")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
        }
    }

    // ─── Logique ──────────────────────────────────────────────────────

    private func chargerLogoExistant() {
        if let data = UserDefaults.standard.data(forKey: logoKey) {
            logoUIImage = UIImage(data: data)
        }
    }

    private func chargerPhoto(_ item: PhotosPickerItem?) async {
        guard let item else { return }
        if let data = try? await item.loadTransferable(type: Data.self),
           let img  = UIImage(data: data) {
            // Redimensionne à max 512px pour UserDefaults léger
            let redim = img.redimensionner(maxCote: 512)
            if let jpeg = redim.jpegData(compressionQuality: 0.85) {
                UserDefaults.standard.set(jpeg, forKey: logoKey)
                logoUIImage = redim
            }
        }
    }

    private func supprimerLogo() {
        UserDefaults.standard.removeObject(forKey: logoKey)
        logoUIImage = nil
        photoItem   = nil
    }
}

// ══════════════════════════════════════════════════════════════════════
// MARK: - Préview logo dans PDF simulé
// ══════════════════════════════════════════════════════════════════════

private struct LogoPDFPreviewView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("artisan_nom")    private var nom    = ""
    @AppStorage("artisan_prenom") private var prenom = ""
    @AppStorage("artisan_siret")  private var siret  = ""

    private var logoImage: UIImage? {
        guard let d = UserDefaults.standard.data(forKey: "artisan_logo") else { return nil }
        return UIImage(data: d)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Text("Aperçu en-tête PDF")
                        .font(.headline)
                        .padding(.top)

                    // Simulation A6 de l'en-tête
                    VStack(spacing: 0) {
                        HStack(alignment: .top, spacing: 12) {
                            // Logo / placeholder
                            Group {
                                if let img = logoImage {
                                    Image(uiImage: img)
                                        .resizable()
                                        .scaledToFit()
                                } else {
                                    RoundedRectangle(cornerRadius: 6)
                                        .fill(Color.blue.opacity(0.15))
                                        .overlay {
                                            Text(nom.prefix(1).uppercased())
                                                .font(.title2.bold())
                                                .foregroundStyle(.blue)
                                        }
                                }
                            }
                            .frame(width: 56, height: 56)
                            .clipShape(RoundedRectangle(cornerRadius: 6))

                            VStack(alignment: .leading, spacing: 3) {
                                Text("\(prenom) \(nom)".trimmingCharacters(in: .whitespaces))
                                    .font(.headline)
                                if !siret.isEmpty {
                                    Text("SIRET : \(siret)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }

                            Spacer()

                            VStack(alignment: .trailing, spacing: 2) {
                                Text("DEVIS")
                                    .font(.headline.bold())
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(Color.blue)
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                                Text("DEV-2025-001")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding()

                        Divider().padding(.horizontal)

                        // Ligne grise simulant le contenu
                        VStack(spacing: 6) {
                            ForEach(0..<5) { _ in
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(Color(.tertiarySystemFill))
                                    .frame(height: 10)
                            }
                        }
                        .padding()
                    }
                    .background(Color(.systemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .shadow(color: .black.opacity(0.08), radius: 8, y: 4)
                    .padding(.horizontal)
                    .padding(.bottom, 24)
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Aperçu logo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fermer") { dismiss() }
                }
            }
        }
    }
}

// ══════════════════════════════════════════════════════════════════════
// MARK: - Section Devis
// ══════════════════════════════════════════════════════════════════════

private struct DevisSection: View {
    @AppStorage("artisan_tva_defaut")      private var tauxTVADefaut  = 20.0
    @AppStorage("artisan_validite_jours")  private var validiteJours  = 30
    @AppStorage("artisan_prefixe_numero")  private var prefixeNumero  = "DEV"
    @AppStorage("artisan_mentions")        private var mentions       = "Auto-entrepreneur dispensé d'immatriculation au RCS"

    var body: some View {
        Section("Devis") {
            // Préfixe numérotation
            HStack {
                Text("Préfixe")
                Spacer()
                TextField("DEV", text: $prefixeNumero)
                    .multilineTextAlignment(.trailing)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.characters)
                    .frame(width: 80)
                    .onChange(of: prefixeNumero) { _, v in
                        prefixeNumero = String(v.prefix(6)).uppercased()
                    }
            }

            // Durée de validité
            Stepper(value: $validiteJours, in: 15...90, step: 15) {
                HStack {
                    Text("Validité par défaut")
                    Spacer()
                    Text("\(validiteJours) jours")
                        .foregroundStyle(.secondary)
                }
            }

            // TVA par défaut
            Picker("TVA par défaut", selection: $tauxTVADefaut) {
                Text("0 % (franchise)").tag(0.0)
                Text("10 %").tag(10.0)
                Text("20 %").tag(20.0)
            }
        }

        Section {
            TextEditor(text: $mentions)
                .frame(minHeight: 88)
                .font(.callout)
        } header: {
            Text("Mentions légales sur les devis")
        } footer: {
            Text("Affiché en pied de chaque PDF généré.")
                .font(.caption)
        }
    }
}

// ══════════════════════════════════════════════════════════════════════
// MARK: - Section Apparence PDF
// ══════════════════════════════════════════════════════════════════════

private struct PDFSection: View {
    @AppStorage("artisan_couleur_pdf")   private var couleurHex = "#1A70DE"
    @State private var couleurPicker    = Color.blue
    @State private var partagePayload:  PartagePayload? = nil
    @State private var erreurPDF:       String?         = nil
    @State private var generating                        = false

    var body: some View {
        Section {
            // ColorPicker
            ColorPicker("Couleur principale", selection: $couleurPicker, supportsOpacity: false)
                .onChange(of: couleurPicker) { _, c in
                    couleurHex = c.toHex() ?? "#1A70DE"
                }

            // Bouton preview PDF exemple
            Button {
                genererPDFExemple()
            } label: {
                HStack {
                    if generating {
                        ProgressView().tint(.blue)
                    } else {
                        Image(systemName: "doc.badge.arrow.up")
                            .foregroundStyle(.blue)
                    }
                    Text("Générer un PDF exemple")
                        .foregroundStyle(.blue)
                }
            }
            .disabled(generating)
        } header: {
            Text("Apparence PDF")
        } footer: {
            Text("La couleur est appliquée à l'en-tête, tableau et totaux du PDF.")
                .font(.caption)
        }
        .onAppear {
            couleurPicker = Color(hex: couleurHex) ?? .blue
        }
        .sheet(item: $partagePayload) { p in
            ShareSheet(items: p.items).ignoresSafeArea()
        }
        .alert("Erreur", isPresented: .init(
            get: { erreurPDF != nil },
            set: { if !$0 { erreurPDF = nil } }
        )) {
            Button("OK", role: .cancel) { erreurPDF = nil }
        } message: {
            Text(erreurPDF ?? "")
        }
    }

    private func genererPDFExemple() {
        generating = true
        Task { @MainActor in
            defer { generating = false }
            do {
                let url = try PDFGenerator.sauvegarderTemp(devis: devisExemple())
                partagePayload = PartagePayload(items: [url])
            } catch {
                erreurPDF = error.localizedDescription
            }
        }
    }

    /// Devis factice pour la preview PDF
    private func devisExemple() -> Devis {
        let d = Devis(numero: "DEV-EXEMPLE", objet: "Exemple — Rénovation salle de bain")
        let l1 = LigneDevis(ordre: 0, nomPrestation: "Pose carrelage sol",
                            prixUnitaire: 24, unite: .m2, quantite: 12, tauxTVA: 10)
        let l2 = LigneDevis(ordre: 1, nomPrestation: "Fourniture carrelage grès cérame",
                            prixUnitaire: 45, unite: .m2, quantite: 12, tauxTVA: 20)
        let l3 = LigneDevis(ordre: 2, nomPrestation: "Dépose ancienne pose",
                            prixUnitaire: 85, unite: .forfait, quantite: 1, tauxTVA: 10)
        l1.devis = d; l2.devis = d; l3.devis = d
        d.lignes = [l1, l2, l3]
        d.notes  = "Devis valable 30 jours. Acompte de 30 % à la commande."
        return d
    }
}

// ══════════════════════════════════════════════════════════════════════
// MARK: - Section Version
// ══════════════════════════════════════════════════════════════════════

private struct VersionSection: View {
    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }
    private var build: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
    }

    var body: some View {
        Section {
            HStack {
                Text("Version")
                Spacer()
                Text("\(version) (\(build))")
                    .foregroundStyle(.secondary)
            }
            Link(destination: URL(string: "mailto:support@devispro.fr")!) {
                Label("Contacter le support", systemImage: "envelope")
            }
        }
    }
}

// ══════════════════════════════════════════════════════════════════════
// MARK: - Extensions utilitaires
// ══════════════════════════════════════════════════════════════════════

extension UIImage {
    /// Redimensionne l'image en conservant le ratio, côté max = `maxCote`.
    /// Guard contre les dimensions nulles ou négatives qui produiraient NaN
    /// dans les APIs CoreGraphics (0 / 0, ∞ × 0 = NaN).
    func redimensionner(maxCote: CGFloat) -> UIImage {
        guard size.width > 0, size.height > 0, maxCote > 0 else { return self }
        let ratio = min(maxCote / size.width, maxCote / size.height)
        guard ratio < 1 else { return self }
        // .rounded() évite les sous-pixels qui déclenchent "invalid numeric value"
        let w = max(1, (size.width  * ratio).rounded())
        let h = max(1, (size.height * ratio).rounded())
        let newSize = CGSize(width: w, height: h)
        let renderer = UIGraphicsImageRenderer(size: newSize)
        return renderer.image { _ in draw(in: CGRect(origin: .zero, size: newSize)) }
    }
}

// Color(hex:) et toHex() sont définis dans DesignSystem.swift

// ══════════════════════════════════════════════════════════════════════
// MARK: - Preview
// ══════════════════════════════════════════════════════════════════════

#Preview {
    SettingsView()
}
