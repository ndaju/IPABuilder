import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem?
    private weak var buildLastItem: NSMenuItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppNotifications.requestAuthorization()
        setupStatusItem()
    }

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.image = NSImage(systemSymbolName: "shippingbox.fill", accessibilityDescription: "IPABuilder")
            button.toolTip = "IPABuilder"
        }

        let menu = NSMenu()
        menu.delegate = self

        let open = NSMenuItem(title: "Open IPABuilder", action: #selector(openApp), keyEquivalent: "o")
        open.target = self
        menu.addItem(open)

        let buildLast = NSMenuItem(title: "Build Last Project", action: #selector(buildLast), keyEquivalent: "b")
        buildLast.target = self
        buildLastItem = buildLast
        menu.addItem(buildLast)

        let help = NSMenuItem(title: "How to Use", action: #selector(showHelp), keyEquivalent: "?")
        help.target = self
        menu.addItem(help)

        menu.addItem(.separator())

        let quit = NSMenuItem(title: "Quit IPABuilder", action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)

        item.menu = menu
        statusItem = item
    }

    func menuWillOpen(_ menu: NSMenu) {
        let vm = BuildViewModel.shared
        buildLastItem?.isEnabled = !vm.recentProjects.isEmpty && !vm.isRunning
    }

    @objc private func openApp() {
        NSApp.activate(ignoringOtherApps: true)
        if let window = NSApp.windows.first {
            window.makeKeyAndOrderFront(nil)
        }
    }

    @objc private func buildLast() {
        Task { BuildViewModel.shared.buildLast() }
    }

    @objc private func showHelp() {
        BuildViewModel.shared.openHelp()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
