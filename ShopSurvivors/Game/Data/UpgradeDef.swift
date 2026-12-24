import Foundation

enum UpgradeKind: String, CaseIterable, Identifiable {
    case unlockWeapon
    case weaponLevel
    case moveSpeed
    case couponCooldown
    case willpower
    case budgetRefill

    var id: String { rawValue }

    func title(weapon: WeaponKind? = nil) -> String {
        switch self {
        case .unlockWeapon, .weaponLevel: weapon?.displayName ?? ""
        case .moveSpeed: String(localized: "Sneaker Speed")
        case .couponCooldown: String(localized: "Coupon Printer")
        case .willpower: String(localized: "Iron Willpower")
        case .budgetRefill: String(localized: "Rainy Day Fund")
        }
    }

    func blurb(weapon: WeaponKind? = nil) -> String {
        switch self {
        case .unlockWeapon: weapon?.blurb ?? ""
        case .weaponLevel: String(localized: "More damage and faster attacks")
        case .moveSpeed: String(localized: "+12% move speed")
        case .couponCooldown: String(localized: "LURE recharges 20% faster")
        case .willpower: String(localized: "Clerks drain 15% slower")
        case .budgetRefill: String(localized: "Restore 12% of starting budget")
        }
    }

    func iconName(weapon: WeaponKind? = nil) -> String {
        switch self {
        case .unlockWeapon, .weaponLevel: weapon?.spriteName ?? "coin"
        case .moveSpeed: "icon_speed"
        case .couponCooldown: "coupon"
        case .willpower: "icon_willpower"
        case .budgetRefill: "icon_budget"
        }
    }
}

struct UpgradeOffer: Identifiable, Equatable {
    let id = UUID()
    let kind: UpgradeKind
    var weapon: WeaponKind?
}
