import Foundation

/// « Où j'en suis » (08/12/2026) : le trait et le mot de chaque barre. Mêmes règles que `site_web/web_app/js/ou.js`.
enum OuJenSuis {
    /// Payées en une fois, souvent en début de cycle : elles ne disent rien de la vitesse à laquelle on dépense.
    static let fixes: Set<String> = ["Loyer", "Assurances", "Factures", "Abonnements", "Études", "Frais bancaires"]

    /// Où on en est dans le cycle : jour 11 sur 31.
    struct Temps: Equatable {
        let jour: Int
        let total: Int
        var part: Double { Double(jour) / Double(total) }
    }

    static func temps(debut: String, fin: String, auj: String = J.auj) -> Temps {
        let total: Int = max(J.ecart(debut, fin) + 1, 1)
        return Temps(jour: min(max(J.ecart(debut, auj) + 1, 1), total), total: total)
    }

    enum Ton { case neutre, bon, alerte, depasse }
    struct Verdict {
        let mot: String
        let ton: Ton
    }

    /// Là où on devrait en être (de 0 à 1) : le fixe déjà payé, plus le reste du budget au prorata des jours passés.
    static func attendu(budget: Double, fixe: Double, _ t: Temps) -> Double? {
        guard budget > 0 else { return nil }
        let f: Double = min(max(fixe, 0), budget)
        return (f + (budget - f) * t.part) / budget
    }

    /// Le mot d'un budget de dépense. Une petite avance (5 points) reste « dans les temps ».
    static func verdict(dep: Double, budget: Double, repere: Double?) -> Verdict {
        if budget - dep < -0.5 { return Verdict(mot: "Dépassé de \(Fmt.eur(dep - budget, 0))", ton: .depasse) }
        guard let repere, budget > 0 else {
            return Verdict(mot: "\(Fmt.eur(max(dep, 0), 0)) dépensés sur \(Fmt.eur(budget, 0))", ton: .neutre)
        }
        return dep / budget > repere + 0.05 ? Verdict(mot: "Tu dépenses trop vite", ton: .alerte)
                                            : Verdict(mot: "Dans les temps", ton: .bon)
    }

    /// Ce qui est déjà parti en dépenses fixes dans une poche du plan.
    static func fixe(_ s: Plan.Suivi) -> Double {
        s.lignes.filter { fixes.contains($0.sc) }.reduce(0) { $0 + $1.montant }
    }
}
