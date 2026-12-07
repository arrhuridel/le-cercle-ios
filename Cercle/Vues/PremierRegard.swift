import SwiftUI

// Premier regard (08/12/2026, même choix que la web app 4.0) : chaque onglet montre un seul grand chiffre et un seul
// visuel. Tout le reste est à un toucher : on touche un élément, ou le bouton rond « ··· » en haut à droite.

/// Les pages ouvertes depuis les trois onglets (le détail d'une poche passe par son identifiant en texte).
enum PagePremier: Hashable {
    case detail, avenir, abonnements, operations, tousComptes, cercle, reglages, donnees
    case analyses, depenses, epargne
    case theme(String)
    case historique(CompteV3)
}

private struct DestinationsPremier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .navigationDestination(for: String.self) { id in PocheDetailView(id: id) }
            .navigationDestination(for: PagePremier.self) { p in PageOuverte(page: p) }
    }
}

private struct PageOuverte: View {
    let page: PagePremier
    var body: some View {
        switch page {
        case .detail: DetailAccueilView()
        case .avenir: AVenirView()
        case .abonnements: AbonnementsView()
        case .operations: ActiviteView()
        case .tousComptes: TousComptesView()
        case .cercle: CercleView()
        case .reglages: MonEspaceView()
        case .donnees: DonneesView()
        case .analyses: AnalysesView()
        case .depenses: DepensesDetail()
        case .epargne: EpargneComptesView()
        case .theme(let sc): ThemePeriodeView(sc: sc)
        case .historique(let c): HistoriqueCompteView(compte: c)
        }
    }
}

/// En haut d'un onglet : la période, et un seul bouton rond qui range tout le reste.
private struct EnTetePremier<Periode: View>: View {
    @Environment(Magasin.self) var magasin
    @AppStorage("masque") var masque = false   // pas « private » : la vue est créée avec des arguments
    let aller: (PagePremier) -> Void
    @ViewBuilder let periode: Periode

    var body: some View {
        HStack {
            periode.font(.callout.weight(.light)).foregroundStyle(.secondary)
            Spacer()
            Menu { contenu } label: {
                Image(systemName: "ellipsis").font(.body.weight(.medium)).frame(width: 44, height: 44).contentShape(.circle)
            }
            .buttonStyle(.plain)
            .verre(.regular.interactive(), in: .circle)
            .accessibilityLabel("Plus")
        }
    }

    @ViewBuilder private var contenu: some View {
        Section {
            Button("Prélèvements à venir", systemImage: "calendar.badge.clock") { aller(.avenir) }
            Button("Abonnements", systemImage: "repeat") { aller(.abonnements) }
            Button("Toutes les opérations", systemImage: "list.bullet") { aller(.operations) }
            Button("Tous les comptes et livrets", systemImage: "building.columns") { aller(.tousComptes) }
            Button("Le Cercle (dépenses à plusieurs)", systemImage: "person.2") { aller(.cercle) }
        }
        Section {
            Button("Synchroniser mes banques", systemImage: "arrow.triangle.2.circlepath") { Task { await magasin.synchroniserBanques() } }
                .disabled(magasin.synchro == .enCours || magasin.etat != .connecte)
            Toggle(isOn: $masque) { Label("Masquer les montants", systemImage: "eye.slash") }
            Button("Réglages", systemImage: "gearshape") { aller(.reglages) }
        }
    }
}

/// Les messages qui comptent (hors ligne, session expirée, synchro en cours, démo). Rien quand tout va bien.
private struct MessagesPremier: View {
    @Environment(Magasin.self) private var magasin
    var body: some View {
        BandeauEtat()
        BandeauSynchro()
        if magasin.etat == .demo { Text("Mode démo : données inventées").badge(.alerte) }
    }
}

/// Le très grand chiffre fin : son libellé au-dessus, une précision en dessous.
private struct HerosPremier: View {
    let libelle: String
    let montant: String
    var sous: String = ""
    var rouge = false
    var body: some View {
        VStack(spacing: 6) {
            Text(libelle).font(.title3.weight(.light)).foregroundStyle(.secondary)
            Text(montant).grandChiffre(84, poids: .thin, design: .default)
                .foregroundStyle(rouge ? Color.negatif : .primary)
                .contentTransition(.numericText())
            if !sous.isEmpty { Text(sous).font(.callout.weight(.light)).foregroundStyle(.secondary).multilineTextAlignment(.center) }
        }
        .frame(maxWidth: .infinity)
    }
}

