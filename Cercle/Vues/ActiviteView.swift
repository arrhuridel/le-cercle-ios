import SwiftUI

/// Activité : recherche, filtres, opérations groupées par jour avec leur total, suppression d'un glissement.
struct ActiviteView: View {
    @Environment(Magasin.self) private var magasin
    @State private var recherche = ""
    @State private var requete = ""        // la recherche appliquée, 250 ms après la dernière lettre
    @State private var filtre = "Tout"
    @State private var compte: String? = nil
    @State private var mois: String? = nil
    @State private var limite = 150
    @State private var ouverte: Operation?
    @State private var aSupprimer: Operation?

    private let filtres = ["Tout", "Dépenses", "Revenus", "Épargne", "Partagé"]

    private var filtrees: [Operation] {
        let q = requete.sansAccents
        // Le texte cherché de chaque opération est préparé une seule fois (pas à chaque lettre tapée)
        let cles = q.isEmpty ? [:] : magasin.clesRecherche
        return magasin.toutes.filter { o in
            switch filtre {
            case "Dépenses": if !o.cat.estDepense { return false }
            case "Revenus": if !(o.cat == .revenu && !Ref.mouvementsEpargne.contains(o.sc)) { return false }
            case "Épargne": if !(o.cat == .epargne || Ref.mouvementsEpargne.contains(o.sc)) { return false }
            case "Partagé": if o.partage == nil { return false }
            default: break
            }
            if let compte, !(o.compte == compte || (o.cat == .virement && o.vers == compte)) { return false }
            if let mois, !o.date.hasPrefix(mois) { return false }
            return q.isEmpty || (cles[o.id] ?? "").contains(q)
        }
        .sorted { ($0.date, $0.creeLe ?? "") > ($1.date, $1.creeLe ?? "") }
    }

