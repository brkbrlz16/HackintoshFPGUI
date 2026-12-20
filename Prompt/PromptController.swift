// PromptController.swift - connects to hfpd and shows / updates / closes the panel
// SPDX-License-Identifier: GPL-2.0-or-later

import AppKit
import QuartzCore
import SwiftUI
import CHFP

final class PromptState: ObservableObject {
    @Published var gen = 0
    @Published var appName = ""
    @Published var appIcon: NSImage?
    @Published var action = ""
    @Published var isSudo = false
    @Published var isAutofill = false
    @Published var retry = ""
    @Published var shakes = 0
}

final class PromptController: NSObject, NSApplicationDelegate {
    private let state = PromptState()
    private var focusPanel: NSPanel?   // admin requests and sudo: takes the focus, gives it back
    private var quietPanel: NSPanel?   // autofill: never takes the focus from the prompt's field
    private var panel: NSPanel? { state.isAutofill ? quietPanel : focusPanel }
    private var safetyTimer: Timer?
    private var previousApp: NSRunningApplication?   // had the focus before the panel showed

    func applicationDidFinishLaunching(_ note: Notification) {
        HFPClient.shared.onEvent { [weak self] m in self?.handle(m) }
        HFPClient.shared.onReset { [weak self] in
            self?.close(gen: nil)
            self?.hello()
        }
        // fast user switching: the session at the screen owns the panel
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.sessionDidBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            self?.hello()
        }
        hello()
    }

    private func hello() {
        HFPClient.shared.send(HFP_OP_PROMPT_HELLO) { [weak self] r in
            if r == nil || r?.ok == false {
                // not installed / not running yet / not this session: try again later
                DispatchQueue.main.asyncAfter(deadline: .now() + 10) { self?.hello() }
            }
        }
    }

    private func handle(_ m: HFPMessage) {
        switch m.event {
        case HFP_EV_PROMPT_SHOW:
            show(m)
        case HFP_EV_PROMPT_UPDATE:
            guard m.int(HFP_KEY_GEN) == state.gen else { return }
            state.retry = m.message
            state.shakes += 1
            shakePanel()
        case HFP_EV_PROMPT_CLOSE:
            close(gen: m.int(HFP_KEY_GEN))
        default:
            break
        }
    }

    // MARK: - panel

    private func show(_ m: HFPMessage) {
        let client = m.string(HFP_KEY_CLIENT)
        let app = RequestingApp(clientPath: client, fallbackName: m.string(HFP_KEY_APP))
        state.gen = m.int(HFP_KEY_GEN)
        state.appName = app.name
        state.appIcon = app.icon
        // a request while the other kind's panel is up (shouldn't happen: one at a time)
        if state.isAutofill != (m.string(HFP_KEY_KIND) == HFP_KIND_AUTOFILL) { close(gen: nil) }
        state.isSudo = m.string(HFP_KEY_KIND) == HFP_KIND_SUDO
        state.isAutofill = m.string(HFP_KEY_KIND) == HFP_KIND_AUTOFILL
        state.action = state.isSudo || state.isAutofill ? "" : RightNames.action(for: m.string(HFP_KEY_RIGHT))
        if state.isSudo && app.icon == nil {
            state.appIcon = NSWorkspace.shared.icon(forFile: "/System/Applications/Utilities/Terminal.app")
        }
        state.retry = ""

        if state.isAutofill {
            if quietPanel == nil { quietPanel = makePanel(quiet: true) }
        } else if focusPanel == nil {
            focusPanel = makePanel(quiet: false)
        }
        guard let panel else { return }
        panel.center()
        if let screen = NSScreen.main {
            // a little above centre, like macOS's own authentication panels
            var f = panel.frame
            f.origin.y = screen.visibleFrame.midY - f.height / 2 + screen.visibleFrame.height * 0.12
            panel.setFrame(f, display: false)
        }
        // remember who had focus (Terminal for sudo, the asking app for an admin request), to
        // hand it back when the panel goes - as macOS's own panels do
        if state.isAutofill {
            // shown on top without activating this app: the prompt's password field keeps the
            // focus, so the password can be typed into it after the match
            previousApp = nil
            panel.orderFrontRegardless()
        } else {
            if !panel.isVisible {
                let front = NSWorkspace.shared.frontmostApplication
                previousApp = front?.processIdentifier == ProcessInfo.processInfo.processIdentifier ? nil : front
            }
            NSApp.activate(ignoringOtherApps: true)
            panel.makeKeyAndOrderFront(nil)
        }

        safetyTimer?.invalidate()
        let timeout = max(5, m.int(HFP_KEY_TIMEOUT)) + 10
        let gen = state.gen
        safetyTimer = Timer.scheduledTimer(withTimeInterval: TimeInterval(timeout), repeats: false) { [weak self] _ in
            self?.close(gen: gen)       // hfpd normally closes it long before this
        }
    }

    private func makePanel(quiet: Bool) -> NSPanel {
        let p: NSPanel
        if quiet {
            // a click on Use Password… works without making the panel key or activating the app
            p = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 300, height: 360),
                        styleMask: [.titled, .fullSizeContentView, .nonactivatingPanel],
                        backing: .buffered, defer: true)
            p.becomesKeyOnlyIfNeeded = true
        } else {
            p = KeyPanel(contentRect: NSRect(x: 0, y: 0, width: 300, height: 360),
                         styleMask: [.titled, .fullSizeContentView],
                         backing: .buffered, defer: true)
        }
        p.titleVisibility = .hidden
        p.titlebarAppearsTransparent = true
        p.isMovableByWindowBackground = true
        p.standardWindowButton(.closeButton)?.isHidden = true
        p.standardWindowButton(.miniaturizeButton)?.isHidden = true
        p.standardWindowButton(.zoomButton)?.isHidden = true
        p.level = .modalPanel
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        p.hidesOnDeactivate = false
        p.isReleasedWhenClosed = false
        let view = PromptView(state: state,
                              usePassword: { [weak self] in self?.answer(HFP_ANSWER_USE_PASSWORD) })
        let host = NSHostingView(rootView: view)
        p.contentView = host
        p.setContentSize(host.fittingSize)
        return p
    }

    private func answer(_ a: String) {
        HFPClient.shared.send(HFP_OP_PROMPT_ANSWER, [HFP_KEY_GEN: state.gen, HFP_KEY_ANSWER: a])
        close(gen: state.gen)
    }

    private func close(gen: Int?) {
        if let gen, gen != state.gen { return }
        safetyTimer?.invalidate()
        safetyTimer = nil
        let wasShown = panel?.isVisible ?? false
        panel?.orderOut(nil)
        guard wasShown else { return }
        // give the focus back to the app that had it (Terminal after sudo)
        if let prev = previousApp, !prev.isTerminated {
            if #available(macOS 14.0, *) {
                prev.activate()
            } else {
                prev.activate(options: [])
            }
        } else if NSApp.isActive {
            NSApp.hide(nil)
        }
        previousApp = nil
    }

    private func shakePanel() {
        guard let panel, panel.isVisible else { return }
        let f = panel.frame
        let a = CAKeyframeAnimation()
        let path = CGMutablePath()
        path.move(to: CGPoint(x: f.minX, y: f.minY))
        for d in [10.0, -8.0, 6.0, -4.0, 2.0, 0.0] {
            path.addLine(to: CGPoint(x: f.minX + d, y: f.minY))
        }
        a.path = path
        a.duration = 0.4
        panel.animations = ["frameOrigin": a]
        panel.animator().setFrameOrigin(f.origin)
    }
}

