import PDFKit
import UIKit

// MARK: - Résultat de génération

enum PDFGeneratorError: LocalizedError {
    case echec
    var errorDescription: String? { "Impossible de générer le PDF. Vérifiez les données du devis." }
}

// MARK: - Générateur principal

struct PDFGenerator {

    // ─── Mise en page A4 (points PDF = 1/72 pouce) ──────────────────────────
    private static let pageW:   CGFloat = 595.28
    private static let pageH:   CGFloat = 841.89
    private static var pageRect: CGRect { CGRect(x: 0, y: 0, width: pageW, height: pageH) }

    private static let mL: CGFloat = 48   // marge gauche
    private static let mR: CGFloat = 48   // marge droite
    private static let mT: CGFloat = 48   // marge haut
    private static let mB: CGFloat = 48   // marge bas

    private static var contenuW: CGFloat { pageW - mL - mR }

    // Couleurs — la couleur principale est lue depuis UserDefaults (clé artisan_couleur_pdf)
    // Défaut : orange BTP #FF6B2B
    private static var bleuPrimaire: UIColor {
        let hex = UserDefaults.standard.string(forKey: "artisan_couleur_pdf") ?? "#FF6B2B"
        return UIColor(hex: hex) ?? UIColor(red: 1.0, green: 0.42, blue: 0.17, alpha: 1)
    }
    private static let grisClair = UIColor(red: 0.96, green: 0.96, blue: 0.97, alpha: 1)
    private static let grisTexte = UIColor(red: 0.40, green: 0.40, blue: 0.42, alpha: 1)

    // Hauteur réservée au pied de page
    private static let hauteurPied:  CGFloat = 60

    // ─── Point d'entrée ────────────────────────────────────────────────────

    static func generer(devis: Devis) throws -> Data {
        let renderer = UIGraphicsPDFRenderer(bounds: pageRect)
        let data = renderer.pdfData { ctx in
            var page = 1
            ctx.beginPage()
            var y = mT

            y = dessinerEntete(devis: devis, cursor: y, ctx: ctx)
            y = dessinerBlocClient(devis: devis, cursor: y)
            y = dessinerSeparateur(cursor: y, ctx: ctx, couleur: bleuPrimaire.withAlphaComponent(0.25))
            y = dessinerObjet(devis: devis, cursor: y)
            y = dessinerTableau(devis: devis, cursor: y, ctx: ctx, page: &page, renderer: ctx)
            y = dessinerTotaux(devis: devis, cursor: y, ctx: ctx)
            if !devis.notes.isEmpty {
                y = dessinerNotes(devis: devis, cursor: y)
            }
            dessinerPiedDePage(devis: devis, pageNum: page, ctx: ctx)
        }

        guard !data.isEmpty else { throw PDFGeneratorError.echec }
        return data
    }

    // ─── Nom de fichier ────────────────────────────────────────────────────

    static func nomFichier(devis: Devis) -> String {
        let client = devis.client?.nom ?? "SansClient"
        let clientSafe = client
            .components(separatedBy: .whitespacesAndNewlines).joined(separator: "_")
            .folding(options: .diacriticInsensitive, locale: .current)
        let numSafe = devis.numero.replacingOccurrences(of: "/", with: "-")
        return "Devis-\(numSafe)-\(clientSafe).pdf"
    }

    // ─── Dossier de sortie ────────────────────────────────────────────────────
    // UIActivityViewController requiert un accès sandbox valide.
    // FileManager.temporaryDirectory est parfois refusé par le ShareSheet
    // ("Failed to request default share mode for fileURL").
    // Le dossier Documents est accessible en lecture par les apps tierces
    // via le mécanisme de partage de fichiers iOS — et par UIActivityViewController.

    static var dossierPDF: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    // ─── Sauvegarde ───────────────────────────────────────────────────────────

    static func sauvegarderTemp(devis: Devis) throws -> URL {
        let data = try generer(devis: devis)
        let url  = dossierPDF.appendingPathComponent(nomFichier(devis: devis))
        try data.write(to: url, options: .atomic)
        return url
    }