private struct Voir: View {
    let texte: String
    var body: some View {
        HStack(spacing: 4) {
            Text(texte)
            Image(systemName: "chevron.right").font(.caption)
        }
        .font(.subheadline).foregroundStyle(.secondary).frame(minHeight: 44).contentShape(.rect)
    }
}

// MARK: - Accueil : ce qu'il reste, et une barre par budget de dépense

extension VuePlan {
    private var tousLesSuivis: [Plan.Suivi] { (Plan.poches.map(\.id) + [Plan.apport.id]).compactMap { suivis[$0] } }
    /// La paie = le total du plan du mois (épargne et apport compris), comme la web app.
    var paie: Double { tousLesSuivis.reduce(0) { $0 + $1.budget } }
    var postesDepense: [Plan.Suivi] { tousLesSuivis.filter { !$0.poche.epargne } }
    var depense: Double { postesDepense.reduce(0) { $0 + $1.dep } }
    var resteDeLaPaie: Double { paie - depense }
}

extension Magasin {
    /// Sans salaire repéré, le cycle est le mois : on ne parle pas de « paie ».
    var cycleDePaie: Bool { memo("cycleDePaie") { tableau(mode: .paie).per.mode == .paie } }
}

struct AccueilView: View {
    var montants = SuiviMontantsPlan()
    @Environment(Magasin.self) private var magasin
    @AppStorage("masque") private var masque = false
    @State private var chemin = NavigationPath()

    var body: some View {
        let _ = masque
        NavigationStack(path: $chemin) {
            VStack(spacing: 10) {
                EnTetePremier(aller: { chemin.append($0) }) { Text(periode) }
                MessagesPremier()
                if magasin.ops.isEmpty { bienvenue } else { contenu }
            }
            .padding(.horizontal, 20).padding(.top, 4).padding(.bottom, 12)
            .background(FondView())
            .toolbar(.hidden, for: .navigationBar)
            .sensoryFeedback(.selection, trigger: masque)
            .modifier(DestinationsPremier())
        }
    }

    private var periode: String {
        let rr = magasin.resteReel
        return "Du \(J.court(rr.debut)) au \(J.court(rr.fin))"
    }

    private var contenu: some View {
        let v: VuePlan = magasin.plan
        return VStack(spacing: 0) {
            Spacer(minLength: 8)
            NavigationLink(value: PagePremier.detail) { heros(v) }
                .buttonStyle(.plain)
                .accessibilityHint("Ouvre le détail")
            Spacer(minLength: 8)
            VStack(spacing: 18) {
                ForEach(v.postesDepense.filter { $0.budget > 0 }) { s in
                    NavigationLink(value: s.poche.id) { barre(s) }.buttonStyle(.plain)
                }
            }
            .padding(.bottom, 8)
        }
    }

    private func heros(_ v: VuePlan) -> some View {
        let rr = magasin.resteReel
        let avecPlan: Bool = v.paie > 0
        let reste: Double = v.resteDeLaPaie
        let trop: Bool = avecPlan && reste < -0.5
        let valeur: Double = avecPlan ? (trop ? -reste : max(reste, 0)) : rr.solde
        let jours: Int = rr.restants
        let quand: String = "\(magasin.cycleDePaie ? "paie" : "fin du mois") dans \(jours) jour\(jours > 1 ? "s" : "")"
        let parJour: String = Fmt.eur((valeur / Double(max(jours, 1))).rounded(.down), 0)
        let sous: String = avecPlan && !trop ? "\(parJour) par jour · \(quand)" : quand
        let libelle: String = !avecPlan ? "Sur ton compte" : trop ? "Dépassé de" : "Il te reste"
        return VStack(spacing: 4) {
            HerosPremier(libelle: libelle, montant: Fmt.eur(valeur, 0), sous: sous, rouge: trop || valeur < 0)
            Voir(texte: "Voir le détail")
        }
        .contentShape(.rect)
    }

