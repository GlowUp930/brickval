import SwiftUI
import UIKit

/// Shows the paywall in its own window, above any sheet. Presented inside the app's window,
/// it was held back by a sheet that was still closing, or left the screen together with one.
@MainActor
final class PaywallPresenter: PaywallPresenting {
    private var window: UIWindow?

    func present(_ model: PaywallModel) -> Bool {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else { return false }

        let language = BrickValLocalization.effectiveLanguage
        let controller = UIHostingController(
            rootView: PaywallView(model: model)
                .environment(\.locale, language.locale)
                .environment(\.layoutDirection, language.isRightToLeft ? .rightToLeft : .leftToRight)
        )
        controller.modalPresentationStyle = .fullScreen
        controller.overrideUserInterfaceStyle = .dark
        controller.view.backgroundColor = UIColor(PaywallStyle.background)

        let base = UIViewController()
        let window = UIWindow(windowScene: scene)
        window.windowLevel = .normal + 1
        window.accessibilityViewIsModal = true
        window.rootViewController = base
        window.makeKeyAndVisible()
        base.present(controller, animated: true)
        self.window = window
        return true
    }

    func dismiss() async {
        guard let window, let base = window.rootViewController else { return }
        self.window = nil
        await withCheckedContinuation { closed in
            base.dismiss(animated: true) { closed.resume() }
        }
        window.isHidden = true
        window.windowScene?.windows.last { !$0.isHidden && $0.windowLevel == .normal }?.makeKey()
    }
}
