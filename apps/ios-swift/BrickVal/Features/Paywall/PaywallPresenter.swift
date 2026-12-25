import SwiftUI
import UIKit

/// Presents from the topmost screen, so the paywall can open over sheets that a
/// SwiftUI cover on the root view could not appear above.
@MainActor
final class PaywallPresenter: PaywallPresenting {
    private weak var controller: UIViewController?

    func present(_ model: PaywallModel) -> Bool {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        guard var top = scene?.keyWindow?.rootViewController else { return false }
        while let next = top.presentedViewController, !next.isBeingDismissed { top = next }

        let language = BrickValLocalization.effectiveLanguage
        let controller = UIHostingController(
            rootView: PaywallView(model: model)
                .environment(\.locale, language.locale)
                .environment(\.layoutDirection, language.isRightToLeft ? .rightToLeft : .leftToRight)
        )
        controller.modalPresentationStyle = .fullScreen
        controller.overrideUserInterfaceStyle = .dark
        controller.view.backgroundColor = UIColor(PaywallStyle.background)
        top.present(controller, animated: true)
        guard controller.presentingViewController != nil else { return false }
        self.controller = controller
        return true
    }

    func dismiss() async {
        guard let presenting = controller?.presentingViewController else { return }
        await withCheckedContinuation { continuation in
            presenting.dismiss(animated: true) { continuation.resume() }
        }
        controller = nil
    }
}
