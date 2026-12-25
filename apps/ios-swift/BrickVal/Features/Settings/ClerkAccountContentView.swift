import ClerkKit
import ClerkKitUI
import SwiftUI

struct ClerkAccountContentView: View {
    @Environment(Clerk.self) private var clerk
    @Environment(CollectionStore.self) private var collection
    @Environment(\.appSDKCoordinator) private var coordinator
    @State private var showDeleteConfirmation = false
    @State private var isDeleting = false
    @State private var deletionError: String?

    var body: some View {
        Group {
            if clerk.user == nil {
                BrickValueAuthView(isDismissible: false)
            } else {
                VStack(spacing: 0) {
                    UserProfileView(isDismissible: false)
                        .disabled(isDeleting)
                    Button("Delete Brickvalue account", role: .destructive) {
                        showDeleteConfirmation = true
                    }
                    .disabled(isDeleting)
                    .padding()
                }
            }
        }
        .navigationTitle("Manage Account")
        .interactiveDismissDisabled(isDeleting)
        .confirmationDialog(
            "Permanently delete your account?",
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete account", role: .destructive) {
                Task { await deleteAccount() }
            }
        } message: {
            Text("This removes your Brickvalue account and local collection. This cannot be undone.")
        }
        .alert("Manage Account", isPresented: Binding(
            get: { deletionError != nil },
            set: { if !$0 { deletionError = nil } }
        )) {
            Button("OK", role: .cancel) { deletionError = nil }
        } message: {
            Text(deletionError ?? BrickValLocalization.localized("Try again"))
        }
    }

    private func deleteAccount() async {
        guard !isDeleting, let coordinator, let userID = clerk.user?.id,
              collection.ownerKey == CollectionRepository.key(userID) else { return }
        let deletingCollection = collection
        isDeleting = true
        defer { isDeleting = false }
        do {
            try await coordinator.apiClient.deleteAccount()
        } catch {
            deletionError = error.localizedDescription
            return
        }
        // A confirmed deletion must finish cleanup even if signing out fails.
        // The store persists a cleanup marker if the disk write is interrupted.
        do { try await deletingCollection.clearForAccountDeletion() }
        catch { deletionError = BrickValLocalization.localized("Account deleted. Reopen the app to finish removing local data.") }
        if clerk.user?.id == userID { try? await clerk.auth.signOut() }
    }
}
