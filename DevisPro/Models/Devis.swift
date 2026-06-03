import Foundation
import SwiftData

enum StatutDevis: String, CaseIterable, Codable {
    case brouillon = "Brouillon"
    case envoye    = "Envoyé"
    case accepte   = "Accepté"
    case refuse    = "Refusé"

    var emoji: String {
        switch self {
        case .brouillon: return "✏️"
        case .envoye:    return "📤"
        case .accepte:   return "✅"
        case .refuse:    return "❌"
        }
    }
}

@Model
final class Devis: Hashable {
    static func == (lhs: Devis, rhs: Devis) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
    var id: UUID
    var numero: String
    var dateCreation: Date
    var dateValidite: Date
    var notes: String
    var objet: String
    var tauxTVAGlobal: Double?

    var client: Client?

    @Relationship(deleteRule: .cascade)
    var lignes: [LigneDevis]

    // Stockage primitif du statut — même pattern que les autres enums
    var statutRaw: String

    var statut: StatutDevis {
        get { StatutDevis(rawValue: statutRaw) ?? .brouillon }
        set { statutRaw = newValue.rawValue }
    }

    init(
        numero: String,
        client: Client? = nil,
        objet: String = "",
        notes: String = "",
        tauxTVAGlobal: Double? = 20
    ) {
        self.id           = UUID()
        self.numero       = numero
        self.dateCreation = Date()
        self.dateValidite = Calendar.current.date(byAdding: .day, value: 30, to: Date()) ?? Date()
        self.statutRaw    = StatutDevis.brouillon.rawValue
        self.client       = client
        self.lignes       = []
        self.objet        = objet
        self.notes        = notes
        self.tauxTVAGlobal = tauxTVAGlobal
    }

    var totalHT: Double  { lignes.reduce(0) { $0 + $1.totalHT      } }
    var totalTVA: Double { lignes.reduce(0) { $0 + $1.montantTVA   } }
    var totalTTC: Double { lignes.reduce(0) { $0 + $1.totalTTC     } }

    var lignesTriees: [LigneDevis] {
        lignes.sorted { $0.ordre < $1.ordre }
    }
}
