import AppKit
import SwiftUI

@main
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private let store = TodoStore(service: TodoistClient(), tokenStore: KeychainTokenStore())
    private let popover = NSPopover()
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        // NSApplication keeps only a weak reference to its delegate.
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = makeEditMenu()

        let controller = NSHostingController(rootView: TodoPanel(store: store))
        controller.sizingOptions = .preferredContentSize
        popover.contentViewController = controller
        popover.behavior = .transient
        popover.delegate = self

        statusItem.button?.image = NSImage(systemSymbolName: "checklist", accessibilityDescription: "To-dos")
        statusItem.button?.target = self
        statusItem.button?.action = #selector(togglePopover)

        Task { await store.refresh() }
    }

    /// Opening the app again from Finder or Spotlight shows the to-dos.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !popover.isShown { showPopover() }
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        if popover.isShown { announceMenuTracking(.end) }
    }

    func popoverWillShow(_ notification: Notification) {
        announceMenuTracking(.begin)
    }

    func popoverDidClose(_ notification: Notification) {
        announceMenuTracking(.end)
    }

    @objc private func togglePopover() {
        if popover.isShown {
            popover.performClose(nil)
        } else {
            showPopover()
        }
    }

    private func showPopover() {
        guard let button = statusItem.button else { return }
        NSApp.activate()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
        Task { await store.refresh() }
    }

    private enum MenuTracking: String {
        case begin = "com.apple.HIToolbox.beginMenuTrackingNotification"
        case end = "com.apple.HIToolbox.endMenuTrackingNotification"
    }

    /// Native menus send these undocumented notifications. They keep an auto-hiding menu bar on screen.
    private func announceMenuTracking(_ phase: MenuTracking) {
        DistributedNotificationCenter.default().postNotificationName(
            Notification.Name(phase.rawValue),
            object: nil,
            deliverImmediately: true
        )
    }

    /// Never visible, but Command-V does not work in a text field without it.
    private func makeEditMenu() -> NSMenu {
        let edit = NSMenu(title: "Édition")
        edit.addItem(withTitle: "Couper", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copier", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Coller", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Tout sélectionner", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

        let item = NSMenuItem()
        item.submenu = edit
        let menu = NSMenu()
        menu.addItem(item)
        return menu
    }
}
