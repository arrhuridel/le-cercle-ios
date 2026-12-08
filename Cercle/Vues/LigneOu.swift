import SwiftUI

// La même ligne partout (08/12/2026, choisie sur images) : un nom, un montant, une barre et, quand c'est utile,
// un trait (là où il faudrait en être aujourd'hui) et un mot qui dit si ça va.

extension OuJenSuis.Ton {
    var couleur: Color {
        switch self {
        case .neutre: .secondary
        case .bon: .positif
        case .alerte: .alerte
        case .depasse: .negatif
        }
    }
}

struct LigneOu: View {
    let nom: String
    let droite: String
    /// De 0 à 1.
    var part: Double
    var repere: Double? = nil
    var mot: String = ""
    var ton: OuJenSuis.Ton = .neutre
    var couleur: Color = .primary
    var chevron = false
    var rouge = false
    var marge: CGFloat = 11
    @Environment(\.arrive) var arrive   // pas « private » : la vue est créée avec des arguments

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 8) {
                Text(nom).lineLimit(1)
                Spacer(minLength: 8)
                Text(droite).fontWeight(.semibold).monospacedDigit().lineLimit(1)
                    .foregroundStyle(rouge ? Color.negatif : .primary)
                if chevron { Chevron() }
            }
            Jauge(part: arrive ? part * 100 : 0, couleur: couleur, repere: repere.map { $0 * 100 }, hauteur: 10)
                .animation(.spring(duration: 0.8, bounce: 0.15), value: arrive)
            if !mot.isEmpty { Text(mot).font(.footnote).foregroundStyle(ton.couleur) }
        }
        .padding(.vertical, marge)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// La ligne d'un budget du plan : dépense (avec le trait d'aujourd'hui) ou argent mis de côté.
struct LigneBudget: View {
    let s: Plan.Suivi
    let temps: OuJenSuis.Temps
    var marge: CGFloat = 11

    var body: some View {
        let nom: String = s.poche.id == "apport" ? "Apport" : s.poche.nom
        if s.poche.epargne {
            let fait: Bool = s.budget - s.dep <= 0.5
            LigneOu(nom: nom, droite: fait ? "fait" : "encore \(Fmt.eur(s.budget - s.dep, 0))",
                    part: s.budget > 0 ? s.dep / s.budget : 0,
                    mot: "\(Fmt.eur(max(s.dep, 0), 0)) mis de côté sur \(Fmt.eur(s.budget, 0))",
                    ton: fait ? .bon : .neutre, couleur: s.poche.couleur, marge: marge)
        } else {
            let trop: Bool = s.budget - s.dep < -0.5
            let repere: Double? = OuJenSuis.attendu(budget: s.budget, fixe: OuJenSuis.fixe(s), temps)
            let v = OuJenSuis.verdict(dep: s.dep, budget: s.budget, repere: repere)
            let couleur: Color = trop ? Color.negatif : v.ton == .alerte ? Color.alerte : s.poche.couleur
            LigneOu(nom: nom, droite: trop ? "−\(Fmt.eur(s.dep - s.budget, 0))" : "reste \(Fmt.eur(max(s.budget - s.dep, 0), 0))",
                    part: trop ? 1 : s.budget > 0 ? s.dep / s.budget : 0, repere: repere, mot: v.mot, ton: v.ton,
                    couleur: couleur, rouge: trop, marge: marge)
        }
    }
}
