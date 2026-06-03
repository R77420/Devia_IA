import Foundation
import SwiftData

// MARK: - Enums (inchangés — interface publique préservée)

enum CategoriePrestation: String, CaseIterable, Codable, Comparable {
    case maconnerie   = "Maçonnerie"
    case carrelage    = "Carrelage"
    case peinture     = "Peinture"
    case plomberie    = "Plomberie"
    case electricite  = "Électricité"
    case autre        = "Autre"

    static func < (lhs: CategoriePrestation, rhs: CategoriePrestation) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    var emoji: String {
        switch self {
        case .maconnerie:  return "🧱"
        case .carrelage:   return "🪟"
        case .peinture:    return "🎨"
        case .plomberie:   return "🔧"
        case .electricite: return "⚡️"
        case .autre:       return "📦"
        }
    }
}

enum UnitePrestation: String, CaseIterable, Codable {
    case m2      = "m²"
    case ml      = "ml"
    case forfait = "Forfait"
    case heure   = "Heure"
    case unite   = "Unité"
}

// MARK: - Modèle SwiftData

@Model
final class Prestation {
    var id: UUID
    var nom: String
    var descriptionTexte: String
    var prixUnitaire: Double
    var dateCreation: Date

    // ── Stockage primitif pour les enums ─────────────────────────────
    // SwiftData ne peut pas trier ni filtrer sur des keypaths d'enum.
    // On stocke le rawValue (String) et on expose un computed property
    // typé qui préserve l'interface existante à 100 %.

    /// Valeur brute de la catégorie — utilisée par @Query(sort:)
    var categorieRaw: String

    /// Valeur brute de l'unité — cohérence avec l'approche ci-dessus
    var uniteRaw: String

    // ── Accesseurs typés (même interface qu'avant) ────────────────────

    var categorie: CategoriePrestation {
        get { CategoriePrestation(rawValue: categorieRaw) ?? .autre }
        set { categorieRaw = newValue.rawValue }
    }

    var unite: UnitePrestation {
        get { UnitePrestation(rawValue: uniteRaw) ?? .forfait }
        set { uniteRaw = newValue.rawValue }
    }

    // ── Initialiseur (signature inchangée) ────────────────────────────

    init(
        nom: String,
        descriptionTexte: String = "",
        prixUnitaire: Double,
        unite: UnitePrestation = .forfait,
        categorie: CategoriePrestation = .autre
    ) {
        self.id              = UUID()
        self.nom             = nom
        self.descriptionTexte = descriptionTexte
        self.prixUnitaire    = prixUnitaire
        self.uniteRaw        = unite.rawValue
        self.categorieRaw    = categorie.rawValue
        self.dateCreation    = Date()
    }
}