/// A titled-but-chromeless panel that can take key focus (Escape / Return work).
final class KeyPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

/// The app that asked: its name and icon, from the client path hfpd passes on.
struct RequestingApp {
    let name: String
    let icon: NSImage?

    init(clientPath: String, fallbackName: String) {
        var appPath: String?
        var p = clientPath
        while !p.isEmpty && p != "/" {
            if p.hasSuffix(".app") { appPath = p }
            p = (p as NSString).deletingLastPathComponent
        }
        if let appPath {
            let display = FileManager.default.displayName(atPath: appPath)
            name = display.hasSuffix(".app") ? String(display.dropLast(4)) : display
            icon = NSWorkspace.shared.icon(forFile: appPath)
        } else if !clientPath.isEmpty, FileManager.default.fileExists(atPath: clientPath) {
            name = fallbackName.isEmpty ? (clientPath as NSString).lastPathComponent : fallbackName
            icon = NSWorkspace.shared.icon(forFile: clientPath)
        } else {
            name = fallbackName.isEmpty || fallbackName == "An app" ? "macOS" : fallbackName
            icon = nil
        }
    }
}

/// "System Settings is trying to <action>." from the authorization right's name.
enum RightNames {
    static func action(for right: String) -> String {
        let table: [(String, String)] = [
            ("system.preferences.accounts", "unlock Users & Groups settings"),
            ("system.preferences.security", "unlock Privacy & Security settings"),
            ("system.preferences.datetime", "unlock Date & Time settings"),
            ("system.preferences.sharing", "unlock Sharing settings"),
            ("system.preferences.network", "unlock Network settings"),
            ("system.services.systemconfiguration.network", "change network settings"),
            ("system.preferences.printing", "unlock Printers & Scanners settings"),
            ("system.print.operator", "change printer settings"),
            ("system.preferences.energysaver", "change energy settings"),
            ("system.preferences.startupdisk", "change the startup disk"),
            ("system.preferences.timemachine", "change Time Machine settings"),
            ("system.preferences.softwareupdate", "change software update settings"),
            ("system.preferences.parental-controls", "change Screen Time settings"),
            ("system.preferences.version-cue", "make changes"),
            ("system.install", "install new software"),
            ("com.apple.SoftwareUpdate", "install updates"),
            ("system.privilege.admin", "make changes"),
            ("system.preferences", "unlock System Settings"),
        ]
        for (prefix, phrase) in table where right.hasPrefix(prefix) { return phrase }
        return "make changes"
    }
}
