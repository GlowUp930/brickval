import AuthenticationServices
import ClerkKitUI
import PostHog
import SwiftUI

struct ClerkAccountContentView: View {
    @Environment(CollectionStore.self) private var collection
    @Environment(\.appSDKCoordinator) private var coordinator
    @Environment(\.authorizationController) private var appleSignIn
    @State private var deletion = AccountDeletionModel()

    var body: some View {
        Group {
            if coordinator?.signedInUserID == nil {
                BrickValueAuthView(isDismissible: false)
            } else {
                VStack(spacing: 0) {
                    if let email = coordinator?.signedInEmail {
                        ownAccount(email)
                            .disabled(deletion.isBusy)
                    } else {
                        UserProfileView(isDismissible: false)
                            .disabled(deletion.isBusy)
                    }
                    Button("Delete Brickvalue account", role: .destructive) {
                        Task { await deletion.start { try await coordinator?.usesApple() ?? false } }
                    }
                    .disabled(deletion.isBusy)
                    .padding()
                }
            }
        }
        .navigationTitle("Manage Account")
        .interactiveDismissDisabled(deletion.isBusy)
        .confirmationDialog(
            deletion.question == .deleteWithoutApple ? "Apple didn’t confirm" : "Permanently delete your account?",
            isPresented: Binding(get: { deletion.question != nil }, set: { if !$0 { deletion.question = nil } }),
            titleVisibility: .visible,
            presenting: deletion.question
        ) { question in
            Button("Delete account", role: .destructive) {
                Task { await deletion.confirm(question, askApple: askApple, delete: deleteAccount) }
            }
        } message: { question in
            switch question {
            case .delete:
                Text("This removes your Brickvalue account and local collection. This cannot be undone.")
            case .deleteWithApple:
                Text("This removes your Brickvalue account and local collection. This cannot be undone.")
                    + Text(verbatim: "\n\n") + Text("Apple will ask you to sign in one last time.")
            case .deleteWithoutApple:
                Text("You can still delete your account. Then open Settings, tap your name, tap Sign in with Apple and remove BrickValue there.")
            }
        }
        .alert("Manage Account", isPresented: Binding(
            get: { deletion.problem != nil },
            set: { if !$0 { deletion.problem = nil } }
        )) {
            Button("OK", role: .cancel) { deletion.problem = nil }
        } message: {
            Text(deletion.problem ?? BrickValLocalization.localized("Try again"))
        }
    }

    private func ownAccount(_ email: String) -> some View {
        VStack(alignment: .leading, spacing: BrickValStyle.Primitive.space12) {
            VStack(alignment: .leading, spacing: BrickValStyle.Primitive.space4) {
                Text("Signed in as")
                    .font(.subheadline)
                    .foregroundStyle(BrickValStyle.Semantic.textSecondary)
                Text(verbatim: email)
                    .font(.headline)
                    .postHogMask()
            }
            .accessibilityElement(children: .combine)
            Button("Sign out") { Task { await coordinator?.signOut() } }
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(BrickValStyle.Semantic.surfaceMuted, in: .rect(cornerRadius: BrickValStyle.Primitive.radius16))
                .accessibilityIdentifier("account.signOut")
        }
        .padding(BrickValStyle.Primitive.space20)
    }

    /// A fresh code from Apple's sheet. The server needs one to cancel Apple's permission.
    private func askApple() async throws -> String {
        let request = ASAuthorizationAppleIDProvider().createRequest()
        guard case .appleID(let credential) = try await appleSignIn.performRequest(request),
              let code = credential.authorizationCode else { throw ASAuthorizationError(.failed) }
        return String(decoding: code, as: UTF8.self)
    }

    private func deleteAccount(appleCode: String?) async throws {
        guard let coordinator, let userID = coordinator.signedInUserID,
              collection.ownerKey == CollectionRepository.key(userID) else { return }
        let deletingCollection = collection
        try await coordinator.apiClient.deleteAccount(appleCode)
        // A confirmed deletion must finish cleanup even if signing out fails.
        // The store persists a cleanup marker if the disk write is interrupted.
        do { try await deletingCollection.clearForAccountDeletion() }
        catch { deletion.problem = BrickValLocalization.localized("Account deleted. Reopen the app to finish removing local data.") }
        if coordinator.signedInUserID == userID { await coordinator.signOut() }
    }
}
