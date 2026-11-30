import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private let hotKey = HotKeyManager()

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            let image = NSImage(systemSymbolName: "lightbulb", accessibilityDescription: "IdeaBar")
            image?.isTemplate = true
            button.image = image
            button.action = #selector(toggle)
            button.target = self
        }

        popover = NSPopover()
        popover.behavior = .transient
        popover.animates = false
        popover.contentViewController = NSHostingController(
            rootView: CaptureView(onDismiss: { [weak self] in self?.close() })
        )

        hotKey.onPress = { [weak self] in self?.toggle() }
        hotKey.register()
    }

    @objc private func toggle() {
        popover.isShown ? close() : show()
    }

    private func show() {
        guard let button = statusItem.button else { return }
        Store.shared.reload()          // never show a stale list
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    private func close() {
        popover.performClose(nil)
    }
}
