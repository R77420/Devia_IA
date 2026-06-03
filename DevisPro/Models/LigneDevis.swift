import Foundation
import SwiftData

@Model
final class LigneDevis {
    var id: UUID
    var ordre: Int

    // Snapshot de la prestation au moment de la création
    var nomPrestation: String
    var descriptionTexte: String
    var prixUnitaire: Double
    var quantite: Double

    // TVA applicable à cette ligne (0, 10 ou 20)
    var tauxTVA: Double

    // Stockage primitif de l'unité (même pattern que Prestation)
    var uniteRaw: String

    var unite: UnitePrestation {
        get { UnitePrestation(rawValue: uniteRaw) ?? .forfait }
        set { uniteRaw = newValue.rawValue }
    }

    @Relationship(deleteRule: .nullify, inverse: \Devis.lignes)
    var devis: Devis?

    init(
        ordre: Int = 0,
        nomPrestation: String,
        descriptionTexte: String = "",
        prixUnitaire: Double,
        unite: UnitePrestation = .forfait,
        quantite: Double = 1,
        tauxTVA: Double = 20
    ) {
        self.id               = UUID()
        self.ordre            = ordre
        self.nomPrestation    = nomPrestation
        self.descriptionTexte = descriptionTexte
        self.prixUnitaire     = prixUnitaire
        self.uniteRaw         = unite.rawValue
        self.quantite         = quantite
        self.tauxTVA          = tauxTVA
    }

    var totalHT: Double {
        prixUnitaire * quantite
    }

    var montantTVA: Double {
        totalHT * (tauxTVA / 100)
    }

    var totalTTC: Double {
        totalHT + montantTVA
    }
}
