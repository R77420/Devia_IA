import SwiftUI

// ══════════════════════════════════════════════════════════════════════
// MARK: - Design System — DevisPro BTP
// ══════════════════════════════════════════════════════════════════════
// Utilisation : DS.accent, DS.surface, view.dsCard(), etc.

enum DS {

    // ─── Couleurs ─────────────────────────────────────────────────────
    static let background    = Color(hex: "#0F1117")  // fond principal
    static let surface       = Color(hex: "#181C24")  // cards, inputs
    static let surface2      = Color(hex: "#1E2330")  // éléments imbriqués
    static let border        = Color(hex: "#2A2F3D")  // séparateurs
    static let accent        = Color(hex: "#FF6B2B")  // orange BTP
    static let accentSoft    = Color(hex: "#2A1408")  // orange fond doux
    static let textPrimary   = Color.white
    static let textSecondary = Color(hex: "#888888")
    static let textMuted     = Color(hex: "#555C6E")
    static let success       = Color(hex: "#34C759")
    static let successSoft   = Color(hex: "#0A2A12")
    static let info          = Color(hex: "#4A90D9")
    static let infoSoft      = Color(hex: "#0A1A2E")
    static let dangerSoft    = Color(hex: "#2A0A0A")

    // ─── Géométrie ────────────────────────────────────────────────────
    static let radius:      CGFloat = 12
    static let radiusSm:    CGFloat = 8
    static let radiusLg:    CGFloat = 16
    static let borderWidth: CGFloat = 0.5
    static let paddingCard: CGFloat = 14

    // ─── Ombres ───────────────────────────────────────────────────────
    // En dark mode les ombres classiques sont invisibles.
    // On utilise une légère bordure lumineuse à la place.
    static func shadow() -> some View {
        EmptyView()
    }

    // ─── Couleur par statut ───────────────────────────────────────────
    static func couleur(statut: StatutDevis) -> Color {
        switch statut {
        case .brouillon: return textMuted
        case .envoye:    return info
        case .accepte:   return success
        case .refuse:    return .red
        }
    }

    static func fond(statut: StatutDevis) -> Color {
        switch statut {
        case .brouillon: return surface2
        case .envoye:    return infoSoft
        case .accepte:   return successSoft
        case .refuse:    return dangerSoft
        }
    }

    // ─── Couleur + fond par catégorie ─────────────────────────────────
    static func couleur(categorie: CategoriePrestation) -> Color {
        switch categorie {
        case .maconnerie:  return accent
        case .carrelage:   return accent
        case .peinture:    return success
        case .plomberie:   return info
        case .electricite: return Color(hex: "#F5C518")
        case .autre:       return info
        }
    }

    static func fond(categorie: CategoriePrestation) -> Color {
        switch categorie {
        case .maconnerie:  return accentSoft
        case .carrelage:   return accentSoft
        case .peinture:    return successSoft
        case .plomberie:   return infoSoft
        case .electricite: return Color(hex: "#2A2A08")
        case .autre:       return infoSoft
        }
    }
}

// ══════════════════════════════════════════════════════════════════════
// MARK: - ViewModifiers
// ══════════════════════════════════════════════════════════════════════

extension View {

    /// Card standard : fond surface + border + coins arrondis
    func dsCard(padding: CGFloat = DS.paddingCard,
                radius:  CGFloat = DS.radius) -> some View {
        self
            .padding(padding)
            .background(DS.surface)
            .clipShape(RoundedRectangle(cornerRadius: radius))
            .overlay(
                RoundedRectangle(cornerRadius: radius)
                    .stroke(DS.border, lineWidth: DS.borderWidth)
            )
    }

    /// Bouton primaire pleine largeur (accent orange)
    func dsPrimaryButton(disabled: Bool = false) -> some View {
        self
            .font(.subheadline.bold())
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(disabled ? DS.textMuted : DS.accent)
            .foregroundStyle(DS.textPrimary)
            .clipShape(RoundedRectangle(cornerRadius: DS.radius))
    }

    /// Bouton secondaire pleine largeur (surface)
    func dsSecondaryButton() -> some View {
        self
            .font(.subheadline.bold())
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(DS.surface2)
            .foregroundStyle(DS.textSecondary)
            .clipShape(RoundedRectangle(cornerRadius: DS.radius))
            .overlay(
                RoundedRectangle(cornerRadius: DS.radius)
                    .stroke(DS.border, lineWidth: DS.borderWidth)
            )
    }

    /// Applique le fond sombre + forceColorScheme dark
    func darkBackground() -> some View {
        self.background(DS.background.ignoresSafeArea())
    }
}

// ══════════════════════════════════════════════════════════════════════
// MARK: - StatutBadge — version dark (remplace l'existante)
// ══════════════════════════════════════════════════════════════════════

struct StatutBadgeDark: View {
    let statut: StatutDevis

    var body: some View {
        Text(statut.rawValue)
            .font(.caption2.bold())
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(DS.fond(statut: statut))
            .foregroundStyle(DS.couleur(statut: statut))
            .clipShape(Capsule())
    }
}

// ══════════════════════════════════════════════════════════════════════
// MARK: - SectionHeader
// ══════════════════════════════════════════════════════════════════════

struct DSSectionHeader: View {
    let titre: String

    var body: some View {
        Text(titre.uppercased())
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(DS.textMuted)
            .kerning(0.5)
    }
}

// ══════════════════════════════════════════════════════════════════════
// MARK: - Color(hex:) — extension unique
// ══════════════════════════════════════════════════════════════════════

extension Color {
    init(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") { s = String(s.dropFirst()) }
        // Accepte 3, 6 ou 8 chiffres hex
        if s.count == 3 {
            s = s.map { "\($0)\($0)" }.joined()
        }
        let val = UInt64(s, radix: 16) ?? 0
        let r, g, b, a: Double
        if s.count == 8 {
            r = Double((val >> 24) & 0xFF) / 255
            g = Double((val >> 16) & 0xFF) / 255
            b = Double((val >>  8) & 0xFF) / 255
            a = Double( val        & 0xFF) / 255
        } else {
            r = Double((val >> 16) & 0xFF) / 255
            g = Double((val >>  8) & 0xFF) / 255
            b = Double( val        & 0xFF) / 255
            a = 1
        }
        self.init(.sRGB, red: r, green: g, blue: b, opacity: a)
    }

    /// Exporte en chaîne "#RRGGBB"
    func toHex() -> String? {
        let ui = UIColor(self)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard ui.getRed(&r, green: &g, blue: &b, alpha: &a) else { return nil }
        return String(format: "#%02X%02X%02X",
                      Int(r * 255), Int(g * 255), Int(b * 255))
    }
}
