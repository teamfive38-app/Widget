import SwiftUI
import WidgetKit

// Seul point d'appel de l'API WidgetKit non documentée `_clockHandRotationEffect`
// (celle des widgets Horloge) : le système fait tourner la vue en continu,
// sans timeline ni budget de rafraîchissement.
// Si Xcode refuse ce symbole, remplacer ce corps par
// `clockHandRotationEffect(period: .custom(period))` du package ClockHandRotationKit.

extension View {
    /// Rotation horaire continue d'un tour complet toutes les `period` secondes.
    func clockRotation(period: TimeInterval) -> some View {
        _clockHandRotationEffect(.custom(period), in: .current, anchor: .center)
    }
}
