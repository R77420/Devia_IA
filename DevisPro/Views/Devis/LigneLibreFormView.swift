import SwiftUI

/// Saisie manuelle d'une ligne hors catalogue.
/// Présenté en sheet depuis Étape 2.
struct LigneLibreFormView: View {
    @Environment(\.dismiss) private var dismiss

    @Binding var lignes: [LigneDevisTemp]
    let tauxTVADefaut: Double

    // Champs de saisie
    @State private var nom           = ""
    @State private var description   = ""
    @State private var prixUnitaire  = 0.0
    @State private var unite         = UnitePrestation.forfait
    @State private var quantite      = 1.0
    @State private var tauxTVA       = 20.0

    // Ligne en cours d'édition (nil = création)
    var ligneExistante: LigneDevisTemp? = nil

    private var totalHT: Double { prixUnitaire * quantite }

    private var peutValider: Bool {
        !nom.trimmingCharacters(in: .whitespaces).isEmpty && prixUnitaire > 0
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Désignation") {
                    TextField("Ex : Dépose ancien revêtement", text: $nom)
                    TextField("Description (optionnel)", text: $description, axis: .vertical)
                        .lineLimit(2...4)
                }

                Section("Tarif") {
                    HStack {
                        Text("Prix unitaire")
                        Spacer()
                        TextField("0,00", value: $prixUnitaire,
                                  format: .number.precision(.fractionLength(2)))
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 80)
                        Text("€").foregroundStyle(.secondary)
                    }

                    Picker("Unité", selection: $unite) {
                        ForEach(UnitePrestation.allCases, id: \.self) { u in
                            Text(u.rawValue).tag(u)
                        }
                    }

                    HStack {
                        Text("Quantité")
                        Spacer()
                        // Boutons −/+ flanquant un TextField pour faciliter la saisie
                        QuantiteControl(quantite: $quantite, unite: unite)
                    }

                    Picker("TVA", selection: $tauxTVA) {
                        Text("0 % (franchise)").tag(0.0)
                        Text("10 %").tag(10.0)
                        Text("20 %").tag(20.0)
                    }
                    .pickerStyle(.segmented)
                }

                // Aperçu du total en temps réel
                Section {
                    HStack {
                        Text("Total HT")
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(totalHT.euroFormat)
                            .font(.headline)
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(ligneExistante == nil ? "Ligne libre" : "Modifier la ligne")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Ajouter") { valider() }
                        .fontWeight(.semibold)
                        .disabled(!peutValider)
                }
            }
            .onAppear { chargerSiEdition() }
        }
    }

    // ─── Logique ──────────────────────────────────────────────────────

    private func chargerSiEdition() {
        guard let l = ligneExistante else {
            tauxTVA = tauxTVADefaut
            return
        }
        nom = l.nom; description = l.description
        prixUnitaire = l.prixUnitaire; unite = l.unite
        quantite = l.quantite; tauxTVA = l.tauxTVA
    }

    private func valider() {
        let nouvelle = LigneDevisTemp(
            id: ligneExistante?.id ?? UUID(),
            nom: nom.trimmingCharacters(in: .whitespaces),
            description: description,
            prixUnitaire: prixUnitaire,
            unite: unite,
            quantite: quantite,
            tauxTVA: tauxTVA
        )
        if let idx = lignes.firstIndex(where: { $0.id == ligneExistante?.id }) {
            lignes[idx] = nouvelle          // édition
        } else {
            lignes.append(nouvelle)         // création
        }
        dismiss()
    }
}

// MARK: - Contrôle quantité −  valeur  +

struct QuantiteControl: View {
    @Binding var quantite: Double
    let unite: UnitePrestation

    // Pas d'incrément : 1 pour unités entières, 0.5 pour surfaces/longueurs
    private var pas: Double {
        switch unite {
        case .m2, .ml: return 0.5
        default:       return 1.0
        }
    }

    var body: some View {
        HStack(spacing: 4) {
            Button {
                quantite = max(pas, quantite - pas)
            } label: {
                Image(systemName: "minus.circle.fill")
                    .font(.title3)
                    .foregroundStyle(quantite <= pas ? Color.secondary : Color.blue)
            }
            .buttonStyle(.plain)
            .disabled(quantite <= pas)

            TextField("", value: $quantite,
                      format: .number.precision(.fractionLength(2)))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.center)
                .frame(width: 56)
                .padding(.vertical, 6)
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 8))

            Button {
                quantite += pas
            } label: {
                Image(systemName: "plus.circle.fill")
                    .font(.title3)
                    .foregroundStyle(.blue)
            }
            .buttonStyle(.plain)
        }
    }
}

#Preview {
    LigneLibreFormView(lignes: .constant([]), tauxTVADefaut: 20)
}