    var body: some View {
        let ops = filtrees
        let jours = Dictionary(grouping: ops.prefix(limite), by: \.date).sorted { $0.key > $1.key }
        let b = Calc.bilan(ops)
        // Pas de NavigationStack ici : l'écran est ouvert depuis l'onglet Comptes, qui a déjà le sien
        Group {
            List {
                Section {
                    Picker("Filtre", selection: $filtre) { ForEach(filtres, id: \.self) { Text($0) } }.pickerStyle(.segmented)
                    // Un seul menu par ligne : dans une liste iPhone, deux boutons sur la même ligne se gênent
                    // (le toucher peut déclencher le mauvais).
                    Menu {
                        Button("Tous les comptes") { compte = nil }
                        ForEach(magasin.comptes, id: \.self) { k in Button("\(magasin.nomCompte(k)) · \(Fmt.eur(magasin.solde(k)))") { compte = k } }
                    } label: {
                        HStack { Label(compte.map { magasin.nomCompte($0) } ?? "Tous les comptes", systemImage: "building.columns"); Spacer(); Image(systemName: "chevron.up.chevron.down").foregroundStyle(.tertiary) }
                            .contentShape(Rectangle())
                    }
                    .font(.subheadline).tint(.primary)
                    Menu {
                        Button("Tous les mois") { mois = nil }
                        ForEach(Calc.moisDerniers(12).reversed()) { m in Button(m.long.capitalizedPremiere) { mois = m.cle } }
                    } label: {
                        HStack { Label(mois.map { m in Calc.moisDerniers(12).first { $0.cle == m }?.long.capitalizedPremiere ?? m } ?? "Tous les mois", systemImage: "calendar"); Spacer(); Image(systemName: "chevron.up.chevron.down").foregroundStyle(.tertiary) }
                            .contentShape(Rectangle())
                    }
                    .font(.subheadline).tint(.primary)
                    HStack {
                        if let compte {
                            totaux("Solde", magasin.solde(compte)); totaux("Entrées", ops.reduce(0) { $0 + max(Calc.effet($1, compte), 0) }); totaux("Sorties", ops.reduce(0) { $0 + max(-Calc.effet($1, compte), 0) })
                        } else {
                            totaux("Revenus", b.rev); totaux("Dépenses", b.dep); totaux("Épargne", b.epa)
                        }
                    }
                }
                .listRowBackground(Color.clear)
                if ops.isEmpty {
                    ContentUnavailableView(requete.isEmpty ? "Aucune opération" : "Aucun résultat", systemImage: "magnifyingglass",
                                           description: Text(requete.isEmpty ? "Rien dans ce filtre pour l'instant." : "Rien ne correspond à cette recherche."))
                        .listRowBackground(Color.clear)
                }
                ForEach(jours, id: \.key) { jour, l in
                    let dep = l.filter { $0.cat.estDepense }.reduce(0) { $0 + $1.montant }
                    Section {
                        ForEach(l) { o in
                            Button { ouverte = o } label: { LigneOperation(op: o, magasin: magasin) }
                                .buttonStyle(.plain)
                                .swipeActions { Button("Supprimer", role: .destructive) { aSupprimer = o } }
                        }
                    } header: {
                        HStack { Text(J.libelleJour(jour)); Spacer(); if dep > 0 { Text(Fmt.eur(-dep, signe: true)).monospacedDigit() } }
                    }
                }
                if ops.count > limite {
                    // La suite se charge toute seule en arrivant en bas de la liste
                    ProgressView().frame(maxWidth: .infinity).listRowBackground(Color.clear).listRowSeparator(.hidden)
                        .id(limite)
                        .onAppear { limite += 200 }
                }
            }
            .scrollContentBackground(.hidden)
            .background(FondView())
            .searchable(text: $recherche, prompt: "Rechercher une note, une catégorie…")
            .task(id: recherche) {
                if recherche.isEmpty { requete = ""; return }
                try? await Task.sleep(for: .milliseconds(250))
                if !Task.isCancelled { requete = recherche }
            }
            .sensoryFeedback(.selection, trigger: filtre)
            .navigationTitle("Opérations")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: ExportCSV(ops: ops, magasin: magasin), preview: SharePreview("Opérations (CSV)")) { Image(systemName: "square.and.arrow.up") }
                }
            }
            .refreshable { await magasin.rafraichir() }
            .sheet(item: $ouverte) { DetailOperation(op: $0) }
            .confirmationDialog("Supprimer cette opération ?", isPresented: Binding(get: { aSupprimer != nil }, set: { if !$0 { aSupprimer = nil } }), titleVisibility: .visible) {
                Button("Supprimer", role: .destructive) { if let o = aSupprimer { Task { await magasin.supprimer(o) } } }
            } message: {
                Text(aSupprimer?.partage != nil ? "Elle vient d'un groupe : l'élément sera retiré du groupe, pour tout le monde." : "Cette opération sera supprimée.")
            }
        }
    }

    private func totaux(_ t: String, _ v: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) { Text(t).font(.caption).foregroundStyle(.secondary); Text(Fmt.eur(v, 0)).font(.headline).monospacedDigit() }
            .frame(maxWidth: .infinity, alignment: .leading).padding(10).surface(in: .rect(cornerRadius: 16))
    }
}

/// Détail d'une opération : modifier, supprimer, voir son origine.
struct DetailOperation: View {
    @Environment(Magasin.self) private var magasin
    @Environment(\.dismiss) private var fermer
    let op: Operation
    @State private var edition = false
    @State private var confirmer = false
    @State private var echec: String?

    /// Certaines listes ouvrent la fiche avec la copie déjà comptée dans sa catégorie : on regarde l'opération d'origine.
    private var estRemboursement: Bool { (magasin.ops.first { $0.id == op.id } ?? op).sc == "Remboursement" }

