import SwiftUI

/// Une carte en verre liquide (API native d'iOS 26).
struct CarteVerre<Contenu: View>: View {
    var espacement: CGFloat = 6
    @ViewBuilder let contenu: Contenu
    var body: some View {
        VStack(alignment: .leading, spacing: espacement) { contenu }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .surface(in: .rect(cornerRadius: 24))
    }
}

/// Le symbole d'un thème dans une pastille teintée.
struct Tuile: View {
    let sc: String
    var taille: CGFloat = 36
    var body: some View {
        let t = Ref.theme(sc)
        Image(systemName: t.symbole)
            .font(.system(size: taille * 0.45, weight: .medium))
            .foregroundStyle(t.teinte)
            .frame(width: taille, height: taille)
            .background(t.teinte.opacity(0.22), in: .rect(cornerRadius: taille * 0.3))
    }
}

struct Pastille: View {
    let symbole: String
    var teinte: Color = .secondary
    var body: some View {
        Image(systemName: symbole)
            .font(.system(size: 16, weight: .medium))
            .foregroundStyle(teinte)
            .frame(width: 36, height: 36)
            .background(teinte.opacity(0.2), in: .rect(cornerRadius: 11))
    }
}

struct TitreSection: View {
    let texte: String
    var action: (String, () -> Void)? = nil
    var body: some View {
        HStack {
            Text(texte.uppercased()).font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            Spacer()
            if let action { Button(action.0, action: action.1).font(.subheadline.weight(.semibold)).tint(.primary) }
        }
        .padding(.horizontal, 6).padding(.top, 14)
    }
}

/// Barre de progression ; le trait blanc `repere` montre où on devrait en être aujourd'hui.
struct Jauge: View {
    let part: Double
    var couleur: Color = .primary
    var repere: Double? = nil
    var hauteur: CGFloat = 8
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(.quaternary)
                Capsule().fill(couleur).frame(width: g.size.width * min(max(part, 0), 100) / 100)
            }
            // En surimpression : le trait dépasse la barre sans la décaler
            .overlay(alignment: .leading) {
                if let repere {
                    Capsule().fill(.white).frame(width: 3, height: hauteur + 8)
                        .background { Capsule().fill(.black).padding(-2) }
                        .offset(x: g.size.width * min(max(repere, 0), 100) / 100 - 1.5)
                }
            }
        }
        .frame(height: hauteur)
        .animation(.smooth(duration: 0.3), value: part)
        .accessibilityHidden(true)
    }
}

struct Kpi: View {
    let titre: String
    let valeur: String
    var sous: String = ""
    var couleur: Color = .primary
    var symbole: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label { Text(titre) } icon: { if let symbole { Image(systemName: symbole) } }
                .font(.footnote).foregroundStyle(.secondary).labelStyle(.titleAndIcon)
            Text(valeur).font(.title3.weight(.bold)).monospacedDigit().foregroundStyle(couleur).minimumScaleFactor(0.7).lineLimit(1)
            if !sous.isEmpty { Text(sous).font(.caption).foregroundStyle(.secondary).lineLimit(2) }
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 92, alignment: .topLeading)
        .surface(in: .rect(cornerRadius: 24))
    }
}

/// Couleurs d'état sourdes (jamais criardes).
extension Color {
    static let positif = Color(red: 0.369, green: 0.902, blue: 0.710)
    static let negatif = Color(red: 1.0, green: 0.412, blue: 0.380)
    static let alerte = Color(red: 1.0, green: 0.663, blue: 0.302)
    static func etat(_ e: Suivi.Etat) -> Color { e == .depasse ? .negatif : e == .alerte ? .alerte : .primary }
}

