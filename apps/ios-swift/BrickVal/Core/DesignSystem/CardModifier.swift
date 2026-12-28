import SwiftUI

struct CardModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding()
            .background(.quaternary, in: .rect(cornerRadius: BrickValStyle.cardRadius))
    }
}

extension View {
    func brickValCard() -> some View { modifier(CardModifier()) }
}

extension View {
    /// iPadOS draws its window buttons over the top left corner of an iPhone app.
    /// A row that starts there moves aside, so its first button can be tapped.
    @ViewBuilder func clearOfWindowControls() -> some View {
        if #available(iOS 26.0, *) {
            containerCornerOffset(.leading, sizeToFit: true)
        } else {
            self
        }
    }
}
