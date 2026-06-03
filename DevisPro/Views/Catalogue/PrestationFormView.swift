import SwiftUI
import SwiftData

struct PrestationFormView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    let prestation: Prestation?

    @State private var nom = ""
    @State private var description = ""
    @State private var prixUnitaire: Double = 0
    @State private var unite: UnitePrestation = .forfait
    @State private var categorie: CategoriePrestation = .autre

    var titreNavigation: String { prestation == nil ? "Nouvelle prestation" : "Modifier" }

    var body: some View {
        NavigationStack {
            Form {
                Section("Prestation") {
                    TextField("Nom *", text: $nom)
                    TextField("Description (optionnel)", text: $description, axis: .vertical)
                        .lineLimit(2...4)
                }

                Section("Tarif") {
                    HStack {
                        Text("Prix unitaire")
                        Spacer()
                        TextField("0,00", value: $prixUnitaire, format: .number.precision(.fractionLength(2)))
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 90)
                        Text("€")
                            .foregroundStyle(.secondary)
                    }

                    Picker("Unité", selection: $unite) {
                        ForEach(UnitePrestation.allCases, id: \.self) { u in
                            Text(u.rawValue).tag(u)
                        }
                    }
                }

                Section("Catégorie") {
                    Picker("Catégorie", selection: $categorie) {
                        ForEach(CategoriePrestation.allCases, id: \.self) { c in
                            Text("\(c.emoji) \(c.rawValue)").tag(c)
                        }
                    }
                    .pickerStyle(.menu)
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
        guard let p = prestation else { return }
        nom = p.nom; description = p.descriptionTexte
        prixUnitaire = p.prixUnitaire; unite = p.unite; categorie = p.categorie
    }

    private func enregistrer() {
        if let p = prestation {
            p.nom = nom.trimmingCharacters(in: .whitespaces)
            p.descriptionTexte = description
            p.prixUnitaire = prixUnitaire; p.unite = unite; p.categorie = categorie
        } else {
            let nouvelle = Prestation(
                nom: nom.trimmingCharacters(in: .whitespaces),
                descriptionTexte: description,
                prixUnitaire: prixUnitaire,
                unite: unite,
                categorie: categorie
            )
            modelContext.insert(nouvelle)
        }
        dismiss()
    }
}

#Preview {
    PrestationFormView(prestation: nil)
        .modelContainer(for: [Prestation.self], inMemory: true)
}
