import SwiftUI

/// Les halos de l'identité Onyx : une couleur par rubrique.
enum Halo {
    static let accueil = Color(red: 0x17 / 255, green: 0x5C / 255, blue: 0x49 / 255)
    static let depenses = Color(red: 0x41 / 255, green: 0x27 / 255, blue: 0x6B / 255)
    static let comptes = Color(red: 0x17 / 255, green: 0x3D / 255, blue: 0x6E / 255)
    static let bas = Color(red: 0x12 / 255, green: 0x30 / 255, blue: 0x4A / 255)
}

private struct CleHalo: EnvironmentKey {
    static let defaultValue: Color = Halo.accueil
}

extension EnvironmentValues {
    var halo: Color {
        get { self[CleHalo.self] }
        set { self[CleHalo.self] = newValue }
    }
}

/// Fond unique de l'app : noir, avec le halo de la rubrique derrière le grand chiffre. Le verre se lit dessus.
struct FondView: View {
    @Environment(\.halo) private var halo

    var body: some View {
        GeometryReader { g in
            ZStack {
                Color.black
                RadialGradient(colors: [halo, halo.opacity(0)], center: UnitPoint(x: 0.5, y: 0.2),
                               startRadius: 0, endRadius: g.size.width * 0.95)
                RadialGradient(colors: [Halo.bas.opacity(0.55), Halo.bas.opacity(0)], center: UnitPoint(x: 0.5, y: 1),
                               startRadius: 0, endRadius: g.size.width * 0.8)
            }
        }
        .ignoresSafeArea()
    }
}
