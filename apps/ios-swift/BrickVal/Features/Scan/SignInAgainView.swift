import SwiftUI

/// Takes the camera's place when a Pro member's sign-in has run out.
struct SignInAgainView: View {
    @Environment(\.appSDKCoordinator) private var coordinator
    @State private var showsAccount = false

    var body: some View {
        ContentUnavailableView {
            Label("Sign in to keep scanning", systemImage: "person.crop.circle")
        } description: {
            Text("Your Pro plan and collection are still here. Use the same account as before.")
        } actions: {
            Button("Sign In") {
                coordinator?.hangDiagnostics.request(.account, from: .accessGate, includesAuthentication: true)
                showsAccount = true
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .accessibilityIdentifier("scanner.signInAgain")
        }
        .background(BrickValStyle.Semantic.canvas.ignoresSafeArea())
        .sheet(isPresented: $showsAccount) {
            NavigationStack { AccountView() }
        }
    }
}