    // ─── Nettoyage des anciens PDFs ───────────────────────────────────────────

    /// Supprime les PDF générés de plus de `joursMax` jours dans documentDirectory.
    /// Appelé au lancement en background pour ne pas bloquer l'UI.
    static func nettoyerAnciensExports(joursMax: Int = 7) {
        let fm    = FileManager.default
        let seuil = Calendar.current.date(byAdding: .day, value: -joursMax, to: Date()) ?? Date()
        guard let contenu = try? fm.contentsOfDirectory(
            at: dossierPDF,
            includingPropertiesForKeys: [.creationDateKey],
            options: .skipsHiddenFiles
        ) else { return }

        for url in contenu where url.pathExtension.lowercased() == "pdf" {
            let date = (try? url.resourceValues(forKeys: [.creationDateKey]))?
                .creationDate ?? Date.distantPast
            if date < seuil {
                try? fm.removeItem(at: url)
            }
        }
    }

    // ══════════════════════════════════════════════════════════════════════
    // MARK: - Sections
    // ══════════════════════════════════════════════════════════════════════

    // ─── En-tête : artisan (gauche) + titre devis (droite) ─────────────

    @discardableResult
    private static func dessinerEntete(
        devis: Devis,
        cursor: CGFloat,
        ctx: UIGraphicsPDFRendererContext
    ) -> CGFloat {
        let ud = UserDefaults.standard
        let prenom  = ud.string(forKey: "artisan_prenom") ?? ""
        let nom     = ud.string(forKey: "artisan_nom")    ?? "Mon Entreprise"
        let siret   = ud.string(forKey: "artisan_siret")  ?? ""
        let tel     = ud.string(forKey: "artisan_telephone") ?? ""
        let adresse = ud.string(forKey: "artisan_adresse")   ?? ""
        let email   = ud.string(forKey: "artisan_email")     ?? ""

        var y = cursor

        // ── Logo ou initiale ──────────────────────────────────────────
        let logoSize: CGFloat = 56
        if let logoData = ud.data(forKey: "artisan_logo"),
           let logoImg  = UIImage(data: logoData) {
            logoImg.draw(in: CGRect(x: mL, y: y, width: logoSize, height: logoSize))
        } else {
            // Placeholder : carré coloré avec initiale
            let rect = CGRect(x: mL, y: y, width: logoSize, height: logoSize)
            ctx.cgContext.setFillColor(bleuPrimaire.cgColor)
            ctx.cgContext.fill(rect)
            let initiale = String(nom.prefix(1)).uppercased()
            dessiner(
                texte: initiale,
                rect: CGRect(x: mL, y: y + 10, width: logoSize, height: logoSize - 10),
                police: .boldSystemFont(ofSize: 28),
                couleur: .white,
                alignement: .center
            )
        }

        // ── Coordonnées artisan (à droite du logo) ────────────────────
        let xArtisan = mL + logoSize + 12
        var yArtisan = y
        dessiner(texte: "\(prenom) \(nom)".trimmingCharacters(in: .whitespaces),
                 rect: CGRect(x: xArtisan, y: yArtisan, width: 220, height: 20),
                 police: .boldSystemFont(ofSize: 14), couleur: .black)
        yArtisan += 20
        if !siret.isEmpty {
            dessiner(texte: "SIRET : \(siret)",
                     rect: CGRect(x: xArtisan, y: yArtisan, width: 220, height: 14),
                     police: .systemFont(ofSize: 9), couleur: grisTexte)
            yArtisan += 14
        }
        if !adresse.isEmpty {
            dessiner(texte: adresse,
                     rect: CGRect(x: xArtisan, y: yArtisan, width: 220, height: 14),
                     police: .systemFont(ofSize: 9), couleur: grisTexte)
            yArtisan += 14
        }
        if !tel.isEmpty {
            dessiner(texte: "Tél : \(tel)",
                     rect: CGRect(x: xArtisan, y: yArtisan, width: 220, height: 14),
                     police: .systemFont(ofSize: 9), couleur: grisTexte)
            yArtisan += 14
        }
        if !email.isEmpty {
            dessiner(texte: email,
                     rect: CGRect(x: xArtisan, y: yArtisan, width: 220, height: 14),
                     police: .systemFont(ofSize: 9), couleur: grisTexte)
        }

        // ── Bloc DEVIS (droite) ───────────────────────────────────────
        let xDroite: CGFloat = pageW - mR - 170
        let largeurDroite: CGFloat = 170

        // Fond coloré titre
        let rectTitre = CGRect(x: xDroite, y: y, width: largeurDroite, height: 28)
        ctx.cgContext.setFillColor(bleuPrimaire.cgColor)
        ctx.cgContext.fill(rectTitre)
        dessiner(texte: "DEVIS",
                 rect: rectTitre,
                 police: .boldSystemFont(ofSize: 16),
                 couleur: .white,
                 alignement: .center)

        var yDroite = y + 32
        let dateCreation = devis.dateCreation.formatted(date: .long, time: .omitted)
        let dateValidite = devis.dateValidite.formatted(date: .long, time: .omitted)

        let infos: [(String, String)] = [
            ("N°",       devis.numero),
            ("Date",     dateCreation),
            ("Valable",  dateValidite),
            ("Statut",   devis.statut.rawValue),
        ]
        for (label, valeur) in infos {
            dessiner(texte: "\(label) :",
                     rect: CGRect(x: xDroite, y: yDroite, width: 50, height: 14),
                     police: .boldSystemFont(ofSize: 9), couleur: grisTexte)
            dessiner(texte: valeur,
                     rect: CGRect(x: xDroite + 52, y: yDroite, width: largeurDroite - 52, height: 14),
                     police: .systemFont(ofSize: 9), couleur: .black)
            yDroite += 14
        }

        return max(y + logoSize, yDroite) + 20
    }