    /// La barre se remplit avec ce qui est dépensé ; budget dépassé : elle est entièrement rouge.
    private func barre(_ s: Plan.Suivi) -> some View {
        let trop: Bool = s.reste < -0.5
        let part: Double = trop ? 100 : s.budget > 0 ? s.dep / s.budget * 100 : 0
        let droite: String = trop ? "\(Fmt.eur(-s.reste, 0)) de trop" : "reste \(Fmt.eur(max(s.reste, 0), 0))"
        return VStack(spacing: 9) {
            HStack(alignment: .firstTextBaseline) {
                Text(s.poche.nom).font(.title3)
                Spacer()
                Text(droite).font(.body.weight(.medium)).monospacedDigit().foregroundStyle(trop ? Color.negatif : .primary)
            }
            Jauge(part: part, couleur: trop ? .negatif : s.poche.couleur, hauteur: 8)
        }
        .frame(minHeight: 44)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    private var bienvenue: some View {
        VStack(spacing: 14) {
            Spacer()
            Text("Bienvenue").font(.system(size: 44, weight: .thin))
            Text("Ajoute tes opérations avec le bouton + pour voir ce qu'il te reste.")
                .font(.callout.weight(.light)).foregroundStyle(.secondary).multilineTextAlignment(.center)
            NavigationLink(value: PagePremier.donnees) { Voir(texte: "Importer un relevé") }.buttonStyle(.plain)
            Spacer()
        }
    }
}

// MARK: - Dépenses : le total au centre d'un anneau, et les trois plus gros thèmes

private struct Part: Identifiable {
    let nom: String
    let v: Double
    let couleur: Color
    let page: PagePremier
    var id: String { nom }
}

private struct AnneauParts: View {
    let parts: [Part]
    var body: some View {
        let total: Double = max(parts.reduce(0) { $0 + $1.v }, 0.01)
        var debuts: [Double] = []
        var cumul: Double = 0
        for p in parts { debuts.append(cumul); cumul += p.v / total }
        let ecart: Double = parts.count > 1 ? 0.006 : 0
        return ZStack {
            ForEach(Array(parts.enumerated()), id: \.element.id) { i, p in
                Circle()
                    .trim(from: debuts[i], to: debuts[i] + max(p.v / total - ecart, 0.002))
                    .stroke(p.couleur, style: StrokeStyle(lineWidth: 18, lineCap: .butt))
                    .rotationEffect(.degrees(-90))
            }
        }
        .padding(9)
        .accessibilityHidden(true)
    }
}

struct DepensesPremierView: View {
    @Environment(Magasin.self) private var magasin
    @AppStorage("masque") private var masque = false
    @AppStorage("modePeriode") private var modeBrut = Calc.Mode.paie.rawValue
    @State private var chemin = NavigationPath()

    var body: some View {
        let _ = masque
        let t: Tableau = magasin.tableau(mode: Calc.Mode(rawValue: modeBrut) ?? .paie)
        NavigationStack(path: $chemin) {
            VStack(spacing: 8) {
                EnTetePremier(aller: { chemin.append($0) }) { choixPeriode(t) }
                MessagesPremier()
                GeometryReader { g in
                    contenu(t, hauteur: g.size.height)
                }
            }
            .padding(.horizontal, 20).padding(.top, 4).padding(.bottom, 8)
            .background(FondView())
            .toolbar(.hidden, for: .navigationBar)
            .sensoryFeedback(.selection, trigger: modeBrut)
            .modifier(DestinationsPremier())
        }
    }

