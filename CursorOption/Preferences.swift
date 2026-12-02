import Foundation

enum FireMode: String, CaseIterable {
    case auto
    case click

    var title: String {
        switch self {
        case .auto: "Auto Fire"
        case .click: "Fire on Click"
        }
    }
}

enum Weapon: String, CaseIterable {
    case normal
    /// A normal shot forward plus a second one diagonally up and to the right.
    case double
    case laser

    var title: String {
        switch self {
        case .normal: "Normal Shot"
        case .double: "Double"
        case .laser: "Laser"
        }
    }
}

/// User choices from the menu bar, persisted in UserDefaults.
@MainActor
final class Preferences {
    private enum Key {
        static let fireMode = "fireMode"
        static let weapon = "weapon"
        static let optionCount = "optionCount"
        static let missile = "missile"
        static let destroyWindows = "destroyWindows"
    }

    var fireMode: FireMode {
        didSet { UserDefaults.standard.set(fireMode.rawValue, forKey: Key.fireMode) }
    }

    var weapon: Weapon {
        didSet { UserDefaults.standard.set(weapon.rawValue, forKey: Key.weapon) }
    }

    var optionCount: Int {
        didSet { UserDefaults.standard.set(optionCount, forKey: Key.optionCount) }
    }

    /// Fire missiles alongside the main weapon.
    var missile: Bool {
        didSet { UserDefaults.standard.set(missile, forKey: Key.missile) }
    }

    /// Shots strike other apps' windows, leaving (purely visual) damage.
    var destroyWindows: Bool {
        didSet { UserDefaults.standard.set(destroyWindows, forKey: Key.destroyWindows) }
    }

    init() {
        let d = UserDefaults.standard
        fireMode = d.string(forKey: Key.fireMode).flatMap(FireMode.init(rawValue:)) ?? .auto
        weapon = d.string(forKey: Key.weapon).flatMap(Weapon.init(rawValue:)) ?? .normal
        let n = d.integer(forKey: Key.optionCount)
        optionCount = (1 ... Tuning.maxOptions).contains(n) ? n : 2
        missile = d.object(forKey: Key.missile) as? Bool ?? true
        destroyWindows = d.bool(forKey: Key.destroyWindows)
    }
}
