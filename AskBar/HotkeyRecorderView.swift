//
//  HotkeyRecorderView.swift
//  AskBar
//
//  Click-to-record shortcut field, adapted from Stealth's KeyRecorderView
//  (MIT). Global suggestion hotkeys are suspended while recording so the
//  currently assigned shortcut can be captured again.
//

import SwiftUI
import AppKit
import Carbon.HIToolbox

struct HotkeyRecorderView: NSViewRepresentable {
    let combo: HotkeyCombo
    let onRecorded: (HotkeyCombo) -> Bool
    let onRecordingChanged: (Bool) -> Void

    func makeNSView(context: Context) -> RecorderButton {
        let view = RecorderButton()
        view.onRecorded = onRecorded
        view.onRecordingChanged = onRecordingChanged
        view.combo = combo
        return view
    }

    func updateNSView(_ nsView: RecorderButton, context: Context) {
        nsView.onRecorded = onRecorded
        nsView.onRecordingChanged = onRecordingChanged
        if !nsView.isRecording { nsView.combo = combo }
    }
}

final class RecorderButton: NSButton {
    var onRecorded: ((HotkeyCombo) -> Bool)?
    var onRecordingChanged: ((Bool) -> Void)?
    var combo: HotkeyCombo? { didSet { refreshTitle() } }

    private(set) var isRecording = false {
        didSet { refreshTitle() }
    }

    private var monitor: Any?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        bezelStyle = .roundRect
        setButtonType(.momentaryPushIn)
        controlSize = .small
        font = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        target = self
        action = #selector(beginRecording)
        refreshTitle()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) not used")
    }

    @objc private func beginRecording() {
        guard !isRecording else { return }
        window?.makeFirstResponder(self)
        isRecording = true
        onRecordingChanged?(true)

        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { [weak self] event in
            guard let self, self.isRecording else { return event }
            return self.handle(event)
        }
    }

    private func handle(_ event: NSEvent) -> NSEvent? {
        if event.type == .keyDown, Int(event.keyCode) == kVK_Escape {
            stopRecording()
            return nil
        }
        guard event.type == .keyDown else { return event }

        let modifiers = event.modifierFlags.intersection([.command, .option, .control, .shift])
        guard !modifiers.isEmpty else { return nil }

        let recorded = HotkeyCombo(
            keyCode: UInt32(event.keyCode),
            modifiers: HotkeyCombo.carbonModifiers(from: modifiers)
        )
        if onRecorded?(recorded) == true {
            combo = recorded
        }
        stopRecording()
        return nil
    }

    private func stopRecording() {
        guard isRecording else { return }
        isRecording = false
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        onRecordingChanged?(false)
    }

    private func refreshTitle() {
        title = isRecording ? "Press keys…" : (combo?.display ?? "Record")
    }

    deinit {
        if let monitor { NSEvent.removeMonitor(monitor) }
        onRecordingChanged?(false)
    }
}
