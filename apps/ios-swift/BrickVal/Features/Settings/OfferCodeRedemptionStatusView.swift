import SwiftUI

struct OfferCodeRedemptionStatusView: View {
    let state: OfferCodeRedemptionState
    var alignment: HorizontalAlignment = .leading
    let onCheckAccess: () -> Void

    var body: some View {
        switch state {
        case .idle:
            EmptyView()
        case .preparing, .presenting:
            // Apple's form can take many seconds to appear, longest on the first try.
            progress("Opening Apple’s code form…")
        case .confirming:
            progress("Checking your Pro access...")
        case .failed(let message):
            VStack(alignment: alignment, spacing: 8) {
                Text(message)
                    .font(.footnote)
                    .multilineTextAlignment(alignment == .center ? .center : .leading)
                    .foregroundStyle(.secondary)

                Button("Check access", action: onCheckAccess)
                    .font(.subheadline.weight(.semibold))
            }
            .frame(maxWidth: .infinity, alignment: Alignment(horizontal: alignment, vertical: .center))
        }
    }

    private func progress(_ text: LocalizedStringKey) -> some View {
        HStack(spacing: 8) {
            ProgressView()
                .controlSize(.small)
            Text(text)
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, alignment: Alignment(horizontal: alignment, vertical: .center))
    }
}
