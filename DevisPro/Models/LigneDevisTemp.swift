import Foundation

// Représentation en mémoire d'une ligne avant insertion SwiftData.
// Utilisé pendant toute la saisie du devis pour éviter les objets fantômes.
struct LigneDevisTemp: Identifiable {
    var id = UUID()
    var nom: String
    var description: String
    var prixUnitaire: Double
    var unite: UnitePrestation
    var quantite: Double
    var tauxTVA: Double

    var totalHT:  Double { prixUnitaire * quantite }
    var totalTVA: Double { totalHT * (tauxTVA / 100) }
    var totalTTC: Double { totalHT + totalTVA }

    static func from(_ p: Prestation, tauxTVA: Double = 20) -> LigneDevisTemp {
        LigneDevisTemp(
            nom: p.nom,
            description: p.descriptionTexte,
            prixUnitaire: p.prixUnitaire,
            unite: p.unite,
            quantite: 1,
            tauxTVA: tauxTVA
        )
    }
}

// Brouillon complet du devis — jamais persisté avant la validation finale.
struct BrouillonDevis {
    var client:       Client? = nil
    var objet:        String  = ""
    var lignes:       [LigneDevisTemp] = []
    var notes:        String  = ""
    var dateValidite: Date    = Calendar.current.date(byAdding: .day, value: 30, to: Date()) ?? Date()
    var tauxTVA:      Double  = 20

    var totalHT:  Double { lignes.reduce(0) { $0 + $1.totalHT  } }
    var totalTVA: Double { lignes.reduce(0) { $0 + $1.totalTVA } }
    var totalTTC: Double { lignes.reduce(0) { $0 + $1.totalTTC } }

    var estValide: Bool { client != nil && !lignes.isEmpty }
}
