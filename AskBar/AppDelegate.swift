//
//  AppDelegate.swift
//  AskBar
//

import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var statusItem: NSStatusItem?
    var floatingWindowController: FloatingWindowController?
    private var settingsWindow: NSWindow?
    private var settingsBarWasVisible = false
    private var defaultsObserver: NSObjectProtocol?

    deinit {
        if let defaultsObserver {
            NotificationCenter.default.removeObserver(defaultsObserver)
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        // Status bar icon: a monochrome template so macOS tints it for the
        // current menu-bar appearance.
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            let image = NSImage(named: "MenuBarIcon")
                ?? NSImage(systemSymbolName: "sparkle", accessibilityDescription: "AskBar")
            image?.isTemplate = true
            image?.size = NSSize(width: 18, height: 18)
            button.image = image
            button.imageScaling = .scaleProportionallyDown
            button.toolTip = "AskBar — ⌘⇧Space"
            button.setAccessibilityLabel("AskBar")
        }

        let menu = NSMenu()
        let showItem = NSMenuItem(title: "Show AskBar", action: #selector(showBar), keyEquivalent: "")
        showItem.target = self
        menu.addItem(showItem)
        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)
        let resetItem = NSMenuItem(title: "Reset Bar Position", action: #selector(resetBarPosition), keyEquivalent: "")
        resetItem.target = self
        menu.addItem(resetItem)
        menu.addItem(NSMenuItem.separator())
        let quitItem = NSMenuItem(title: "Quit AskBar", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quitItem)
        item.menu = menu
        self.statusItem = item

        // Floating window
        let controller = FloatingWindowController()
        self.floatingWindowController = controller
        controller.showBar()

        // Global hotkey (Carbon: no Accessibility permission required)
        HotkeyManager.shared.register(
            toggleCallback: { [weak self] in
                self?.floatingWindowController?.toggleBar()
            },
            voiceSessionCallback: { [weak self] in
                let enabled = (UserDefaults.standard.object(forKey: "voiceSessionShortcutEnabled") as? Bool) ?? true
                guard enabled else { return }
                self?.floatingWindowController?.startVoiceSessionFromShortcut()
            }
        )
        applyVoiceSessionShortcutSetting()
        defaultsObserver = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.applyVoiceSessionShortcutSetting()
        }
    }

    private func applyVoiceSessionShortcutSetting() {
        let enabled = (UserDefaults.standard.object(forKey: "voiceSessionShortcutEnabled") as? Bool) ?? true
        HotkeyManager.shared.setVoiceSessionEnabled(enabled)
    }

    @objc func showBar() {
        floatingWindowController?.showBar()
    }

    @objc func openSettings() {
        if let window = settingsWindow {
            presentSettings(window)
            return
        }
        let hosting = NSHostingController(rootView: SettingsView())
        let window = NSWindow(contentViewController: hosting)
        window.delegate = self
        window.sharingType = .none
        window.title = "AskBar Settings"
        window.styleMask = [.titled, .closable]
        window.setContentSize(NSSize(width: 600, height: 620))
        window.isReleasedWhenClosed = false
        window.center()
        self.settingsWindow = window
        presentSettings(window)
    }

    /// The floating bar sits above normal windows, so hide it while Settings is
    /// on screen. Restore it when Settings closes if it was open beforehand.
    private func presentSettings(_ window: NSWindow) {
        if floatingWindowController?.isBarVisible == true {
            settingsBarWasVisible = true
            floatingWindowController?.hideBar()
        }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow,
              window === settingsWindow else { return }
        if settingsBarWasVisible {
            settingsBarWasVisible = false
            floatingWindowController?.showBar()
        }
    }

    @objc func resetBarPosition() {
        floatingWindowController?.resetPosition()
    }
}
