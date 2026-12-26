import AppKit
import ServiceManagement
import SwiftUI

/// How close to the corner the mouse has to be, in points. It starts well before the corner itself,
/// because macOS can have its own action (such as Lock Screen) on the very last pixel.
/// Leaving takes slightly more, so the time doesn't flicker at the edge.
let showWithin: CGFloat = 90
let hideBeyond: CGFloat = 100

func isInCorner(_ mouse: NSPoint, of screen: NSRect, within size: CGFloat) -> Bool {
    mouse.x >= screen.maxX - size && mouse.x <= screen.maxX
        && mouse.y >= screen.minY && mouse.y <= screen.minY + size
}

final class Clock: ObservableObject {
    @Published var text = ""
    @Published var shown = false
    @Published var picking = false
    @Published var theme = Theme(rawValue: UserDefaults.standard.string(forKey: "theme") ?? "") ?? .liquid {
        didSet { UserDefaults.standard.set(theme.rawValue, forKey: "theme") }
    }
    private let formatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = .autoupdatingCurrent
        f.timeStyle = .short // follows the Mac's 12 or 24 hour setting
        f.dateStyle = .none
        return f
    }()

    func refresh() {
        formatter.timeZone = .current
        let now = formatter.string(from: Date())
        guard now != text else { return }
        if text.isEmpty || !(shown || picking) { text = now } else { withAnimation(.spring(response: 0.5, dampingFraction: 0.75)) { text = now } }
    }
}

/// macOS only draws glass with its light and depth in the window being used. The clock never is that window,
/// since it mustn't take the keyboard, so it says it is.
final class ClockPanel: NSPanel {
    override var isKeyWindow: Bool { true }
    override var isMainWindow: Bool { true }
    /// What the glass itself asks. If a future macOS stops asking, the glass is only a little plainer.
    @objc(_hasActiveAppearance) func hasActiveAppearance() -> Bool { true }
}

/// Swells into view and shrinks away again.
struct ClockView: View {
    @ObservedObject var clock: Clock
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        ThemedTime(theme: clock.theme, text: clock.text, moving: clock.shown)
            .scaleEffect(clock.shown || still ? 1 : 0.92)
            .animation(.spring(response: 0.36, dampingFraction: 0.86), value: clock.shown)
            .padding(40)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSWindowDelegate {
    private let clock = Clock()
    private var panel: NSPanel!
    private var host: NSHostingView<ClockView>!
    private var statusItem: NSStatusItem!
    private var loginItem: NSMenuItem!
    private var autoItem: NSMenuItem!
    private let updates = UpdateMenu()
    private var timer: Timer?
    private var shownOn: NSRect?
    private var picker: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        clock.refresh()
        host = NSHostingView(rootView: ClockView(clock: clock))

        panel = ClockPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered, defer: false)
        panel.contentView = host
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        // some games and players fill the screen with a window that sits above even screen savers
        panel.level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()) + 1)
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.alphaValue = 0

        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        let themes = NSMenuItem(title: "Themes…", action: #selector(pickTheme), keyEquivalent: "")
        themes.target = self
        menu.addItem(themes)
        menu.addItem(.separator())
        menu.addItem(updates.status)
        autoItem = NSMenuItem(title: "Update Automatically", action: #selector(toggleAuto), keyEquivalent: "")
        autoItem.target = self
        menu.addItem(autoItem)
        menu.addItem(.separator())
        loginItem = NSMenuItem(title: "Open at Login", action: #selector(toggleLogin), keyEquivalent: "")
        loginItem.target = self
        menu.addItem(loginItem)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Corner Clock",
                                action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.menu = menu
        updates.onReady = { [weak self] ready in
            self?.statusItem.button?.image = NSImage(
                systemSymbolName: ready ? "clock.badge.exclamationmark" : "clock",
                accessibilityDescription: ready ? "Corner Clock, update ready" : "Corner Clock")
        }
        updates.isFree = { [weak self] in
            guard let self else { return true }
            return self.shownOn == nil && !self.clock.picking && NSApp.modalWindow == nil
        }
        updates.start()

        let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.check() }
        }
        timer.tolerance = 0.03
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer

        keepLoginItem()
        if !UserDefaults.standard.bool(forKey: "welcomed") {
            UserDefaults.standard.set(true, forKey: "welcomed")
            RunLoop.main.perform { MainActor.assumeIsolated { self.welcome() } }
        }
    }

    // Opening the app while it already runs shows nothing by itself, so say how it works.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if NSApp.modalWindow == nil { welcome() }
        return false
    }

    private func welcome() {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "Corner Clock is running"
        alert.informativeText = "Move your mouse near the bottom right corner of the screen to see the time. To quit, use the clock in the menu bar."
        alert.showsSuppressionButton = true
        alert.suppressionButton?.title = "Open at login"
        let on = SMAppService.mainApp.status == .enabled
        alert.suppressionButton?.state = on ? .on : .off
        alert.runModal()
        if (alert.suppressionButton?.state == .on) != on { toggleLogin() }
    }

    /// An update is a different app as far as macOS can tell, so ask again if it was on before.
    private func keepLoginItem() {
        let settings = UserDefaults.standard
        guard settings.string(forKey: "version") != Updater.current else { return }
        settings.set(Updater.current, forKey: "version")
        if settings.bool(forKey: "openAtLogin"), SMAppService.mainApp.status != .enabled {
            try? SMAppService.mainApp.register()
        }
    }

    @objc private func pickTheme() {
        if picker == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: ThemePicker(clock: clock)))
            window.title = "Themes"
            window.styleMask = [.titled, .closable, .fullSizeContentView]
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.isMovableByWindowBackground = true
            window.appearance = NSAppearance(named: .darkAqua)
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.center()
            picker = window
        }
        clock.refresh()
        clock.picking = true
        NSApp.activate(ignoringOtherApps: true)
        picker?.makeKeyAndOrderFront(nil)
    }
    func windowWillClose(_ notification: Notification) { clock.picking = false }

    private func check() {
        let mouse = NSEvent.mouseLocation
        if clock.picking { clock.refresh() }
        if let screen = shownOn, isInCorner(mouse, of: screen, within: hideBeyond) {
            clock.refresh()
            place(on: screen)
        } else if let screen = NSScreen.screens.first(where: { isInCorner(mouse, of: $0.frame, within: showWithin) }) {
            shownOn = screen.frame
            clock.refresh()
            place(on: screen.frame)
            panel.orderFrontRegardless()
            clock.shown = true
            fade(to: 1)
        } else if shownOn != nil {
            shownOn = nil
            clock.shown = false
            fade(to: 0)
        }
    }

    private func place(on screen: NSRect) {
        let size = host.fittingSize
        let frame = NSRect(x: (screen.midX - size.width / 2).rounded(),
                           y: (screen.midY - size.height / 2).rounded(),
                           width: size.width, height: size.height)
        if panel.frame != frame { panel.setFrame(frame, display: true) }
    }

    private func fade(to alpha: CGFloat) {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.2
            panel.animator().alphaValue = alpha
        } completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.shownOn == nil else { return }
                self.panel.orderOut(nil)
            }
        }
    }

    func menuWillOpen(_ menu: NSMenu) {
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
        autoItem.state = updates.automatic ? .on : .off
    }

    @objc private func toggleAuto() { updates.automatic.toggle() }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
            UserDefaults.standard.set(SMAppService.mainApp.status == .enabled, forKey: "openAtLogin")
        } catch {
            NSApp.activate(ignoringOtherApps: true)
            NSAlert(error: error).runModal()
        }
    }
}

@main
struct Main {
    @MainActor static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }
}
