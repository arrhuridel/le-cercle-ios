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

/// Les pages qui s'ouvrent en grandissant depuis ce qu'on a touché (grand chiffre ou tube).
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
    /// Faux le temps d'un souffle quand on arrive sur une rubrique : les tubes et les barres se remplissent alors.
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

/// Un tube de verre : il contient la part demandée. `repere` trace le trait à atteindre, `trop` le cerne de rouge.
struct Tube: View {
    let part: Double
    let couleur: Color
    var trop = false
    var repere: Double? = nil
    @Environment(\.arrive) private var arrive
    @State private var rempli = false
    @Environment(\.accessibilityReduceMotion) private var calme

    var body: some View {
        GeometryReader { g in
            let large: CGFloat = g.size.width - 10
            let voulu: CGFloat = part > 0.001 ? max(large, (g.size.height - 10) * CGFloat(min(part, 1))) : 0
            ZStack(alignment: .bottom) {
                Color.clear
                Capsule()
                    .fill(LinearGradient(colors: [couleur.opacity(0.72), couleur], startPoint: .top, endPoint: .bottom))
                    .frame(width: large, height: arrive && (rempli || calme) ? voulu : 0)
                    .padding(.bottom, 5)
                if let repere {
                    Rectangle().fill(Color.white.opacity(0.75)).frame(height: 2)
                        .offset(y: -g.size.height * CGFloat(min(max(repere, 0), 1)))
                }
            }
        }
        .glassEffect(.clear, in: .capsule)
        .overlay { if trop { Capsule().stroke(Color.negatif.opacity(0.8), lineWidth: 1.5) } }
        .onAppear { withAnimation(.spring(duration: 0.8, bounce: 0.15).delay(0.1)) { rempli = true } }
        .animation(.spring(duration: 0.8, bounce: 0.15), value: part)
        .animation(.spring(duration: 0.8, bounce: 0.15), value: arrive)
        .accessibilityHidden(true)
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

// MARK: - Accueil : ce qu'il reste, et un tube par budget de dépense

extension VuePlan {
    private var tousLesSuivis: [Plan.Suivi] { (Plan.poches.map(\.id) + [Plan.apport.id]).compactMap { suivis[$0] } }
    /// La paie = le total du plan du mois (épargne et apport compris), comme la web app.
    var paie: Double { tousLesSuivis.reduce(0) { $0 + $1.budget } }
    var postesDepense: [Plan.Suivi] { tousLesSuivis.filter { !$0.poche.epargne } }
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

    private var contenu: some View {
        let v: VuePlan = magasin.plan
        let postes: [Plan.Suivi] = v.postesDepense.filter { $0.budget > 0 }
        return VStack(spacing: 0) {
            Spacer(minLength: 8)
            NavigationLink(value: PagePremier.detail) { heros(v) }
                .buttonStyle(.plain)
                .matchedTransitionSource(id: PagePremier.detail, in: espace)
                .accessibilityHint("Ouvre le détail")
            Spacer(minLength: 16)
            HStack(alignment: .bottom, spacing: 20) {
                ForEach(postes) { s in
                    NavigationLink(value: s.poche.id) { colonne(s) }
                        .buttonStyle(.plain)
                        .matchedTransitionSource(id: s.poche.id, in: espace)
                }
            }
            .frame(maxHeight: 300)
            Spacer(minLength: 8)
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

    /// Le tube contient ce qu'il reste. Budget dépassé : vide, cerné de rouge.
    private func colonne(_ s: Plan.Suivi) -> some View {
        let trop: Bool = s.reste < -0.5
        let part: Double = trop || s.budget <= 0 ? 0 : min(max(s.reste / s.budget, 0), 1)
        let montant: String = trop ? "−\(Fmt.eur(-s.reste, 0))" : Fmt.eur(max(s.reste, 0), 0)
        return VStack(spacing: 8) {
            Tube(part: part, couleur: s.poche.couleur, trop: trop)
                .frame(maxWidth: 76)
            Text(montant).font(.title3.weight(.semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                .foregroundStyle(trop ? Color.negatif : .primary)
            Text(s.poche.nom).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(s.poche.nom) : \(trop ? "\(Fmt.eur(-s.reste, 0)) de trop" : "reste \(montant)")")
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

/// Six colonnes de verre : le mois en cours est plein.
private struct BarresMois: View {
    let points: [PointAnalyse]
    @Environment(\.arrive) private var arrive

    var body: some View {
        let plafond: Double = max(points.map { $0.dep }.max() ?? 0, 1)
        HStack(alignment: .bottom, spacing: 10) {
            ForEach(Array(points.enumerated()), id: \.offset) { i, p in
                VStack(spacing: 8) {
                    GeometryReader { g in
                        let h: CGFloat = max(26, g.size.height * CGFloat(max(p.dep, 0) / plafond))
                        VStack(spacing: 0) {
                            Spacer(minLength: 0)
                            barre(courante: i == points.count - 1)
                                .frame(height: arrive ? h : 26)
                        }
                    }
                    Text(p.libelle).font(.caption).foregroundStyle(i == points.count - 1 ? Color.primary : Color.secondary).lineLimit(1)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(p.libelle) : \(Fmt.eur(p.dep, 0))")
            }
        }
        .animation(.spring(duration: 0.8, bounce: 0.15), value: arrive)
    }

    @ViewBuilder private func barre(courante: Bool) -> some View {
        let forme = RoundedRectangle(cornerRadius: 18)
        if courante {
            forme.fill(Color.envies).shadow(color: Color.envies.opacity(0.5), radius: 12)
        } else {
            forme.fill(Color.white.opacity(0.06)).glassEffect(.clear, in: forme)
        }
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
        let rep = Calc.repartition(t.opsP)
        let libelle: String = t.per.mode == .paie ? "Dépensé depuis la paie" : "Dépensé ce mois-ci"
        return VStack(spacing: 0) {
            NavigationLink(value: PagePremier.depenses) {
                HerosPremier(libelle: libelle, montant: Fmt.eur(t.b.dep, 0), taille: 64).contentShape(.rect)
            }
            .buttonStyle(.plain)
            .matchedTransitionSource(id: PagePremier.depenses, in: espace)
            .accessibilityHint("Ouvre le détail des dépenses")
            BarresMois(points: magasin.bilansAnalyse(.six))
                .frame(minHeight: 90, maxHeight: 240)
                .padding(.vertical, 18)
            Spacer(minLength: 0)
            GroupeVerre {
                ForEach(Array(rep.prefix(3).enumerated()), id: \.offset) { _, x in
                    NavigationLink(value: PagePremier.theme(x.sc)) {
                        LigneVerre(nom: x.sc, valeur: Fmt.eur(x.v, 0),
                                   point: Ref.theme(x.sc).cat == .besoins ? Color.besoins : Color.envies, chevron: false)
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

// MARK: - Comptes : le total, un compte par ligne, puis l'épargne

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
        NavigationStack(path: $chemin) {
            VStack(spacing: 10) {
                EnTetePremier(aller: { chemin.append($0) }) { Text("Aujourd'hui") }
                MessagesPremier()
                ScrollView {
                    VStack(spacing: 0) {
                        HerosPremier(libelle: "Sur tes comptes", montant: Fmt.eur(total, 0), rouge: total < 0, taille: 64)
                            .padding(.vertical, 30)
                        GroupeVerre {
                            ForEach(Array(cles.enumerated()), id: \.element) { i, k in
                                if i > 0 { Divider() }
                                compte(k, tous)
                            }
                        }
                        if !mis.isEmpty {
                            GroupeVerre {
                                NavigationLink(value: PagePremier.epargne) { epargne(mis) }.buttonStyle(.plain)
                            }
                            .padding(.top, 16)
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
        LigneVerre(nom: nom, valeur: Fmt.eur(montant, 0), rouge: montant < 0)
    }

    private func epargne(_ mis: [CompteV3]) -> some View {
        let total: Double = mis.reduce(0) { $0 + $1.solde }
        return LigneVerre(nom: "Épargne", valeur: Fmt.eur(total, 0), point: Color.epargneV3)
    }
}

// MARK: - « Il te reste » : une courbe et trois lignes

/// Plein jusqu'à aujourd'hui, puis en pointillé la pente qui mène à zéro le jour de la fin du cycle.
private struct CourbeReste: View {
    let points: [Double]      // ce qu'il restait chaque soir depuis le début du cycle
    let total: Int            // nombre de jours entre le début et la fin du cycle
    @State private var trace = false
    @Environment(\.accessibilityReduceMotion) private var calme

    var body: some View {
        GeometryReader { g in
            let haut: Double = max(points.max() ?? 1, 1)
            let bas: Double = min(points.min() ?? 0, 0)
            let etendue: Double = max(haut - bas, 1)
            let pas: CGFloat = g.size.width / CGFloat(max(total, 1))
            let marge: CGFloat = 10
            let y: (Double) -> CGFloat = { v in marge + CGFloat((haut - v) / etendue) * (g.size.height - 2 * marge) }
            let places: [CGPoint] = points.enumerated().map { i, v in CGPoint(x: CGFloat(i) * pas, y: y(v)) }
            let fin: CGPoint = places.last ?? CGPoint(x: 0, y: y(0))
            let ligne = Path { p in p.addLines(places) }
            let aire = Path { p in
                p.addLines(places)
                p.addLine(to: CGPoint(x: fin.x, y: g.size.height))
                p.addLine(to: CGPoint(x: 0, y: g.size.height))
                p.closeSubpath()
            }
            ZStack {
                aire.fill(LinearGradient(colors: [Color.besoins.opacity(0.34), Color.besoins.opacity(0)], startPoint: .top, endPoint: .bottom))
                    .opacity(trace || calme ? 1 : 0)
                ligne.trim(from: 0, to: trace || calme ? 1 : 0)
                    .stroke(Color.besoins, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                if (points.last ?? 0) > 0 && points.count <= total {
                    Path { p in
                        p.move(to: fin)
                        p.addLine(to: CGPoint(x: g.size.width, y: y(0)))
                    }
                    .stroke(Color.besoins.opacity(0.8), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [1, 7]))
                    .opacity(trace || calme ? 1 : 0)
                }
                Circle().fill(Color.besoins).frame(width: 13, height: 13)
                    .shadow(color: Color.besoins, radius: 8)
                    .position(fin)
                    .opacity(trace || calme ? 1 : 0)
            }
        }
        .onAppear { withAnimation(.smooth(duration: 0.9).delay(0.2)) { trace = true } }
        .accessibilityElement()
        .accessibilityLabel("Courbe de ce qu'il te restait jour après jour")
    }
}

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
                if e.avecPlan {
                    VStack(spacing: 8) {
                        CourbeReste(points: points(v, rr), total: max(J.ecart(rr.debut, rr.fin), 1))
                            .frame(height: 200)
                        HStack { Text(J.court(rr.debut)); Spacer(); Text(J.court(rr.fin)) }
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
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

    /// La paie moins les dépenses des budgets, jour après jour.
    private func points(_ v: VuePlan, _ rr: ResteReel) -> [Double] {
        var parJour: [String: Double] = [:]
        for s in v.postesDepense {
            for l in s.lignes { parJour[l.date, default: 0] += l.montant }
        }
        var reste: Double = v.paie
        var l: [Double] = []
        var jour: String = rr.debut
        while jour <= J.auj && l.count < 70 {
            reste -= parJour[jour] ?? 0
            l.append(reste)
            jour = J.plus(jour, jours: 1)
        }
        return l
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
