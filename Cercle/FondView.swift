import SwiftUI

/// Fond unique de l'app : uni et très sombre (#0C0F11), comme la web app (08/12/2026). Rien derrière les chiffres.
struct FondView: View {
    static let fond = Color(red: 0x0C / 255, green: 0x0F / 255, blue: 0x11 / 255)

    var body: some View {
        Self.fond.ignoresSafeArea()
    }
}
