import SwiftUI

struct AccountView: View {
    @Environment(\.appSDKCoordinator) private var coordinator

    var body: some View {
        accountContent
            .background(BrickValStyle.Semantic.canvas.ignoresSafeArea())
            .navigationTitle("Manage Account")
            .onAppear { coordinator?.hangDiagnostics.record(.account, .appeared) }
            .onDisappear { coordinator?.hangDiagnostics.record(.account, .disappeared) }
    }

    @ViewBuilder
    private var accountContent: some View {
        if let clerk = coordinator?.clerk {
            ConfiguredAccountView(isSignedIn: coordinator?.signedInUserID != nil)
                .environment(clerk)
        } else {
            ScrollView {
                ContentUnavailableView(
                    "Account configuration missing",
                    systemImage: "person.crop.circle.badge.exclamationmark",
                    description: Text("Collector profile is saved on this device. Sign-in requires the Clerk key.")
                )
                .padding(.vertical, 48)
            }
        }
    }
}

private struct ConfiguredAccountView: View {
    let isSignedIn: Bool

    var body: some View {
        Group {
            if isSignedIn {
                signedInAccountView
            } else {
                signedOutAccountView
            }
        }
    }

    private var signedOutAccountView: some View {
        ClerkAccountContentView()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var signedInAccountView: some View {
        ScrollView {
            VStack(spacing: 0) {
                CollectorProfileEditorView()
                    .padding(.horizontal, BrickValStyle.Primitive.space20)
                    .padding(.top, BrickValStyle.Primitive.space16)
                    .padding(.bottom, BrickValStyle.Primitive.space24)

                Divider()

                ClerkAccountContentView()
                    .padding(.top, BrickValStyle.Primitive.space8)
            }
        }
    }
}
