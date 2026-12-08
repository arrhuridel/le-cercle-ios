import SwiftUI

// Premier regard (08/12/2026, même choix que la web app 4.0) : chaque onglet montre un seul grand chiffre et un seul
// visuel. Tout le reste est à un toucher : on touche un élément, ou le bouton rond « ··· » en haut à droite.

/// Les pages ouvertes depuis les trois onglets (le détail d'une poche passe par son identifiant en texte).
enum PagePremier: Hashable {
    case detail, plan, compte, avenir, abonnements, operations, tousComptes, cercle, reglages, donnees
    case analyses, depenses, epargne
    case theme(String)
    case historique(CompteV3)
}

/// Les pages qui s'ouvrent en grandissant depuis ce qu'on a touché (grand chiffre ou barre).
private struct DestinationsPremier: ViewModifier {
    let espace: Namespace.ID
    func body(content: Content) -> some View {
        content
            .navigationDestination(for: String.self) { id in
                PocheDetailView(id: id).navigationTransition(.zoom(sourceID: id, in: espace))
            }
            .navigationDestination(for: PagePremier.self) { p in
                if p == .detail || p == .depenses {
                    PageOuverte(page: p).navigationTransition(.zoom(sourceID: p, in: espace))
                } else {
                    PageOuverte(page: p)
                }
            }
    }
}

private struct CleArrive: EnvironmentKey {
    static let defaultValue: Bool = true
}

extension EnvironmentValues {
    /// Faux le temps d'un souffle quand on arrive sur une rubrique : les barres se remplissent alors.
    var arrive: Bool {
        get { self[CleArrive.self] }
        set { self[CleArrive.self] = newValue }
    }
}

/// Arrivée sur une rubrique : le contenu monte en fondu. Rien ne bouge si « Réduire les animations » est activé.
private struct Arrivee: ViewModifier {
    let aLaRacine: Bool
    @State private var vu = false
    @State private var parti = false
    @Environment(\.accessibilityReduceMotion) private var calme

    func body(content: Content) -> some View {
        content
            .environment(\.arrive, vu || calme)
            .opacity(vu || calme ? 1 : 0)
            .offset(y: vu || calme ? 0 : 16)
            // On ne cache rien en partant : si un retour n'est pas signalé, l'écran reste visible (seule l'animation manque).
            .onAppear {
                if parti { parti = false; vu = false }
                Task { @MainActor in withAnimation(.spring(duration: 0.55, bounce: 0.12)) { vu = true } }
            }
            .onDisappear { if aLaRacine { parti = true } }   // pas quand on ouvre un détail : le retour doit retrouver sa place
    }
}

