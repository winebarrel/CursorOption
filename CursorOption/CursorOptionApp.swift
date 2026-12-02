import AppKit
import ServiceManagement
import SwiftUI

// CursorOption: glowing orbs trail the mouse cursor along its path and fire shots
// or lasers to the right, either automatically or on each click. Everything is
// drawn on a transparent, click-through overlay, so it never gets in the way:
// even Destroy Windows only draws over other windows, never touches them.

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let prefs = Preferences()
    private var trail: Trail!
    private var shots = ShotField()
    private var breaker: WindowBreaker!

    private var panel: NSPanel!
    private var overlay: OverlayView!
    private var statusItem: NSStatusItem!
    private var fireModeItems: [NSMenuItem] = []
    private var weaponItems: [NSMenuItem] = []
    private var countItems: [NSMenuItem] = []
    private var missileItem: NSMenuItem!
    private var destroyItem: NSMenuItem!
    private var pauseItem: NSMenuItem!
    private var launchAtLoginItem: NSMenuItem!

    private var timer: Timer?
    private var clickMonitor: Any?
    private var tick = 0
    private var lastFire = -9999 // safely in the past
    private var lastMissile = -9999
    private var paused = false
    /// Set when something changed that the per-tick movement check cannot see
    /// (option count, a cleared field), forcing one sync of the layers.
    private var needsSync = true

    func applicationDidFinishLaunching(_: Notification) {
        trail = Trail(start: NSEvent.mouseLocation)
        setupPanel()
        breaker = WindowBreaker(overlay: overlay)
        setupStatusItem()
        startClickMonitor()
        startTimer()
    }

    // MARK: - Overlay

    /// One click-through panel spanning every screen, above normal windows.
    private func setupPanel() {
        overlay = OverlayView(frame: .zero)

        panel = NSPanel(
            contentRect: screensFrame(),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .statusBar
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.contentView = overlay
        layoutPanel()
        panel.orderFrontRegardless()

        NotificationCenter.default.addObserver(
            self, selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil
        )
    }

    private func screensFrame() -> NSRect {
        NSScreen.screens.reduce(NSRect.zero) { $0.union($1.frame) }
    }

    private func layoutPanel() {
        let frame = screensFrame()
        panel.setFrame(frame, display: false)
        overlay.frame = NSRect(origin: .zero, size: frame.size)
        overlay.originOffset = frame.origin
        needsSync = true
    }

    @objc private func screensChanged() {
        layoutPanel()
    }

    // MARK: - Menu

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.image = Self.menuBarImage()

        let menu = NSMenu()
        menu.delegate = self

        menu.addItem(.sectionHeader(title: "Fire"))
        fireModeItems = FireMode.allCases.map { mode in
            item(mode.title, #selector(selectFireMode(_:)), represented: mode.rawValue)
        }
        fireModeItems.forEach(menu.addItem)

        menu.addItem(.sectionHeader(title: "Weapon"))
        weaponItems = Weapon.allCases.map { weapon in
            item(weapon.title, #selector(selectWeapon(_:)), represented: weapon.rawValue)
        }
        weaponItems.forEach(menu.addItem)
        missileItem = item("Missile", #selector(toggleMissile))
        menu.addItem(missileItem)

        menu.addItem(.sectionHeader(title: "Windows"))
        destroyItem = item("Destroy Windows", #selector(toggleDestroyWindows))
        menu.addItem(destroyItem)
        menu.addItem(item("Repair Windows", #selector(repairWindows)))

        menu.addItem(.sectionHeader(title: "Options"))
        countItems = (1 ... Tuning.maxOptions).map { n in
            item("\(n)", #selector(selectOptionCount(_:)), represented: n)
        }
        countItems.forEach(menu.addItem)

        menu.addItem(.separator())
        pauseItem = item("Pause", #selector(togglePause))
        pauseItem.keyEquivalent = "p"
        menu.addItem(pauseItem)
        launchAtLoginItem = item("Launch at Login", #selector(toggleLaunchAtLogin))
        menu.addItem(launchAtLoginItem)

        menu.addItem(.separator())
        menu.addItem(item("About CursorOption", #selector(showAbout)))
        // Target NSApp, not self: AppDelegate does not implement terminate:, so a
        // self target would leave the item auto-disabled (greyed out).
        let quit = NSMenuItem(title: "Quit CursorOption", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
        menu.addItem(quit)

        statusItem.menu = menu
        refreshMenu()
    }

    private func item(_ title: String, _ action: Selector, represented: Any? = nil) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.representedObject = represented
        return item
    }

    private func refreshMenu() {
        for item in fireModeItems {
            item.state = item.representedObject as? String == prefs.fireMode.rawValue ? .on : .off
        }
        for item in weaponItems {
            item.state = item.representedObject as? String == prefs.weapon.rawValue ? .on : .off
        }
        missileItem.state = prefs.missile ? .on : .off
        destroyItem.state = prefs.destroyWindows ? .on : .off
        for item in countItems {
            item.state = item.representedObject as? Int == prefs.optionCount ? .on : .off
        }
        pauseItem.state = paused ? .on : .off
        launchAtLoginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }

    @objc private func selectFireMode(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let mode = FireMode(rawValue: raw) else { return }
        prefs.fireMode = mode
        refreshMenu()
    }

    @objc private func selectWeapon(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let weapon = Weapon(rawValue: raw) else { return }
        prefs.weapon = weapon
        refreshMenu()
    }

    @objc private func toggleMissile() {
        prefs.missile.toggle()
        refreshMenu()
    }

    @objc private func toggleDestroyWindows() {
        prefs.destroyWindows.toggle()
        if !prefs.destroyWindows {
            repairWindows()
        }
        refreshMenu()
    }

    /// Clear all damage. The windows were never touched, so this is all it takes.
    @objc private func repairWindows() {
        breaker.repair()
    }

    @objc private func selectOptionCount(_ sender: NSMenuItem) {
        guard let n = sender.representedObject as? Int else { return }
        prefs.optionCount = n
        needsSync = true
        refreshMenu()
    }

    /// Pausing hides the overlay and stops all work. Resuming gathers the options
    /// at the cursor so they do not jump in from wherever they were left.
    @objc private func togglePause() {
        paused.toggle()
        if paused {
            panel.orderOut(nil)
        } else {
            trail.reset(to: NSEvent.mouseLocation)
            shots.clear()
            repairWindows()
            needsSync = true
            panel.orderFrontRegardless()
        }
        refreshMenu()
    }

    @objc private func toggleLaunchAtLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            NSLog("CursorOption: failed to toggle launch at login: \(error)")
        }
        refreshMenu()
    }

    @objc private func showAbout() {
        NSApp.activate(ignoringOtherApps: true)
        NSApp.orderFrontStandardAboutPanel(nil)
    }

    /// A template glyph of three orbs trailing off to the left.
    private static func menuBarImage() -> NSImage {
        let img = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSColor.black.setFill()
            NSBezierPath(ovalIn: NSRect(x: 10, y: 5, width: 8, height: 8)).fill()
            NSBezierPath(ovalIn: NSRect(x: 4.5, y: 6.5, width: 5, height: 5)).fill()
            NSBezierPath(ovalIn: NSRect(x: 0.5, y: 7.5, width: 3, height: 3)).fill()
            return true
        }
        img.isTemplate = true
        img.accessibilityDescription = "CursorOption"
        return img
    }
}

// MARK: - Firing and animation

extension AppDelegate {
    /// Mouse-down events in other apps. A global monitor for mouse events needs no
    /// Accessibility permission; it only observes, so the click still goes through.
    private func startClickMonitor() {
        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.handleClick()
            }
        }
    }

    /// A click fires one volley of the main weapon, plus missiles if they are on.
    private func handleClick() {
        guard !paused, prefs.fireMode == .click else { return }
        fire()
        if prefs.missile {
            fireMissiles()
        }
    }

    private var optionPositions: [CGPoint] {
        (0 ..< prefs.optionCount).map(trail.position(ofOption:))
    }

    private func fire() {
        shots.fire(prefs.weapon, from: optionPositions, bounds: panel.frame)
        lastFire = tick
    }

    /// Each missile dives toward the bottom of the screen its option is over.
    private func fireMissiles() {
        let fallback = NSScreen.main?.frame ?? panel.frame
        let muzzles = optionPositions.map { p in
            (point: p, screen: NSScreen.screens.first { $0.frame.contains(p) }?.frame ?? fallback)
        }
        shots.fireMissiles(from: muzzles)
        lastMissile = tick
    }

    private func startTimer() {
        // Target/selector Timer: it fires on the run loop it is scheduled on (main),
        // so onTick stays on the MainActor without an unchecked assumeIsolated.
        let timer = Timer(timeInterval: 1.0 / 60.0, target: self,
                          selector: #selector(onTick), userInfo: nil, repeats: true)
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    @objc private func onTick() {
        guard !paused else { return }
        tick += 1

        let moved = trail.record(NSEvent.mouseLocation)

        if prefs.fireMode == .auto {
            let interval = prefs.weapon == .laser ? Tuning.laserInterval : Tuning.shotInterval
            if tick - lastFire >= interval {
                fire()
            }
            if prefs.missile, tick - lastMissile >= Tuning.missileInterval {
                fireMissiles()
            }
        }

        // Nothing to touch when the cursor is still and no shot is in flight.
        let hadShots = !shots.isEmpty
        let hits = advanceShots()
        guard moved || hadShots || needsSync || overlay.hasEffects else { return }
        needsSync = false
        overlay.update(options: optionPositions, shots: shots.shots)
        for hit in hits {
            overlay.explode(at: hit.point)
        }
    }

    /// Move the shots. With Destroy Windows on, they also strike other windows;
    /// the hits are returned to draw explosions.
    private func advanceShots() -> [Hit] {
        guard prefs.destroyWindows else {
            _ = shots.advance()
            return []
        }
        return breaker.advance(&shots, tick: tick)
    }
}

extension AppDelegate: NSMenuDelegate {
    /// Refresh the checkboxes in case the login item was changed elsewhere.
    func menuNeedsUpdate(_: NSMenu) {
        refreshMenu()
    }
}

@main
struct CursorOptionApp: App {
    // The overlay panel and status item are driven from AppDelegate; the adaptor
    // keeps it alive. Menu-bar only via LSUIElement, so no window is needed.
    // swiftlint:disable:next unused_declaration
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}
