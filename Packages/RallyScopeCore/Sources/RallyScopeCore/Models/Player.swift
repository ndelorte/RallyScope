import Foundation

public enum Handedness: String, Codable, Sendable, CaseIterable, Equatable {
    case right
    case left
}

/// MVP player record. Deliberately minimal — see docs/product-spec.md §4.
public struct Player: Identifiable, Codable, Sendable, Equatable {
    public var id: PlayerID
    public var name: String
    public var handedness: Handedness
    public var isMe: Bool

    public init(
        id: PlayerID = UUID(),
        name: String,
        handedness: Handedness = .right,
        isMe: Bool = false
    ) {
        self.id = id
        self.name = name
        self.handedness = handedness
        self.isMe = isMe
    }
}