    // ─── Bloc client ───────────────────────────────────────────────────

    @discardableResult
    private static func dessinerBlocClient(devis: Devis, cursor: CGFloat) -> CGFloat {
        guard let client = devis.client else { return cursor }

        var y = cursor
        let xClient = pageW - mR - 200
        let largeur: CGFloat = 200

        dessiner(texte: "DESTINATAIRE",
                 rect: CGRect(x: xClient, y: y, width: largeur, height: 12),
                 police: .boldSystemFont(ofSize: 8), couleur: grisTexte)
        y += 14
        dessiner(texte: client.nomComplet,
                 rect: CGRect(x: xClient, y: y, width: largeur, height: 16),
                 police: .boldSystemFont(ofSize: 12), couleur: .black)
        y += 16

        if !client.adresse.isEmpty {
            dessiner(texte: client.adresse,
                     rect: CGRect(x: xClient, y: y, width: largeur, height: 14),
                     police: .systemFont(ofSize: 10), couleur: grisTexte)
            y += 14
        }
        if !client.codePostal.isEmpty || !client.ville.isEmpty {
            dessiner(texte: "\(client.codePostal) \(client.ville)".trimmingCharacters(in: .whitespaces),
                     rect: CGRect(x: xClient, y: y, width: largeur, height: 14),
                     police: .systemFont(ofSize: 10), couleur: grisTexte)
            y += 14
        }
        if !client.telephone.isEmpty {
            dessiner(texte: "Tél : \(client.telephone)",
                     rect: CGRect(x: xClient, y: y, width: largeur, height: 14),
                     police: .systemFont(ofSize: 10), couleur: grisTexte)
            y += 14
        }
        if !client.email.isEmpty {
            dessiner(texte: client.email,
                     rect: CGRect(x: xClient, y: y, width: largeur, height: 14),
                     police: .systemFont(ofSize: 10), couleur: grisTexte)
            y += 14
        }

        return y + 16
    }

