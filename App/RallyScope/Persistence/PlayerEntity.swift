import Foundation
import SwiftData
import RallyScopeCore

@Model
final class PlayerEntity {
    @Attribute(.unique) var id: UUID
    var name: String
    var handednessRaw: String
    var isMe: Bool
    var createdAt: Date

    init(id: UUID = UUID(), name: String, handedness: Handedness = .right, isMe: Bool = false) {
        self.id = id
        self.name = name
        self.handednessRaw = handedness.rawValue
        self.isMe = isMe
        self.createdAt = Date()
    }

    var handedness: Handedness {
        get { Handedness(rawValue: handednessRaw) ?? .right }
        set { handednessRaw = newValue.rawValue }
    }

    var asDomain: Player {
        Player(id: id, name: name, handedness: handedness, isMe: isMe)
    }
}