    private func choixPeriode(_ t: Tableau) -> some View {
        Menu {
            Picker("Période", selection: $modeBrut) {
                Text("Depuis la paie").tag(Calc.Mode.paie.rawValue)
                Text("Mois civil").tag(Calc.Mode.mois.rawValue)
            }
        } label: {
            HStack(spacing: 5) {
                Text("Du \(J.court(t.per.debut)) au \(J.court(t.per.finBudget))")
                Image(systemName: "chevron.down").font(.caption2)
            }
            .frame(minHeight: 44).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Change la période")
    }

    private func parts(_ t: Tableau) -> [Part] {
        let rep = Calc.repartition(t.opsP)
        var l: [Part] = rep.prefix(3).map { x in
            Part(nom: x.sc, v: x.v, couleur: Ref.theme(x.sc).cat == .besoins ? Color.besoins : Color.envies, page: .theme(x.sc))
        }
        let autres: Double = rep.dropFirst(3).reduce(0) { $0 + $1.v }
        if autres > 0 { l.append(Part(nom: "Autres", v: autres, couleur: Color(red: 0.227, green: 0.263, blue: 0.290), page: .operations)) }
        return l
    }

    @ViewBuilder private func contenu(_ t: Tableau, hauteur: CGFloat) -> some View {
        let l: [Part] = parts(t)
        if l.isEmpty {
            Text("Aucune dépense sur cette période").font(.callout.weight(.light)).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            let cote: CGFloat = min(280, max(170, hauteur - CGFloat(l.count) * 48 - 80))
            VStack(spacing: 0) {
                Spacer(minLength: 4)
                NavigationLink(value: PagePremier.depenses) { anneau(l, total: t.b.dep, cote: cote) }
                    .buttonStyle(.plain)
                    .accessibilityHint("Ouvre le détail des dépenses")
                Spacer(minLength: 4)
                ForEach(l) { p in
                    NavigationLink(value: p.page) { ligne(p) }.buttonStyle(.plain)
                }
                NavigationLink(value: PagePremier.analyses) { Voir(texte: "Évolution, règle et abonnements") }
                    .buttonStyle(.plain)
            }
        }
    }

    private func anneau(_ l: [Part], total: Double, cote: CGFloat) -> some View {
        ZStack {
            AnneauParts(parts: l)
            VStack(spacing: 2) {
                Text(Fmt.eur(total, 0)).grandChiffre(cote * 0.2, poids: .thin, design: .default)
                Text("dépensés").font(.callout.weight(.light)).foregroundStyle(.secondary)
            }
            .frame(width: cote - 60)
        }
        .frame(width: cote, height: cote)
        .contentShape(.circle)
    }

    private func ligne(_ p: Part) -> some View {
        HStack(spacing: 12) {
            Circle().fill(p.couleur).frame(width: 10, height: 10)
            Text(p.nom).font(.title3).lineLimit(1)
            Spacer()
            Text(Fmt.eur(p.v, 0)).font(.body.weight(.medium)).monospacedDigit()
        }
        .frame(minHeight: 48)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Comptes : le total, un compte par ligne, puis l'épargne

struct ComptesPremierView: View {
    @Environment(Magasin.self) private var magasin
    @AppStorage("masque") private var masque = false
    @State private var chemin = NavigationPath()

    var body: some View {
        let _ = masque
        let cles: [String] = magasin.comptes
        let total: Double = cles.reduce(0) { $0 + magasin.solde($1) }
        let tous: [CompteV3] = magasin.comptesV3
        let mis: [CompteV3] = tous.filter { $0.type == "Placement" || $0.type == "Livret" }
        NavigationStack(path: $chemin) {
            VStack(spacing: 10) {
                EnTetePremier(aller: { chemin.append($0) }) { Text("Aujourd'hui") }
                MessagesPremier()
                ScrollView {
                    VStack(spacing: 0) {
                        HerosPremier(libelle: "Sur tes comptes", montant: Fmt.eur(total, 0), rouge: total < 0)
                            .padding(.vertical, 30)
                        ForEach(cles, id: \.self) { k in
                            compte(k, tous)
                        }
                        if !mis.isEmpty {
                            Divider().padding(.vertical, 12)
                            NavigationLink(value: PagePremier.epargne) { epargne(mis) }.buttonStyle(.plain)
                        }
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
                .scrollIndicators(.hidden)
            }
            .padding(.horizontal, 20).padding(.top, 4)
            .background(FondView())
            .toolbar(.hidden, for: .navigationBar)
            .modifier(DestinationsPremier())
        }
    }

    @ViewBuilder private func compte(_ k: String, _ tous: [CompteV3]) -> some View {
        let cle: String = k.isEmpty ? "courant" : k
        if let c = tous.first(where: { $0.id == cle }) {
            NavigationLink(value: PagePremier.historique(c)) { ligne(magasin.nomCompte(k), magasin.solde(k)) }
                .buttonStyle(.plain)
        } else {
            ligne(magasin.nomCompte(k), magasin.solde(k))
        }
    }

    private func ligne(_ nom: String, _ montant: Double) -> some View {
        HStack {
            Text(nom).font(.title3).lineLimit(1)
            Spacer()
            Text(Fmt.eur(montant, 0)).font(.body.weight(.medium)).monospacedDigit()
                .foregroundStyle(montant < 0 ? Color.negatif : .primary)
        }
        .frame(minHeight: 56)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    private func epargne(_ mis: [CompteV3]) -> some View {
        let total: Double = mis.reduce(0) { $0 + $1.solde }
        return HStack(spacing: 12) {
            Circle().fill(Color.epargneV3).frame(width: 10, height: 10)
            Text("Épargne").font(.title3)
            Spacer()
            Text(Fmt.eur(total, 0)).font(.body.weight(.medium)).monospacedDigit()
            Chevron()
        }
        .frame(minHeight: 56)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Pages de détail ajoutées

/// Livrets et placements, puis l'épargne mois par mois.
struct EpargneComptesView: View {
    @Environment(Magasin.self) private var magasin
    @AppStorage("masque") private var masque = false

    var body: some View {
        let _ = masque
        let mis: [CompteV3] = magasin.comptesV3.filter { $0.type == "Placement" || $0.type == "Livret" }
        List {
            ForEach(mis) { c in
                NavigationLink(value: PagePremier.historique(c)) {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack { Text(c.nom); Spacer(); Text(Fmt.eur(c.solde, 0)).monospacedDigit().fontWeight(.medium) }
                        if let d = c.detail { Text(d).font(.caption).foregroundStyle(.secondary) }
                    }
                }
                .listRowBackground(couleurCarte)
            }
            NavigationLink("Mois par mois") { EpargneDetail() }.listRowBackground(couleurCarte)
        }
        .scrollContentBackground(.hidden)
        .background(FondView())
        .navigationTitle("Épargne")
    }
}

/// Ce qui doit encore partir du compte courant avant la fin du cycle.
struct AVenirView: View {
    @Environment(Magasin.self) private var magasin
    @AppStorage("masque") private var masque = false

    var body: some View {
        let _ = masque
        let rr: ResteReel = magasin.resteReel
        List {
            if rr.aVenir.isEmpty {
                Text("Aucun prélèvement prévu").foregroundStyle(.secondary).listRowBackground(couleurCarte)
            }
            ForEach(Array(rr.aVenir.enumerated()), id: \.offset) { _, p in
                HStack {
                    VStack(alignment: .leading, spacing: 2) { Text(p.nom); Text("le \(p.detail)").font(.caption).foregroundStyle(.secondary) }
                    Spacer()
                    Text(Fmt.eur(p.montant)).monospacedDigit()
                }
                .listRowBackground(couleurCarte)
            }
            if !rr.aVenir.isEmpty {
                HStack { Text("Total").fontWeight(.semibold); Spacer(); Text(Fmt.eur(rr.totalAVenir)).monospacedDigit().fontWeight(.semibold) }
                    .listRowBackground(couleurCarte)
            }
        }
        .scrollContentBackground(.hidden)
        .background(FondView())
        .navigationTitle("À venir")
    }
}

/// Les dépenses d'un thème sur la période choisie.
struct ThemePeriodeView: View {
    let sc: String
    @Environment(Magasin.self) var magasin
    @AppStorage("masque") var masque = false   // pas « private » : la vue est créée avec des arguments
    @State var ouverte: Operation?

    private var operations: [Operation] {
        magasin.tableau().opsP
            .filter { o in let c = Calc.compense(o); return c.cat.estDepense && c.sc == sc }
            .sorted { $0.date > $1.date }
    }

    var body: some View {
        let _ = masque
        let l: [Operation] = operations
        let total: Double = Calc.repartition(magasin.tableau().opsP).first { $0.sc == sc }?.v ?? 0
        List {
            HerosPremier(libelle: "Dépensé sur la période", montant: Fmt.eur(total, 0))
                .listRowBackground(Color.clear)
            ForEach(l) { o in
                Button { ouverte = o } label: { LigneOperation(op: o, magasin: magasin) }
                    .buttonStyle(.plain)
                    .listRowBackground(couleurCarte)
            }
        }
        .scrollContentBackground(.hidden)
        .background(FondView())
        .navigationTitle(sc)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $ouverte) { DetailOperation(op: $0) }
    }
}