    // ─── Séparateur ────────────────────────────────────────────────────

    @discardableResult
    private static func dessinerSeparateur(
        cursor: CGFloat,
        ctx: UIGraphicsPDFRendererContext,
        couleur: UIColor = .separator
    ) -> CGFloat {
        ctx.cgContext.setStrokeColor(couleur.cgColor)
        ctx.cgContext.setLineWidth(0.5)
        ctx.cgContext.move(to: CGPoint(x: mL, y: cursor))
        ctx.cgContext.addLine(to: CGPoint(x: pageW - mR, y: cursor))
        ctx.cgContext.strokePath()
        return cursor + 12
    }

    // ─── Objet du devis ────────────────────────────────────────────────

    @discardableResult
    private static func dessinerObjet(devis: Devis, cursor: CGFloat) -> CGFloat {
        guard !devis.objet.isEmpty else { return cursor }
        dessiner(texte: "Objet : \(devis.objet)",
                 rect: CGRect(x: mL, y: cursor, width: contenuW, height: 16),
                 police: .boldSystemFont(ofSize: 11), couleur: .black)
        return cursor + 24
    }

    // ─── Tableau des prestations ───────────────────────────────────────
    //
    // Colonnes : Description (flexible) | Qté | Unité | P.U. HT | Total HT
    // Largeurs fixes sauf Description qui prend le reste.

    private static let colQte:   CGFloat = 40
    private static let colUnite: CGFloat = 42
    private static let colPU:    CGFloat = 72
    private static let colHT:    CGFloat = 72
    private static let hauteurLigneEnTete: CGFloat = 24
    private static let hauteurLigne:       CGFloat = 20

    private static var colDescrW: CGFloat {
        contenuW - colQte - colUnite - colPU - colHT
    }

    @discardableResult
    private static func dessinerTableau(
        devis: Devis,
        cursor: CGFloat,
        ctx: UIGraphicsPDFRendererContext,
        page: inout Int,
        renderer: UIGraphicsPDFRendererContext
    ) -> CGFloat {
        var y = cursor

        y = dessinerEnTeteTableau(cursor: y, ctx: ctx)

        for (index, ligne) in devis.lignesTriees.enumerated() {
            // Saut de page si plus de place (réserver aussi espace totaux + pied)
            if y + hauteurLigne > pageH - mB - hauteurPied - 80 {
                dessinerPiedDePage(devis: devis, pageNum: page, ctx: ctx)
                page += 1
                renderer.beginPage()
                y = mT
                y = dessinerEnTeteTableau(cursor: y, ctx: ctx)
            }

            let estPaire = index % 2 == 0
            let bgLigne = estPaire ? UIColor.white : grisClair
            ctx.cgContext.setFillColor(bgLigne.cgColor)
            ctx.cgContext.fill(CGRect(x: mL, y: y, width: contenuW, height: hauteurLigne))

            var xCursor = mL
            // Description
            dessiner(texte: ligne.nomPrestation,
                     rect: CGRect(x: xCursor + 4, y: y + 4, width: colDescrW - 8, height: hauteurLigne - 4),
                     police: .systemFont(ofSize: 9), couleur: .black)
            xCursor += colDescrW

            // Qté
            dessiner(texte: ligne.quantite.formatFr,
                     rect: CGRect(x: xCursor, y: y + 4, width: colQte, height: hauteurLigne - 4),
                     police: .systemFont(ofSize: 9), couleur: .black,
                     alignement: .center)
            xCursor += colQte

            // Unité
            dessiner(texte: ligne.unite.rawValue,
                     rect: CGRect(x: xCursor, y: y + 4, width: colUnite, height: hauteurLigne - 4),
                     police: .systemFont(ofSize: 9), couleur: grisTexte,
                     alignement: .center)
            xCursor += colUnite

            // P.U. HT
            dessiner(texte: ligne.prixUnitaire.euroFormat,
                     rect: CGRect(x: xCursor, y: y + 4, width: colPU, height: hauteurLigne - 4),
                     police: .systemFont(ofSize: 9), couleur: .black,
                     alignement: .right)
            xCursor += colPU

            // Total HT
            dessiner(texte: ligne.totalHT.euroFormat,
                     rect: CGRect(x: xCursor, y: y + 4, width: colHT, height: hauteurLigne - 4),
                     police: .boldSystemFont(ofSize: 9), couleur: .black,
                     alignement: .right)

            y += hauteurLigne
        }

        // Bordure basse du tableau
        ctx.cgContext.setStrokeColor(UIColor.separator.cgColor)
        ctx.cgContext.setLineWidth(0.5)
        ctx.cgContext.move(to: CGPoint(x: mL, y: y))
        ctx.cgContext.addLine(to: CGPoint(x: mL + contenuW, y: y))
        ctx.cgContext.strokePath()

        return y + 16
    }

