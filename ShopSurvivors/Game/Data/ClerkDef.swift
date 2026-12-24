import Foundation
import CoreGraphics

enum ClerkType: String, CaseIterable, Identifiable {
    case pitcher
    case closer
    case sprinter
    case upseller

    var id: String { rawValue }

    private struct Stats {
        let spriteName: String
        let moveSpeed: CGFloat
        let maxHP: CGFloat
        /// Budget drained per second while in pitch range of companion.
        let drainPerSecond: CGFloat
        let pitchRadius: CGFloat
        let xpReward: Int
    }

    private static let table: [ClerkType: Stats] = [
        .pitcher:  Stats(spriteName: "clerk_pitcher",  moveSpeed: 70,  maxHP: 30, drainPerSecond: 4,   pitchRadius: 48, xpReward: 3),
        .closer:   Stats(spriteName: "clerk_closer",   moveSpeed: 45,  maxHP: 55, drainPerSecond: 9,   pitchRadius: 42, xpReward: 6),
        .sprinter: Stats(spriteName: "clerk_sprinter", moveSpeed: 110, maxHP: 18, drainPerSecond: 2.5, pitchRadius: 40, xpReward: 2),
        .upseller: Stats(spriteName: "clerk_upseller", moveSpeed: 60,  maxHP: 40, drainPerSecond: 5,   pitchRadius: 55, xpReward: 5),
    ]

    private var stats: Stats { Self.table[self]! }

    var displayName: String {
        switch self {
        case .pitcher: String(localized: "Pitcher", comment: "Clerk type: makes sales pitches")
        case .closer: String(localized: "Closer", comment: "Clerk type: closes deals")
        case .sprinter: String(localized: "Sprinter", comment: "Clerk type: very fast")
        case .upseller: String(localized: "Upseller", comment: "Clerk type: sells add-ons")
        }
    }

    var blurb: String {
        switch self {
        case .pitcher: String(localized: "The most common threat. Never stops pitching.")
        case .closer: String(localized: "Slow and tough, but drains the budget fast.")
        case .sprinter: String(localized: "Very quick and easy to knock out.")
        case .upseller: String(localized: "Drains much more when other clerks are close.")
        }
    }

    var pitchLines: [String] {
        switch self {
        case .pitcher: [String(localized: "50% off!"), String(localized: "Limited time!"), String(localized: "Just looking?")]
        case .closer: [String(localized: "Extended warranty!"), String(localized: "Last one!"), String(localized: "Sign here!")]
        case .sprinter: [String(localized: "Excuse me!"), String(localized: "Flash sale!"), String(localized: "Wait!")]
        case .upseller: [String(localized: "Bundle deal!"), String(localized: "Buy 2 get 1!"), String(localized: "Members save more!")]
        }
    }

    var spriteName: String { stats.spriteName }
    var moveSpeed: CGFloat { stats.moveSpeed }
    var maxHP: CGFloat { stats.maxHP }
    var drainPerSecond: CGFloat { stats.drainPerSecond }
    var pitchRadius: CGFloat { stats.pitchRadius }
    var xpReward: Int { stats.xpReward }

    /// Extra drain multiplier when another clerk is nearby (upseller only).
    var packBonus: CGFloat {
        self == .upseller ? 1.6 : 1.0
    }
}