    private var pourQuoi: Binding<String> {
        Binding(get: { magasin.profil?.reglages?.remboursements?[op.id] ?? "" },
                set: { t in Task { echec = await magasin.rembourse(op.id, pour: t) ? nil : (magasin.erreur ?? "Enregistrement impossible.") } })
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 10) {
                        Tuile(sc: op.sc, taille: 56)
                        Text(Fmt.eur(op.cat == .revenu ? op.montant : -op.montant, signe: op.cat != .virement)).grandChiffre(40, poids: .semibold, design: .default).monospacedDigit()
                        Text(op.note.isEmpty ? op.sc : op.note).font(.headline)
                    }
                    .frame(maxWidth: .infinity)
                }
                .listRowBackground(Color.clear)
                Section {
                    LabeledContent("Date", value: J.libelleJour(op.date))
                    LabeledContent("Catégorie", value: op.sc)
                    if op.cat == .virement {
                        LabeledContent("De", value: magasin.nomCompte(op.compte)); LabeledContent("Vers", value: magasin.nomCompte(op.vers))
                    } else { LabeledContent("Compte", value: magasin.nomCompte(op.compte)) }
                    if let d = op.devise, let m = op.montantDevise { LabeledContent("Montant d'origine", value: "\(Fmt.nombre(m)) \(d)") }
                    if let s = op.source, s != "saisie" { LabeledContent("Origine", value: ["csv": "Relevé importé", "banque": "Banque", "capture": "Capture d'écran", "auto": "Saisie automatique"][s] ?? s) }
                }
                if estRemboursement && op.partage == nil {
                    Section {
                        Picker("Pour quoi ?", selection: pourQuoi) {
                            Text("Rien").tag("")
                            ForEach(Calc.themesRemboursables, id: \.self) { Text($0).tag($0) }
                        }
                        .pickerStyle(.menu).tint(.secondary)
                    } footer: {
                        Text(echec ?? "La somme est retirée des dépenses de cette catégorie.")
                    }
                }
                if op.partage != nil { Section { Text("Cette opération vient d'un groupe du Cercle : modifie-la depuis le groupe.").font(.footnote).foregroundStyle(.secondary) } }
                Section {
                    if op.partage == nil { Button("Modifier") { edition = true } }
                    Button("Supprimer", role: .destructive) { confirmer = true }
                }
            }
            .navigationTitle("Opération").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Fermer") { fermer() } }
            .sheet(isPresented: $edition, onDismiss: { fermer() }) { SaisieView(edition: op) }
            .confirmationDialog("Supprimer cette opération ?", isPresented: $confirmer, titleVisibility: .visible) {
                Button("Supprimer", role: .destructive) { Task { await magasin.supprimer(op); fermer() } }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

/// Export CSV au format du site (point-virgule, virgule décimale), partagé par la feuille iOS.
struct ExportCSV: Transferable {
    let ops: [Operation]
    let noms: [String: String]
    /// Rien n'est calculé à l'affichage de l'écran : le fichier n'est fabriqué qu'au moment du partage.
    @MainActor init(ops: [Operation], magasin: Magasin) {
        self.ops = ops
        var n: [String: String] = [:]
        for k in Set(ops.map(\.compte) + ops.compactMap(\.vers)) { n[k] = magasin.nomCompte(k) }
        noms = n
    }
    /// Un champ avec ; " ou un retour à la ligne est mis entre guillemets, les guillemets sont doublés (norme CSV).
    private static func champ(_ s: String) -> String {
        s.contains(where: { ";\"\n\r".contains($0) }) ? "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : s
    }
    var texte: String {
        var l = ["date;categorie;theme;montant;note;compte;vers_compte"]
        for o in ops {
            let montant = String(format: "%.2f", o.montant).replacingOccurrences(of: ".", with: ",")
            let champs = [o.date, o.cat.rawValue, o.sc, montant, o.note, noms[o.compte] ?? o.compte, o.vers.map { noms[$0] ?? $0 } ?? ""]
            l.append(champs.map(Self.champ).joined(separator: ";"))
        }
        return "\u{feff}" + l.joined(separator: "\r\n")
    }
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { e in Data(e.texte.utf8) }
            .suggestedFileName("le-cercle-operations.csv")
    }
}