    private static func dessinerEnTeteTableau(
        cursor: CGFloat,
        ctx: UIGraphicsPDFRendererContext
    ) -> CGFloat {
        let y = cursor
        ctx.cgContext.setFillColor(bleuPrimaire.cgColor)
        ctx.cgContext.fill(CGRect(x: mL, y: y, width: contenuW, height: hauteurLigneEnTete))

        var xCursor = mL
        let entetes: [(String, CGFloat, NSTextAlignment)] = [
            ("Description",  colDescrW, .left),
            ("Qté",          colQte,    .center),
            ("Unité",        colUnite,  .center),
            ("P.U. HT",      colPU,     .right),
            ("Total HT",     colHT,     .right),
        ]
        for (label, largeur, align) in entetes {
            dessiner(texte: label,
                     rect: CGRect(x: xCursor + 4, y: y + 6, width: largeur - 4, height: 14),
                     police: .boldSystemFont(ofSize: 9), couleur: .white,
                     alignement: align)
            xCursor += largeur
        }
        return y + hauteurLigneEnTete
    }

    // ─── Bloc totaux ───────────────────────────────────────────────────

    @discardableResult
    private static func dessinerTotaux(
        devis: Devis,
        cursor: CGFloat,
        ctx: UIGraphicsPDFRendererContext
    ) -> CGFloat {
        var y = cursor
        let largeurBloc: CGFloat = 200
        let xBloc = pageW - mR - largeurBloc
        let hauteurLigneTot: CGFloat = 18

        struct Ligne { let label: String; let valeur: String; let gras: Bool; let fond: Bool }
        let lignes: [Ligne] = [
            Ligne(label: "Sous-total HT",  valeur: devis.totalHT.euroFormat,  gras: false, fond: false),
            Ligne(label: "TVA",            valeur: devis.totalTVA.euroFormat,  gras: false, fond: false),
            Ligne(label: "TOTAL TTC",      valeur: devis.totalTTC.euroFormat,  gras: true,  fond: true),
        ]

        for l in lignes {
            if l.fond {
                ctx.cgContext.setFillColor(bleuPrimaire.cgColor)
                ctx.cgContext.fill(CGRect(x: xBloc, y: y, width: largeurBloc, height: hauteurLigneTot + 2))
            }
            let couleurTexte: UIColor = l.fond ? .white : .black
            dessiner(texte: l.label,
                     rect: CGRect(x: xBloc + 6, y: y + 3, width: 100, height: hauteurLigneTot),
                     police: l.gras ? .boldSystemFont(ofSize: 10) : .systemFont(ofSize: 10),
                     couleur: couleurTexte)
            dessiner(texte: l.valeur,
                     rect: CGRect(x: xBloc + 106, y: y + 3, width: largeurBloc - 112, height: hauteurLigneTot),
                     police: l.gras ? .boldSystemFont(ofSize: 10) : .systemFont(ofSize: 10),
                     couleur: couleurTexte,
                     alignement: .right)
            y += hauteurLigneTot + 2
        }

        return y + 20
    }

    // ─── Notes ─────────────────────────────────────────────────────────

