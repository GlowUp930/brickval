import Observation

/// Deleting an account: what to ask, and what happens after a yes.
@Observable
@MainActor
final class AccountDeletionModel {
    enum Question { case delete, deleteWithApple, deleteWithoutApple }

    var question: Question?
    var problem: String?
    private(set) var isBusy = false

    func start(usesApple: () async throws -> Bool) async {
        await run {
            question = try await usesApple() ? .deleteWithApple : .delete
        }
    }

    /// After a yes to `question`. `delete` gets the code from Apple's sheet, if there is one.
    func confirm(_ question: Question, askApple: () async throws -> String, delete: (String?) async throws -> Void) async {
        await run {
            var code: String?
            if question == .deleteWithApple {
                do { code = try await askApple() } catch {
                    // Closing Apple's sheet may mean "stop". Others can't use Apple on this iPhone. So ask.
                    self.question = .deleteWithoutApple
                    return
                }
            }
            do { try await delete(code) } catch let error as APIError where error.code == "apple_not_confirmed" {
                self.question = .deleteWithoutApple
            }
        }
    }

    private func run(_ work: () async throws -> Void) async {
        guard !isBusy else { return }
        isBusy = true
        problem = nil
        defer { isBusy = false }
        do { try await work() } catch { problem = error.localizedDescription }
    }
}
