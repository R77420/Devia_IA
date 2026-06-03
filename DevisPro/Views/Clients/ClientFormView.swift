import SwiftUI
import SwiftData

struct ClientFormView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    // nil = création, non-nil = édition
    let client: Client?

    @State private var nom = ""
    @State private var prenom = ""
    @State private var telephone = ""
    @State private var email = ""
    @State private var adresse = ""
    @State private var codePostal = ""
    @State private var ville = ""

    var titreNavigation: String { client == nil ? "Nouveau client" : "Modifier" }

    var body: some View {
        NavigationStack {
            Form {
                Section("Identité") {
                    TextField("Nom *", text: $nom)
                    TextField("Prénom", text: $prenom)
                }
                Section("Contact") {
                    TextField("Téléphone", text: $telephone)
                        .keyboardType(.phonePad)
                    TextField("Email", text: $email)
                        .keyboardType(.emailAddress)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                }
                Section("Adresse du chantier") {
                    TextField("Adresse", text: $adresse)
                    HStack {
                        TextField("Code postal", text: $codePostal)
                            .keyboardType(.numbersAndPunctuation)
                            .frame(width: 100)
                        TextField("Ville", text: $ville)
                    }
                }
            }
            .navigationTitle(titreNavigation)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") { enregistrer() }
                        .fontWeight(.semibold)
                        .disabled(nom.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear { charger() }
        }
    }

    private func charger() {
        guard let c = client else { return }
        nom = c.nom; prenom = c.prenom
        telephone = c.telephone; email = c.email
        adresse = c.adresse; codePostal = c.codePostal; ville = c.ville
    }

    private func enregistrer() {
        if let c = client {
            c.nom = nom.trimmingCharacters(in: .whitespaces)
            c.prenom = prenom; c.telephone = telephone
            c.email = email; c.adresse = adresse
            c.codePostal = codePostal; c.ville = ville
        } else {
            let nouveau = Client(
                nom: nom.trimmingCharacters(in: .whitespaces),
                prenom: prenom, telephone: telephone,
                email: email, adresse: adresse,
                codePostal: codePostal, ville: ville
            )
            modelContext.insert(nouveau)
        }
        dismiss()
    }
}

#Preview {
    ClientFormView(client: nil)
        .modelContainer(for: [Client.self], inMemory: true)
}
