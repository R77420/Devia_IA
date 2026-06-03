import Foundation
import SwiftData

@Model
final class Client {
    var id: UUID
    var nom: String
    var prenom: String
    var telephone: String
    var email: String
    var adresse: String
    var codePostal: String
    var ville: String
    var dateCreation: Date

    @Relationship(deleteRule: .nullify, inverse: \Devis.client)
    var devis: [Devis]

    init(
        nom: String,
        prenom: String = "",
        telephone: String = "",
        email: String = "",
        adresse: String = "",
        codePostal: String = "",
        ville: String = ""
    ) {
        self.id = UUID()
        self.nom = nom
        self.prenom = prenom
        self.telephone = telephone
        self.email = email
        self.adresse = adresse
        self.codePostal = codePostal
        self.ville = ville
        self.dateCreation = Date()
        self.devis = []
    }

    var nomComplet: String {
        prenom.isEmpty ? nom : "\(prenom) \(nom)"
    }

    var adresseComplete: String {
        [adresse, codePostal, ville]
            .filter { !$0.isEmpty }
            .joined(separator: ", ")
    }
}