/// Une ligne d'opération (Activité, groupes, prélèvements).
struct LigneOperation: View {
    let op: Operation
    let magasin: Magasin
    var body: some View {
        HStack(spacing: 12) {
            Tuile(sc: op.sc)
            VStack(alignment: .leading, spacing: 2) {
                Text(op.note.isEmpty ? op.sc : op.note).lineLimit(1)
                HStack(spacing: 4) {
                    if op.partage != nil { Text("Partagé").badge() }
                    if op.source == "auto" { Text("Auto").badge() }
                    if op.statut == "a_verifier" { Text("À vérifier").badge(.alerte) }
                    Text(sousTitre).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            Text(montant.texte).monospacedDigit().fontWeight(.semibold).foregroundStyle(montant.couleur)
        }
        .padding(.vertical, 2)
        // Toute la ligne réagit au toucher, pas seulement le texte (sinon l'espace vide au milieu ne fait rien)
        .contentShape(Rectangle())
    }
    private var sousTitre: String {
        op.cat == .virement ? "\(magasin.nomCompte(op.compte)) → \(magasin.nomCompte(op.vers))" : op.sc + (op.compte.isEmpty ? "" : " · " + magasin.nomCompte(op.compte))
    }
    private var montant: (texte: String, couleur: Color) {
        switch op.cat {
        case .virement:
            if op.vers == "" { return (Fmt.eur(op.montant, signe: true), .positif) }
            if op.compte.isEmpty { return (Fmt.eur(-op.montant, signe: true), .primary) }
            return (Fmt.eur(op.montant), .secondary)
        case .revenu: return (Fmt.eur(op.montant, signe: true), Ref.mouvementsEpargne.contains(op.sc) ? .secondary : .positif)
        case .epargne: return (Fmt.eur(-op.montant, signe: true), .secondary)
        default: return (Fmt.eur(-op.montant, signe: true), .primary)
        }
    }
}

extension Text {
    func badge(_ couleur: Color = .secondary) -> some View {
        self.font(.caption.weight(.semibold)).padding(.horizontal, 6).padding(.vertical, 1)
            .background(couleur.opacity(0.18), in: Capsule()).foregroundStyle(couleur)
    }
}

/// Fond d'écran commun : le dégradé qui dérive, sous un contenu défilant.
/// Grand chiffre (montant principal d'un écran) : sa taille suit le réglage « Taille du texte » de l'iPhone
/// (@ScaledMetric, comme le recommande Apple) et rétrécit plutôt que de déborder.
struct GrandChiffre: ViewModifier {
    @ScaledMetric(relativeTo: .largeTitle) private var taille: CGFloat = 40
    let poids: Font.Weight
    let design: Font.Design
    init(_ taille: CGFloat, poids: Font.Weight, design: Font.Design) { _taille = ScaledMetric(wrappedValue: taille, relativeTo: .largeTitle); self.poids = poids; self.design = design }
    func body(content: Content) -> some View {
        content.font(.system(size: taille, weight: poids, design: design)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
    }
}

extension View {
    func grandChiffre(_ taille: CGFloat, poids: Font.Weight = .semibold, design: Font.Design = .default) -> some View {
        modifier(GrandChiffre(taille, poids: poids, design: design))
    }
}

struct Ecran<Contenu: View>: View {
    @ViewBuilder let contenu: Contenu
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) { contenu }
                .padding(.horizontal, 16).padding(.bottom, 30)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(FondView())
    }
}


/// Verre liquide dont l'opacité se règle (Le Cercle › Opacité du verre) : 0 = verre « clear » d'Apple, transparent ;
/// 100 = presque dépoli (matière floue et voile blanc ajoutés sous le verre).
struct VerreReglable<S: Shape>: ViewModifier {
    let glass: Glass
    let forme: S
    func body(content: Content) -> some View {
        content.glassEffect(glass, in: forme)
    }
}

/// Fond des lignes de liste : un voile clair, le halo de la rubrique reste visible derrière.
let couleurCarte = Color.white.opacity(0.07)

/// Surface des cartes de contenu (identité Onyx, 08/12/2026) : un voile clair et un liseré, qui laissent voir le halo.
/// Le vrai verre liquide est gardé pour les groupes des trois onglets et les commandes : en poser un par jour
/// dans les longues listes alourdirait l'affichage.
struct Surface<S: Shape>: ViewModifier {
    let forme: S
    func body(content: Content) -> some View {
        content
            .background { forme.fill(Color.white.opacity(0.07)) }
            .overlay { forme.stroke(Color.white.opacity(0.14), lineWidth: 1) }
            .contentShape(forme)
    }
}

/// Bandeau d'état en haut des écrans : pas de réseau, session expirée ou échec d'un enregistrement.
/// Rien ne s'affiche quand tout va bien. Toucher le bandeau relance la lecture de la base.
struct BandeauEtat: View {
    @Environment(Magasin.self) private var magasin
    var body: some View {
        if magasin.sessionExpiree {
            ligne("person.crop.circle.badge.exclamationmark", "Ta session a expiré.", "Se reconnecter") { Task { await magasin.deconnecter() } }
        } else if let e = magasin.erreur {
            ligne(magasin.horsLigne ? "wifi.slash" : "exclamationmark.triangle", e, "Réessayer") { Task { await magasin.rafraichir() } }
        }
    }
    private func ligne(_ symbole: String, _ texte: String, _ bouton: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: symbole).foregroundStyle(Color.alerte)
                Text(texte).font(.footnote).lineLimit(2).multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                if magasin.chargement { ProgressView() } else { Text(bouton).font(.footnote.weight(.semibold)) }
            }
            .padding(.horizontal, 16).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .background(Color.alerte.opacity(0.14), in: .rect(cornerRadius: 16))
            .contentShape(.rect(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .disabled(magasin.chargement)
    }
}

/// Touche sur surface simple (pavé numérique, catégories) : pas de verre, juste un éclaircissement quand on appuie.
/// Le verre liquide est gardé pour les commandes principales ; douze verres côte à côte alourdissent l'affichage.
struct StyleTouche: ButtonStyle {
    var active = false
    var rayon: CGFloat = 16
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(Color.white.opacity(configuration.isPressed ? 0.22 : active ? 0.16 : 0.07), in: .rect(cornerRadius: rayon))
            .overlay { if active { RoundedRectangle(cornerRadius: rayon).stroke(.white.opacity(0.35), lineWidth: 1) } }
            .contentShape(.rect(cornerRadius: rayon))
            .animation(.smooth(duration: 0.15), value: configuration.isPressed)
    }
}

extension View {
    func surface<S: Shape>(in forme: S) -> some View { modifier(Surface(forme: forme)) }
    func verre<S: Shape>(_ glass: Glass, in forme: S) -> some View { modifier(VerreReglable(glass: glass, forme: forme)) }
}
