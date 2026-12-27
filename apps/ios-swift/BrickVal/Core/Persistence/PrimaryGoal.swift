import Foundation

enum PrimaryGoal: String, CaseIterable, Identifiable, Sendable {
    case catalog
    case oldBox = "old_box"
    case dealCheck = "deal_check"
    case resell

    var id: Self { self }
}
