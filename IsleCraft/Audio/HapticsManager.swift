import UIKit

@MainActor
public final class HapticsManager {
    public static let shared = HapticsManager()

    private let lightImpact = UIImpactFeedbackGenerator(style: .light)
    private let mediumImpact = UIImpactFeedbackGenerator(style: .medium)
    private let heavyImpact = UIImpactFeedbackGenerator(style: .heavy)
    private let notification = UINotificationFeedbackGenerator()

    private init() {}

    public func trigger(for effect: IsleSoundEffect) {
        switch effect {
        case .woodTap, .cardFlick:
            lightImpact.impactOccurred()
        case .woodBuild, .diceRoll, .harborChime:
            mediumImpact.impactOccurred()
        case .cityUpgrade, .robberHorn:
            heavyImpact.impactOccurred()
        case .victory:
            notification.notificationOccurred(.success)
        case .softError:
            notification.notificationOccurred(.warning)
        }
    }
}