    @discardableResult
    private static func dessinerNotes(devis: Devis, cursor: CGFloat) -> CGFloat {
        guard !devis.notes.isEmpty else { return cursor }
        var y = cursor
        dessiner(texte: "Notes & conditions",
                 rect: CGRect(x: mL, y: y, width: contenuW, height: 14),
                 police: .boldSystemFont(ofSize: 10), couleur: .black)
        y += 16
        // Rendu multi-ligne : on découpe manuellement sur ~100 caractères
        let lignes = devis.notes.components(separatedBy: "\n")
        for ligne in lignes {
            dessiner(texte: ligne,
                     rect: CGRect(x: mL, y: y, width: contenuW, height: 28),
                     police: .systemFont(ofSize: 9), couleur: grisTexte)
            y += 14
        }
        return y + 12
    }

    // ─── Pied de page ──────────────────────────────────────────────────

    private static func dessinerPiedDePage(
        devis: Devis,
        pageNum: Int,
        ctx: UIGraphicsPDFRendererContext
    ) {
        let yPied = pageH - mB - hauteurPied

        // Ligne fine
        ctx.cgContext.setStrokeColor(bleuPrimaire.withAlphaComponent(0.3).cgColor)
        ctx.cgContext.setLineWidth(0.5)
        ctx.cgContext.move(to: CGPoint(x: mL, y: yPied))
        ctx.cgContext.addLine(to: CGPoint(x: pageW - mR, y: yPied))
        ctx.cgContext.strokePath()

        let mentions = UserDefaults.standard.string(forKey: "artisan_mentions")
            ?? "Artisan auto-entrepreneur – TVA non applicable, art. 293 B du CGI"

        dessiner(texte: mentions,
                 rect: CGRect(x: mL, y: yPied + 8, width: contenuW - 60, height: 28),
                 police: .italicSystemFont(ofSize: 7.5), couleur: grisTexte)

        dessiner(texte: "Devis valable 30 jours – Page \(pageNum)",
                 rect: CGRect(x: mL, y: yPied + 36, width: contenuW, height: 12),
                 police: .systemFont(ofSize: 8), couleur: grisTexte,
                 alignement: .right)
    }

    // ══════════════════════════════════════════════════════════════════════
    // MARK: - Primitives de dessin
    // ══════════════════════════════════════════════════════════════════════

    private static func dessiner(
        texte: String,
        rect: CGRect,
        police: UIFont,
        couleur: UIColor,
        alignement: NSTextAlignment = .left
    ) {
        // Guard CoreGraphics : un rect avec NaN/±∞ déclenche
        // "passed an invalid numeric value (NaN) to CoreGraphics API"
        guard rect.origin.x.isFinite, rect.origin.y.isFinite,
              rect.width.isFinite,    rect.height.isFinite,
              rect.width > 0,         rect.height > 0 else { return }

        let style = NSMutableParagraphStyle()
        style.alignment = alignement
        style.lineBreakMode = .byTruncatingTail
        let attrs: [NSAttributedString.Key: Any] = [
            .font:            police,
            .foregroundColor: couleur,
            .paragraphStyle:  style,
        ]
        texte.draw(in: rect, withAttributes: attrs)
    }
}

// ─── Extension UIColor(hex:) ──────────────────────────────────────────

extension UIColor {
    convenience init?(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") { s = String(s.dropFirst()) }
        guard s.count == 6, let val = UInt64(s, radix: 16) else { return nil }
        self.init(
            red:   CGFloat((val >> 16) & 0xFF) / 255,
            green: CGFloat((val >>  8) & 0xFF) / 255,
            blue:  CGFloat( val        & 0xFF) / 255,
            alpha: 1
        )
    }
}

// ─── Extension formatage ───────────────────────────────────────────────

private extension Double {
    var formatFr: String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "fr_FR")
        f.minimumFractionDigits = 0
        f.maximumFractionDigits = 2
        return f.string(from: NSNumber(value: self)) ?? "\(self)"
    }
}