private struct PageOuverte: View {
    let page: PagePremier
    var body: some View {
        switch page {
        case .detail: ResteDeLaPaieView()
        case .plan: DetailAccueilView()
        case .compte: ResteDetailView()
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
            periode.font(.callout).foregroundStyle(.secondary)
            Spacer()
            Menu { contenu } label: {
                Image(systemName: "ellipsis").font(.body.weight(.medium)).frame(width: 44, height: 44).contentShape(.circle)
            }
            .buttonStyle(.plain)
            .verre(.clear.interactive(), in: .circle)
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

/// Le très grand chiffre : son libellé au-dessus, une précision en dessous.
private struct HerosPremier: View {
    let libelle: String
    let montant: String
    var sous: String = ""
    var rouge = false
    var taille: CGFloat = 80
    var body: some View {
        VStack(spacing: 6) {
            if !libelle.isEmpty { Text(libelle).font(.title3).foregroundStyle(.secondary) }
            Text(montant).grandChiffre(taille)
                .foregroundStyle(rouge ? Color.negatif : .primary)
                .contentTransition(.numericText())
            if !sous.isEmpty { Text(sous).font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center) }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// Une ligne d'un groupe de verre.
private struct LigneVerre: View {
    let nom: String
    let valeur: String
    var point: Color? = nil
    var rouge = false
    var chevron = true
    var body: some View {
        HStack(spacing: 12) {
            if let point { Circle().fill(point).frame(width: 10, height: 10) }
            Text(nom).font(.body).lineLimit(1)
            Spacer(minLength: 8)
            Text(valeur).font(.body.weight(.semibold)).monospacedDigit().foregroundStyle(rouge ? Color.negatif : .primary)
            if chevron { Chevron() }
        }
        .frame(minHeight: 54)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// Un groupe de verre arrondi, qui contient des lignes.
private struct GroupeVerre<Contenu: View>: View {
    @ViewBuilder let contenu: Contenu
    var body: some View {
        VStack(spacing: 0) { contenu }
            .padding(.horizontal, 18)
            .background { RoundedRectangle(cornerRadius: 28).fill(Color.white.opacity(0.03)) }
            .glassEffect(.clear, in: .rect(cornerRadius: 28))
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

// MARK: - Accueil : ce qu'il reste, et une barre par budget

extension VuePlan {
    private var tousLesSuivis: [Plan.Suivi] { (Plan.poches.map(\.id) + [Plan.apport.id]).compactMap { suivis[$0] } }
    /// La paie = le total du plan du mois (épargne et apport compris), comme la web app.
    var paie: Double { tousLesSuivis.reduce(0) { $0 + $1.budget } }
    var postesDepense: [Plan.Suivi] { tousLesSuivis.filter { !$0.poche.epargne } }
    var postesDeCote: [Plan.Suivi] { tousLesSuivis.filter { $0.poche.epargne } }
    var depense: Double { postesDepense.reduce(0) { $0 + $1.dep } }
    var resteDeLaPaie: Double { paie - depense }
}

/// Le grand chiffre de l'accueil : ce qu'il reste de la paie, ou le solde du compte quand il n'y a pas de plan.
struct EtatPaie {
    let avecPlan: Bool
    let trop: Bool
    let valeur: Double
    let libelle: String
    var rouge: Bool { trop || valeur < 0 }

    init(_ v: VuePlan, solde: Double) {
        let plan: Bool = v.paie > 0
        let reste: Double = v.resteDeLaPaie
        let depasse: Bool = plan && reste < -0.5
        avecPlan = plan
        trop = depasse
        valeur = plan ? (depasse ? -reste : max(reste, 0)) : solde
        libelle = !plan ? "Sur ton compte" : depasse ? "Dépassé de" : "Il te reste"
    }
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
    @Namespace private var espace

    var body: some View {
        let _ = masque
        NavigationStack(path: $chemin) {
            VStack(spacing: 10) {
                EnTetePremier(aller: { chemin.append($0) }) { Text(periode) }
                MessagesPremier()
                if magasin.ops.isEmpty { bienvenue } else { contenu }
            }
            .padding(.horizontal, 20).padding(.top, 4).padding(.bottom, 12)
            .modifier(Arrivee(aLaRacine: chemin.isEmpty))
            .background(FondView())
            .toolbar(.hidden, for: .navigationBar)
            .sensoryFeedback(.selection, trigger: masque)
            .modifier(DestinationsPremier(espace: espace))
        }
    }

    private var periode: String {
        let rr = magasin.resteReel
        return "Du \(J.court(rr.debut)) au \(J.court(rr.fin))"
    }

    /// Sur un petit iPhone les lignes se resserrent ; on ne fait défiler que si cela ne suffit pas.
    private var contenu: some View {
        ViewThatFits(in: .vertical) {
            budgets(marge: 10)
            budgets(marge: 6)
            ScrollView { budgets(marge: 6) }.scrollIndicators(.hidden)
        }
    }

    private func budgets(marge: CGFloat) -> some View {
        let v: VuePlan = magasin.plan
        let rr: ResteReel = magasin.resteReel
        let temps = OuJenSuis.temps(debut: rr.debut, fin: rr.fin)
        let lignes: [Plan.Suivi] = (v.postesDepense + v.postesDeCote).filter { $0.budget > 0 }
        return VStack(spacing: 0) {
            Spacer(minLength: 4)
            NavigationLink(value: PagePremier.detail) { heros(v) }
                .buttonStyle(.plain)
                .matchedTransitionSource(id: PagePremier.detail, in: espace)
                .accessibilityHint("Ouvre le détail")
            Spacer(minLength: 12)
            if !lignes.isEmpty {
                Text("Jour \(temps.jour) sur \(temps.total) · le trait = où tu devrais en être")
                    .font(.footnote).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
                    .padding(.bottom, 8)
                GroupeVerre {
                    ForEach(Array(lignes.enumerated()), id: \.element.id) { i, s in
                        if i > 0 { Divider() }
                        NavigationLink(value: s.poche.id) { LigneBudget(s: s, temps: temps, marge: marge) }
                            .buttonStyle(.plain)
                            .matchedTransitionSource(id: s.poche.id, in: espace)
                    }
                }
            }
            Spacer(minLength: 4)
        }
    }

    private func heros(_ v: VuePlan) -> some View {
        let rr: ResteReel = magasin.resteReel
        let e = EtatPaie(v, solde: rr.solde)
        let jours: Int = rr.restants
        let quand: String = "\(magasin.cycleDePaie ? "paie" : "fin du mois") dans \(jours) jour\(jours > 1 ? "s" : "")"
        let parJour: String = Fmt.eur((e.valeur / Double(max(jours, 1))).rounded(.down), 0)
        let sous: String = e.avecPlan && !e.trop ? "\(parJour) par jour · \(quand)" : quand
        return HerosPremier(libelle: e.libelle, montant: Fmt.eur(e.valeur, 0), sous: sous, rouge: e.rouge)
            .contentShape(.rect)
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

// MARK: - Dépenses : le total, les six derniers mois, les trois plus gros thèmes

/// Une barre par mois : le mois en cours est en couleur.
private struct BarresMois: View {
    let points: [PointAnalyse]
    @Environment(\.arrive) private var arrive

    var body: some View {
        let plafond: Double = max(points.map { $0.dep }.max() ?? 0, 1)
        GroupeVerre {
            VStack(spacing: 0) {
                ForEach(Array(points.enumerated()), id: \.offset) { i, p in
                    let courant: Bool = i == points.count - 1
                    HStack(spacing: 12) {
                        Text(p.libelle).frame(width: 44, alignment: .leading)
                        Jauge(part: arrive ? max(p.dep, 0) / plafond * 100 : 0, couleur: courant ? Color.envies : Color.white.opacity(0.35), hauteur: 10)
                        Text(Fmt.eur(p.dep, 0)).monospacedDigit().frame(width: 76, alignment: .trailing)
                    }
                    .font(.footnote).lineLimit(1).minimumScaleFactor(0.7)
                    .foregroundStyle(courant ? Color.primary : Color.secondary)
                    .frame(minHeight: 28)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(p.libelle) : \(Fmt.eur(p.dep, 0))")
                }
            }
            .padding(.vertical, 8)
        }
        .animation(.spring(duration: 0.8, bounce: 0.15), value: arrive)
    }
}

struct DepensesPremierView: View {
    @Environment(Magasin.self) private var magasin
    @AppStorage("masque") private var masque = false
    @AppStorage("modePeriode") private var modeBrut = Calc.Mode.paie.rawValue
    @State private var chemin = NavigationPath()
    @Namespace private var espace

    var body: some View {
        let _ = masque
        let t: Tableau = magasin.tableau(mode: Calc.Mode(rawValue: modeBrut) ?? .paie)
        NavigationStack(path: $chemin) {
            VStack(spacing: 8) {
                EnTetePremier(aller: { chemin.append($0) }) { choixPeriode(t) }
                MessagesPremier()
                contenu(t)
            }
            .padding(.horizontal, 20).padding(.top, 4).padding(.bottom, 8)
            .modifier(Arrivee(aLaRacine: chemin.isEmpty))
            .background(FondView())
            .toolbar(.hidden, for: .navigationBar)
            .sensoryFeedback(.selection, trigger: modeBrut)
            .modifier(DestinationsPremier(espace: espace))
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

    private func contenu(_ t: Tableau) -> some View {
        ViewThatFits(in: .vertical) {
            resume(t, mois: 6)
            resume(t, mois: 4)
            ScrollView { resume(t, mois: 4) }.scrollIndicators(.hidden)
        }
    }

    private func resume(_ t: Tableau, mois: Int) -> some View {
        let rep = Calc.repartition(t.opsP)
        let plusGros: Double = max(rep.first?.v ?? 0, 1)
        let libelle: String = t.per.mode == .paie ? "Dépensé depuis la paie" : "Dépensé ce mois-ci"
        return VStack(spacing: 0) {
            NavigationLink(value: PagePremier.depenses) {
                HerosPremier(libelle: libelle, montant: Fmt.eur(t.b.dep, 0), taille: 64).contentShape(.rect)
            }
            .buttonStyle(.plain)
            .matchedTransitionSource(id: PagePremier.depenses, in: espace)
            .accessibilityHint("Ouvre le détail des dépenses")
            BarresMois(points: Array(magasin.bilansAnalyse(.six).suffix(mois)))
                .padding(.top, 18).padding(.bottom, 14)
            Spacer(minLength: 0)
            GroupeVerre {
                ForEach(Array(rep.prefix(3).enumerated()), id: \.offset) { _, x in
                    NavigationLink(value: PagePremier.theme(x.sc)) {
                        LigneOu(nom: x.sc, droite: Fmt.eur(x.v, 0), part: x.v / plusGros,
                                couleur: Ref.theme(x.sc).cat == .besoins ? Color.besoins : Color.envies, marge: 9)
                    }
                    .buttonStyle(.plain)
                    Divider()
                }
                NavigationLink(value: PagePremier.analyses) { LigneVerre(nom: "Tout voir", valeur: "") }
                    .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Comptes : le total, puis la part de chaque compte et de l'épargne

struct ComptesPremierView: View {
    @Environment(Magasin.self) private var magasin
    @AppStorage("masque") private var masque = false
    @State private var chemin = NavigationPath()
    @Namespace private var espace

    var body: some View {
        let _ = masque
        let cles: [String] = magasin.comptes
        let total: Double = cles.reduce(0) { $0 + magasin.solde($1) }
        let tous: [CompteV3] = magasin.comptesV3
        let mis: [CompteV3] = tous.filter { $0.type == "Placement" || $0.type == "Livret" }
        let totalMis: Double = mis.reduce(0) { $0 + $1.solde }
        // La barre : la part de chaque ligne dans tout ce qui est affiché
        let positifs: [Double] = cles.map { max(magasin.solde($0), 0.0) }
        let affiche: Double = positifs.reduce(0.0, +) + max(totalMis, 0.0)
        let tout: Double = max(affiche, 1.0)
        NavigationStack(path: $chemin) {
            VStack(spacing: 10) {
                EnTetePremier(aller: { chemin.append($0) }) { Text("Aujourd'hui") }
                MessagesPremier()
                ScrollView {
                    VStack(spacing: 0) {
                        HerosPremier(libelle: "Sur tes comptes", montant: Fmt.eur(total, 0), rouge: total < 0, taille: 64)
                            .padding(.vertical, 30)
                        Text("La barre montre la part de ton argent")
                            .font(.footnote).foregroundStyle(.secondary).padding(.bottom, 8)
                        GroupeVerre {
                            ForEach(Array(cles.enumerated()), id: \.element) { i, k in
                                if i > 0 { Divider() }
                                compte(k, tous, tout: tout)
                            }
                            if !mis.isEmpty {
                                Divider()
                                NavigationLink(value: PagePremier.epargne) {
                                    LigneOu(nom: "Épargne", droite: Fmt.eur(totalMis, 0), part: totalMis / tout,
                                            couleur: .epargneV3, chevron: true, marge: 13)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
                .scrollIndicators(.hidden)
            }
            .padding(.horizontal, 20).padding(.top, 4)
            .modifier(Arrivee(aLaRacine: chemin.isEmpty))
            .background(FondView())
            .toolbar(.hidden, for: .navigationBar)
            .modifier(DestinationsPremier(espace: espace))
        }
    }

    @ViewBuilder private func compte(_ k: String, _ tous: [CompteV3], tout: Double) -> some View {
        let cle: String = k.isEmpty ? "courant" : k
        if let c = tous.first(where: { $0.id == cle }) {
            NavigationLink(value: PagePremier.historique(c)) { ligne(magasin.nomCompte(k), magasin.solde(k), tout, chevron: true) }
                .buttonStyle(.plain)
        } else {
            ligne(magasin.nomCompte(k), magasin.solde(k), tout, chevron: false)
        }
    }

    private func ligne(_ nom: String, _ montant: Double, _ tout: Double, chevron: Bool) -> some View {
        LigneOu(nom: nom, droite: Fmt.eur(montant, 0), part: montant / tout, couleur: Color(red: 0.498, green: 0.784, blue: 1.0),
                chevron: chevron, rouge: montant < 0, marge: 13)
    }
}

// MARK: - « Il te reste » : le temps qui passe face à l'argent dépensé, puis trois lignes

struct ResteDeLaPaieView: View {
    var montants = SuiviMontantsPlan()
    @Environment(Magasin.self) private var magasin
    @AppStorage("masque") private var masque = false

    var body: some View {
        let _ = masque
        let v: VuePlan = magasin.plan
        let rr: ResteReel = magasin.resteReel
        let e = EtatPaie(v, solde: rr.solde)
        return ScrollView {
            VStack(spacing: 22) {
                HerosPremier(libelle: "", montant: Fmt.eur(e.valeur, 0), sous: "jusqu'au \(J.court(rr.fin))", rouge: e.rouge, taille: 64)
                if e.avecPlan { avancee(v, rr) }
                GroupeVerre {
                    NavigationLink(value: PagePremier.plan) { LigneVerre(nom: "Dépensé", valeur: Fmt.eur(max(v.depense, 0), 0)) }
                        .buttonStyle(.plain)
                    Divider()
                    NavigationLink(value: PagePremier.avenir) { LigneVerre(nom: "À prélever", valeur: Fmt.eur(rr.totalAVenir, 0)) }
                        .buttonStyle(.plain)
                    Divider()
                    NavigationLink(value: PagePremier.compte) { LigneVerre(nom: "Sur le compte", valeur: Fmt.eur(rr.solde, 0), rouge: rr.solde < 0) }
                        .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20).padding(.bottom, 20)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(FondView())
        .navigationTitle(e.libelle)
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder private func avancee(_ v: VuePlan, _ rr: ResteReel) -> some View {
        let postes: [Plan.Suivi] = v.postesDepense.filter { $0.budget > 0 }
        let budget: Double = postes.reduce(0) { $0 + $1.budget }
        if budget > 0 {
            let temps = OuJenSuis.temps(debut: rr.debut, fin: rr.fin)
            let dep: Double = postes.reduce(0) { $0 + $1.dep }
            let fixe: Double = postes.reduce(0) { $0 + OuJenSuis.fixe($1) }
            let repere: Double? = OuJenSuis.attendu(budget: budget, fixe: fixe, temps)
            let verdict = OuJenSuis.verdict(dep: dep, budget: budget, repere: repere)
            let couleur: Color = verdict.ton == .depasse ? Color.negatif : verdict.ton == .alerte ? Color.alerte : Color.besoins
            GroupeVerre {
                LigneOu(nom: "Temps passé", droite: "jour \(temps.jour) sur \(temps.total)", part: temps.part, couleur: .white.opacity(0.35))
                Divider()
                LigneOu(nom: "Sur tes budgets", droite: "\(Fmt.eur(max(dep, 0), 0)) sur \(Fmt.eur(budget, 0))", part: dep / budget,
                        repere: repere, mot: verdict.mot, ton: verdict.ton,
                        couleur: couleur)
            }
        }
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
