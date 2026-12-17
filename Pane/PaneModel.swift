// PaneModel.swift - the pane's state, kept in step with hfpd
// SPDX-License-Identifier: GPL-2.0-or-later

import Foundation
import AppKit
import CHFP

struct Finger: Identifiable, Equatable {
    let id: Int
    var label: String
    var learned: Int
}

/// The switches under "Use fingerprint for".
enum Switch: String, CaseIterable, Identifiable {
    case unlock, wake, autofill, admin, sudo, lockMessage

    var id: String { rawValue }

    var key: String {
        switch self {
        case .unlock: return HFP_SET_UNLOCK
        case .wake: return HFP_SET_WAKE
        case .autofill: return HFP_SET_AUTOFILL
        case .admin: return HFP_SET_ADMIN
        case .sudo: return HFP_SET_SUDO
        case .lockMessage: return HFP_SET_LOCK_MESSAGE
        }
    }

    var title: String {
        switch self {
        case .unlock: return "Unlocking your Mac"
        case .wake: return "Waking your Mac from sleep"
        case .autofill: return "Autofilling passwords"
        case .admin: return "Approving administrator requests"
        case .sudo: return "Using sudo in Terminal"
        case .lockMessage: return "Showing a message on the lock screen"
        }
    }

    var note: String {
        switch self {
        case .unlock: return "Touching the sensor also wakes the display."
        case .wake: return "Touch the sensor to wake and unlock your Mac in one step. The sensor stays on while your Mac is asleep."
        case .autofill: return "Fills in your login password when macOS asks for it, such as when you open the Passwords app."
        case .admin: return "Applies to all administrators on this Mac."
        case .sudo: return "Applies to all users on this Mac."
        case .lockMessage: return "Shows “Touch the fingerprint sensor to unlock”, or that your password is required. When this is off, your own lock screen message is shown."
        }
    }

    /// Whole-Mac switches: an administrator and their password.
    var systemWide: Bool { self == .admin || self == .sudo || self == .lockMessage || self == .wake }
    /// Needs the stored login password (the agent types it).
    var needsStoredPassword: Bool { self == .unlock || self == .autofill }
}

/// Why the service doesn't answer, as launchd sees it.
enum ServiceDown: Equatable {
    case notInstalled             // no LaunchDaemon / no hfpd
    case paused                   // sudo hfpctl pause
    case switchedOff              // "disabled" in launchd: stays stopped, even after a restart
    case notRunning               // not loaded, or it stopped

    /// Looked up off the main thread (it runs launchctl).
    static func diagnose() -> ServiceDown {
        let fm = FileManager.default
        guard fm.fileExists(atPath: "/Library/LaunchDaemons/org.hackintoshfp.hfpd.plist"),
              fm.isExecutableFile(atPath: "/usr/local/hackintoshfp/bin/hfpd") else { return .notInstalled }
        if fm.fileExists(atPath: "/usr/local/hackintoshfp/paused") { return .paused }
        let p = Process()
        let pipe = Pipe()
        p.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        p.arguments = ["print-disabled", "system"]
        p.standardOutput = pipe
        p.standardError = FileHandle.nullDevice
        do { try p.run() } catch { return .notRunning }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        let out = String(decoding: data, as: UTF8.self)
        for line in out.split(separator: "\n") where line.contains("\"org.hackintoshfp.hfpd\"") {
            if line.contains("=> disabled") || line.contains("=> true") { return .switchedOff }
        }
        return .notRunning
    }
}

enum Banner: Equatable {
    case none
    case noService(ServiceDown)   // hfpd not installed / not running
    case oldService(String)       // hfpd too old for this pane
    case noReader
    case passwordRequired(String) // Touch ID's rules
    case storedOutdated
    case noAccessibility(Bool)    // the helper can't type (true: not even running)

    var text: String {
        switch self {
        case .none: return ""
        case .noService(.notInstalled): return "The fingerprint service isn’t installed. Install HackintoshFP \(BuildConfig.needsInfra) or later."
        case .noService(.paused): return "Fingerprint is paused, so your Mac uses only your password."
        case .noService(.switchedOff): return "The fingerprint service is turned off and won’t start until you turn it back on."
        case .noService(.notRunning): return "The fingerprint service isn’t running."
        case .oldService(let v): return "The fingerprint service (\(v)) is older than this pane needs. Install HackintoshFP \(BuildConfig.needsInfra) or later."
        case .noReader: return "The fingerprint sensor isn’t responding."
        case .passwordRequired(let why): return "Your password is required to turn on fingerprint \(why)."
        case .storedOutdated: return "The stored login password is out of date, so the lock screen can’t use your fingerprint."
        case .noAccessibility(let notRunning):
            return notRunning ? "The unlock helper (HFP Agent) isn’t running, so the lock screen can’t use your fingerprint."
                              : "Turn on HFP Agent in Privacy & Security › Accessibility so your fingerprint can unlock your Mac."
        }
    }

    var button: String? {
        switch self {
        case .noService(.notInstalled): return "Try Again"
        case .noService: return "Turn On…"
        case .noReader, .oldService: return "Try Again"
        case .passwordRequired: return "Enter Password…"
        case .storedOutdated: return "Update…"
        case .noAccessibility(let notRunning): return notRunning ? "Try Again" : "Open Settings…"
        case .none: return nil
        }
    }
}

/// What the overlay card ("sheet") in the pane shows.
enum Sheet: Equatable {
    case none
    case enrollName
    case enrolling
    case enrolled(String)
    case delete(Finger)
    case storePassword(Switch?)    // first-time setup (unlock / autofill) or "Update…"
    case adminPassword(Switch, Bool)
    case password                  // Touch ID's rules: type the password once
    case calibrate                 // measure the empty reader again
    case useFor                    // after the first finger: what it's used for
    case uninstall                 // remove everything, this pane included
}

enum CalibratePhase: Equatable { case off, touch, done }

enum EnrollPhase: Equatable { case starting, place, lift, calibrating, adjust }

final class PaneModel: ObservableObject {

    /// The service's enrolment hints ("same spot as before - move your finger a little"…), in
    /// Apple's words.
    static func retryText(_ m: String) -> String {
        if m.hasPrefix("same spot") { return "Move your finger slightly between each touch." }
        if m.hasPrefix("too light") { return "Press a little more firmly." }
        if m.hasPrefix("couldn't read") || m.isEmpty { return "That touch couldn’t be read. Try again." }
        if m.hasPrefix("not recognised") { return "Not recognized. Try again." }
        return m
    }

    @Published var fingers: [Finger] = []
    @Published var switches: [Switch: Bool] = [:]
    @Published var busySwitches: Set<Switch> = []
    @Published var passwordStored = false
    @Published var passwordValid = true
    @Published var isAdmin = false
    @Published var banner: Banner = .none
    @Published var sheet: Sheet = .none
    @Published var sheetError = ""
    @Published var working = false
    @Published var loaded = false

    // enrollment
    @Published var enrollStage = 0
    @Published var enrollStages = HFP_PRESSES_DEFAULT_SWIFT
    @Published var enrollRound = 1
    @Published var enrollPhase: EnrollPhase = .starting
    @Published var enrollRetry = ""
    @Published var calibratePhase: CalibratePhase = .off
    private var agentRunning = true
    private var agentAccessibility = true
    private var enrollLabel = ""
    private var readySince = Date.distantPast   // "Getting Ready" stays up at least this long
    /// The first finger was just added: offer the switches (like a Mac's Touch ID setup).
    @Published var firstFinger = false
    /// The password typed to add that finger, kept only until the switches are set (or skipped).
    private(set) var setupPassword: String?

    private var eventToken: UUID?
    private var resetToken: UUID?
    private var timer: Timer?

    /// The finger tile that lights up while that finger is on the reader (as Apple's Touch ID
    /// pane does): the pane asks hfpd "which finger?" over and over while it's on screen.
    @Published var touchedFinger: Int?
    private var checkVisible = false      // the pane is selected
    private var checkRunning = false      // a "which-finger" request is out
    private var checkPending = false      // a retry is scheduled
    private var touchedClear: DispatchWorkItem?
    private static let opWhichFinger = "which-finger"   // HFP_OP_WHICH (HackintoshFP 0.14.10)

    init() {
        eventToken = HFPClient.shared.onEvent { [weak self] m in self?.handleEvent(m) }
        resetToken = HFPClient.shared.onReset { [weak self] in self?.refresh(checkPassword: true) }
    }

    deinit {
        timer?.invalidate()
        if let eventToken { HFPClient.shared.remove(eventToken) }
        if let resetToken { HFPClient.shared.remove(resetToken) }
    }

    // MARK: - refresh

    func appeared() {
        checkVisible = true
        checkFingers()
        refresh(checkPassword: true)
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 8, repeats: true) { [weak self] _ in
            guard let self, self.sheet == .none, !self.working else { return }
            self.refresh(checkPassword: false)
        }
    }

    func disappeared() {
        checkVisible = false
        stopFingerCheck()
        timer?.invalidate()
        timer = nil
        if sheet == .enrolling { cancelEnroll() }
    }

    // MARK: - which finger is on the reader

    /// Ask hfpd which of this person's fingers is on the reader, again and again while the pane
    /// is selected and no sheet is open. hfpd counts and logs nothing for it, and gives the
    /// reader to any real request (the lock screen, sudo, an admin dialog, enrolling, a touch on
    /// a dark display) at once.
    func checkFingers() {
        guard checkVisible, !checkRunning, sheet == .none, !working,
              !fingers.isEmpty, serviceUsable else {
            if checkVisible && !checkRunning { retryFingerCheck(after: 2) }
            return
        }
        checkRunning = true
        HFPClient.shared.send(Self.opWhichFinger, [HFP_KEY_TIMEOUT: 30]) { [weak self] r in
            guard let self else { return }
            self.checkRunning = false
            guard let r, r.ok else {
                // busy (something real has the reader), an older hfpd, or no reader: later
                self.retryFingerCheck(after: r?.error == HFP_ERR_BAD_REQUEST ? 60 : 2)
                return
            }
            if r.bool(HFP_KEY_MATCHED) {
                self.light(r.int(HFP_KEY_ID))
                self.retryFingerCheck(after: 0.6)
            } else {
                self.retryFingerCheck(after: 0.3)
            }
        }
    }

    private func retryFingerCheck(after s: Double) {
        guard checkVisible, !checkPending else { return }
        checkPending = true
        DispatchQueue.main.asyncAfter(deadline: .now() + s) { [weak self] in
            guard let self else { return }
            self.checkPending = false
            self.checkFingers()
        }
    }

    private func stopFingerCheck() {
        // only our own finger check: an enrollment or calibration this pane runs isn't touched
        if checkRunning && sheet == .none { HFPClient.shared.send(HFP_OP_CANCEL) }
        touchedClear?.cancel()
        touchedFinger = nil
    }

    private func light(_ id: Int) {
        touchedFinger = id
        touchedClear?.cancel()
        let w = DispatchWorkItem { [weak self] in self?.touchedFinger = nil }
        touchedClear = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2, execute: w)
    }

    func refresh(checkPassword: Bool) {
        HFPClient.shared.send(HFP_OP_SETTINGS_GET) { [weak self] r in
            guard let self else { return }
            self.loaded = true
            guard let r else { self.serviceDown(); return }
            if !r.ok {
                if r.error == HFP_ERR_BAD_REQUEST { self.serviceTooOld() } else { self.banner = .noService(.notRunning) }
                return
            }
            var s: [Switch: Bool] = [:]
            for sw in Switch.allCases { s[sw] = r.bool(sw.key) }
            self.switches = s
            self.passwordStored = r.bool(HFP_KEY_PW_STORED)
            self.isAdmin = r.bool(HFP_KEY_IS_ADMIN)
            self.agentRunning = r.raw[HFP_KEY_AGENT_RUNNING] == nil || r.bool(HFP_KEY_AGENT_RUNNING)
            self.agentAccessibility = r.raw[HFP_KEY_ACCESSIBILITY] == nil || r.bool(HFP_KEY_ACCESSIBILITY)
            self.updateBanner(device: r.bool(HFP_KEY_DEVICE), required: r.bool(HFP_KEY_PW_REQUIRED),
                              reason: r.string(HFP_KEY_REASON))
        }
        HFPClient.shared.send(HFP_OP_LIST) { [weak self] r in
            guard let self, let r, r.ok else { return }
            self.fingers = r.array(HFP_KEY_FINGERS).map {
                Finger(id: $0.int(HFP_KEY_ID), label: $0.string(HFP_KEY_LABEL), learned: $0.int(HFP_KEY_LEARNED))
            }
        }
        if checkPassword {
            HFPClient.shared.send(HFP_OP_PW_CHECK) { [weak self] r in
                guard let self, let r, r.ok else { return }
                self.passwordStored = r.bool(HFP_KEY_PW_STORED)
                self.passwordValid = !self.passwordStored || r.bool(HFP_KEY_PW_VALID)
                if !self.passwordValid, self.banner == .none { self.banner = .storedOutdated }
            }
        }
    }

    /// Not answering: find out why (launchctl, off the main thread).
    private func serviceDown() {
        DispatchQueue.global(qos: .userInitiated).async {
            let why = ServiceDown.diagnose()
            DispatchQueue.main.async { [weak self] in self?.banner = .noService(why) }
        }
    }

    private func serviceTooOld() {
        HFPClient.shared.send(HFP_OP_STATUS) { [weak self] r in
            self?.banner = .oldService(r?.string(HFP_KEY_VERSION) ?? "?")
        }
    }

    private func updateBanner(device: Bool, required: Bool, reason: String) {
        if !device {
            banner = .noReader
        } else if required {
            switch reason {
            case HFP_REASON_RESTART: banner = .passwordRequired("after your Mac restarts")
            case HFP_REASON_48H: banner = .passwordRequired("when it hasn’t been used for 48 hours")
            case HFP_REASON_ATTEMPTS: banner = .passwordRequired("after too many unsuccessful attempts")
            case HFP_REASON_LOGOUT: banner = .passwordRequired("after you log out")
            default: banner = .passwordRequired("")
            }
        } else if passwordStored && !passwordValid {
            banner = .storedOutdated
        } else if (switches[.unlock] ?? false || switches[.autofill] ?? false)
                    && (!agentRunning || !agentAccessibility) {
            banner = .noAccessibility(!agentRunning)
        } else {
            banner = .none
        }
    }

    func bannerAction() {
        switch banner {
        case .passwordRequired: openSheet(.password)
        case .storedOutdated: openSheet(.storePassword(nil))
        case .noAccessibility(let notRunning):
            if notRunning { refresh(checkPassword: false) } else { openAccessibility() }
        case .noService(.notInstalled): refresh(checkPassword: true)
        case .noService: turnOnService()
        default: refresh(checkPassword: true)
        }
    }

    // MARK: - administrator actions (macOS's own admin dialog; a fingerprint can approve it)

    /// Runs a command as root through macOS's admin dialog. nil = done; "" = cancelled;
    /// otherwise what went wrong. Off the main thread (the dialog and the command take a while).
    private static func runAsAdmin(_ command: String, prompt: String) -> String? {
        let esc = command.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        let p = Process()
        let err = Pipe()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        p.arguments = ["-e", "do shell script \"\(esc)\" with prompt \"\(prompt)\" with administrator privileges"]
        p.standardOutput = FileHandle.nullDevice
        p.standardError = err
        do { try p.run() } catch { return error.localizedDescription }
        let data = err.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        if p.terminationStatus == 0 { return nil }
        let text = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        if text.contains("(-128)") { return "" }                 // the person cancelled
        // osascript: "0:42: execution error: <the script's stderr> (1)"
        var msg = text
        if let r = msg.range(of: "execution error: ") { msg = String(msg[r.upperBound...]) }
        if let r = msg.range(of: " (", options: .backwards), msg.hasSuffix(")") { msg = String(msg[..<r.lowerBound]) }
        return msg.isEmpty ? "The operation couldn’t be completed." : msg
    }

    /// Banner "Turn On…": switch the service and its helpers back on in launchd and start them
    /// (sudo hfpctl resume - also restores the switches a pause turned off).
    func turnOnService() {
        working = true
        DispatchQueue.global(qos: .userInitiated).async {
            let r = PaneModel.runAsAdmin("/usr/local/hackintoshfp/bin/hfpctl resume",
                                    prompt: "Fingerprint & Password wants to turn the fingerprint service back on.")
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.working = false
                if let r, !r.isEmpty { self.showAlert("The fingerprint service couldn’t be turned on. \(r)") }
                self.refresh(checkPassword: true)
            }
        }
    }

    /// Remove everything: the service (fingers, settings, logs...) and this pane. Then System
    /// Settings closes (the uninstaller quits it; if it's still running, this does).
    func uninstallEverything() {
        let infra = "/usr/local/hackintoshfp/bin/hfp-uninstall"
        let gui = BuildConfig.guiSupport + "/uninstall.sh"
        let cmd: String
        if FileManager.default.isExecutableFile(atPath: infra) {
            cmd = "'\(infra)'"
        } else {
            cmd = "/bin/bash '\(gui)'"
        }
        working = true
        sheetError = ""
        DispatchQueue.global(qos: .userInitiated).async {
            let r = PaneModel.runAsAdmin(cmd, prompt: "Fingerprint & Password wants to uninstall itself and the fingerprint service.")
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.working = false
                if let r {
                    if !r.isEmpty { self.sheetError = "Fingerprint & Password couldn’t be uninstalled. \(r)" }
                    return
                }
                for app in NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.systempreferences") {
                    _ = app.terminate()
                }
            }
        }
    }

    // MARK: - sheets

    func openSheet(_ s: Sheet) {
        sheetError = ""
        working = false
        sheet = s
    }

    func closeSheet() {
        if sheet == .enrolling || (sheet == .calibrate && working) { cancelEnroll() }
        if sheet == .uninstall && working { return }     // can't stop it halfway
        sheet = .none
        sheetError = ""
        working = false
        setupPassword = nil
        firstFinger = false
    }

    /// "Fingerprint Is Ready" -> Continue (first finger): what should it be used for?
    func showUseFor() {
        sheetError = ""
        working = false
        sheet = .useFor
    }

    /// The switches this person may turn on, in the pane's order.
    var useForChoices: [Switch] {
        Switch.allCases.filter { !$0.systemWide || isAdmin }
    }

    /// Turn on the chosen switches: the stored login password first (the lock screen and
    /// password prompts type it), then each switch; whole-Mac ones with the password.
    func applyUseFor(_ chosen: [Switch], password typed: String) {
        let pw = typed.isEmpty ? (setupPassword ?? "") : typed
        guard !chosen.isEmpty else { closeSheet(); return }
        guard !pw.isEmpty else { sheetError = "Enter your password."; return }
        working = true
        sheetError = ""
        var steps: [(String, [String: Any])] = []
        if chosen.contains(where: { $0.needsStoredPassword || $0 == .admin }) && (!passwordStored || !passwordValid) {
            steps.append((HFP_OP_PW_SET, [HFP_KEY_PASSWORD: pw]))
        }
        for sw in chosen {
            var f: [String: Any] = [HFP_KEY_SETTING: sw.key, HFP_KEY_VALUE: true]
            if sw.systemWide { f[HFP_KEY_PASSWORD] = pw }
            steps.append((HFP_OP_SETTINGS_SET, f))
        }
        runSteps(steps)
    }

    private func runSteps(_ steps: [(String, [String: Any])]) {
        guard let step = steps.first else {
            working = false
            closeSheet()
            refresh(checkPassword: true)
            return
        }
        let (op, f) = step
        HFPClient.shared.send(op, f) { [weak self] r in
            guard let self, self.sheet == .useFor else { return }
            guard let r, r.ok else {
                self.fail(r)
                self.refresh(checkPassword: true)
                return
            }
            if op == HFP_OP_PW_SET { self.passwordStored = true; self.passwordValid = true }
            if op == HFP_OP_SETTINGS_SET, let k = f[HFP_KEY_SETTING] as? String,
               let sw = Switch.allCases.first(where: { $0.key == k }) {
                self.switches[sw] = true
            }
            self.runSteps(Array(steps.dropFirst()))
        }
    }

    private func fail(_ r: HFPMessage?) {
        working = false
        sheetError = r?.friendlyError ?? "The fingerprint service didn’t answer."
    }

    // MARK: - switches

    func binding(for sw: Switch) -> Bool { switches[sw] ?? false }

    /// The service is installed and new enough for the pane's controls.
    var serviceUsable: Bool {
        switch banner {
        case .noService, .oldService: return false
        default: return true
        }
    }

    /// The person flipped a switch.
    func toggle(_ sw: Switch, to on: Bool) {
        if sw.systemWide {
            openSheet(.adminPassword(sw, on))
        } else if on && sw.needsStoredPassword && (!passwordStored || !passwordValid) {
            openSheet(.storePassword(sw))
        } else {
            setSwitch(sw, on, password: nil)
        }
    }

    func setSwitch(_ sw: Switch, _ on: Bool, password: String?) {
        var f: [String: Any] = [HFP_KEY_SETTING: sw.key, HFP_KEY_VALUE: on]
        if let password { f[HFP_KEY_PASSWORD] = password }
        working = true
        busySwitches.insert(sw)
        HFPClient.shared.send(HFP_OP_SETTINGS_SET, f) { [weak self] r in
            guard let self else { return }
            self.busySwitches.remove(sw)
            if let r, r.ok {
                self.switches[sw] = on
                if case .adminPassword = self.sheet { self.closeSheet() }
                self.working = false
                self.refresh(checkPassword: false)
            } else if case .adminPassword = self.sheet {
                self.fail(r)
            } else {
                self.working = false
                self.refresh(checkPassword: false)
                self.showAlert(r?.friendlyError ?? "The fingerprint service didn’t answer.")
            }
        }
    }

    /// Store (or update) the login password; then turn on the switch that asked for it.
    func storePassword(_ pw: String, then sw: Switch?) {
        working = true
        HFPClient.shared.send(HFP_OP_PW_SET, [HFP_KEY_PASSWORD: pw]) { [weak self] r in
            guard let self else { return }
            guard let r, r.ok else { self.fail(r); return }
            self.passwordStored = true
            self.passwordValid = true
            if self.banner == .storedOutdated { self.banner = .none }
            self.closeSheet()
            if let sw { self.setSwitch(sw, true, password: nil) } else { self.refresh(checkPassword: false) }
        }
    }

    /// Touch ID's rules: the password turns fingerprint back on.
    func enterPassword(_ pw: String) {
        working = true
        HFPClient.shared.send(HFP_OP_PASSWORD, [HFP_KEY_PASSWORD: pw]) { [weak self] r in
            guard let self else { return }
            guard let r, r.ok else { self.fail(r); return }
            self.closeSheet()
            self.refresh(checkPassword: true)
        }
    }

    // MARK: - fingers

    var nextLabel: String {
        var n = fingers.count + 1
        while fingers.contains(where: { $0.label == "Finger \(n)" }) { n += 1 }
        return "Finger \(n)"
    }

    func startEnroll(label: String, password: String) {
        let name = label.trimmingCharacters(in: .whitespaces).isEmpty ? nextLabel : label.trimmingCharacters(in: .whitespaces)
        enrollLabel = name
        enrollStage = 0
        enrollRound = 1
        enrollRetry = ""
        enrollPhase = .starting
        readySince = Date()
        sheetError = ""
        firstFinger = fingers.isEmpty
        setupPassword = firstFinger ? password : nil
        sheet = .enrolling
        HFPClient.shared.send(HFP_OP_ENROLL, [HFP_KEY_LABEL: name, HFP_KEY_PASSWORD: password,
                                              HFP_KEY_PAUSE: true]) { [weak self] r in
            guard let self, self.sheet == .enrolling else { return }
            if let r, r.ok {
                self.enrollStage = self.enrollStages
                self.sheet = .enrolled(r.string(HFP_KEY_LABEL).isEmpty ? name : r.string(HFP_KEY_LABEL))
                self.refresh(checkPassword: false)
            } else if r?.error == HFP_ERR_CANCELLED {
                self.sheet = .none
            } else if r?.error == HFP_ERR_BAD_PASSWORD || r?.error == HFP_ERR_LOCKED_OUT {
                self.sheet = .enrollName
                self.fail(r)
            } else {
                self.fail(r)
            }
        }
    }

    func cancelEnroll() {
        HFPClient.shared.send(HFP_OP_CANCEL)
    }

    /// "Adjust Your Grip" -> Continue: the service starts the second round.
    func continueEnroll() {
        enrollPhase = .place
        enrollRound = 2
        enrollRetry = ""
        HFPClient.shared.send(HFP_OP_CONTINUE)
    }

    // MARK: - recalibrate

    func startCalibrate() {
        calibratePhase = .off
        sheetError = ""
        working = true
        sheet = .calibrate
        HFPClient.shared.send(HFP_OP_CALIBRATE) { [weak self] r in
            guard let self, self.sheet == .calibrate else { return }
            self.working = false
            if let r, r.ok {
                self.calibratePhase = .done
                self.refresh(checkPassword: false)
            } else if r?.error == HFP_ERR_CANCELLED {
                self.sheet = .none
            } else {
                self.sheetError = r?.friendlyError ?? "The fingerprint service didn’t answer."
            }
        }
    }

    private func handleEvent(_ m: HFPMessage) {
        if sheet == .calibrate {
            if m.event == HFP_EV_PLACE { calibratePhase = .touch }
            if m.event == HFP_EV_CALIBRATING { calibratePhase = .off }
            return
        }
        guard sheet == .enrolling else { return }
        switch m.event {
        case HFP_EV_PLACE:
            if enrollPhase == .adjust { return }
            if m.int(HFP_KEY_ROUND) > 0 { enrollRound = m.int(HFP_KEY_ROUND) }
            // keep "Getting Ready – keep your finger off" readable for a moment
            let wait = 1.5 - Date().timeIntervalSince(readySince)
            if (enrollPhase == .starting || enrollPhase == .calibrating) && wait > 0 {
                DispatchQueue.main.asyncAfter(deadline: .now() + wait) { [weak self] in
                    guard let self, self.sheet == .enrolling,
                          self.enrollPhase == .starting || self.enrollPhase == .calibrating else { return }
                    self.enrollPhase = .place
                }
            } else {
                enrollPhase = .place
            }
        case HFP_EV_LIFT:
            if enrollPhase == .adjust { return }
            enrollPhase = .lift
        case HFP_EV_PROGRESS:
            enrollStage = m.int(HFP_KEY_STAGE)
            if m.int(HFP_KEY_STAGES) > 0 { enrollStages = m.int(HFP_KEY_STAGES) }
            if m.int(HFP_KEY_ROUND) > 0 { enrollRound = m.int(HFP_KEY_ROUND) }
            enrollRetry = ""
        case HFP_EV_RETRY:
            enrollRetry = PaneModel.retryText(m.message)
        case HFP_EV_CALIBRATING:
            if enrollPhase != .calibrating { readySince = Date() }
            enrollPhase = .calibrating
        case HFP_EV_ADJUST:
            enrollPhase = .adjust
            enrollRound = 2
            enrollRetry = ""
        default:
            break
        }
    }

    func delete(_ f: Finger, password: String) {
        working = true
        HFPClient.shared.send(HFP_OP_DELETE, [HFP_KEY_ID: f.id, HFP_KEY_PASSWORD: password]) { [weak self] r in
            guard let self else { return }
            guard let r, r.ok else { self.fail(r); return }
            self.fingers.removeAll { $0.id == f.id }
            self.closeSheet()
            self.refresh(checkPassword: false)
        }
    }

    func rename(_ f: Finger, to label: String) {
        let name = label.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty, name != f.label else { return }
        HFPClient.shared.send(HFP_OP_RENAME, [HFP_KEY_ID: f.id, HFP_KEY_LABEL: name]) { [weak self] r in
            guard let self else { return }
            if let r, r.ok, let i = self.fingers.firstIndex(where: { $0.id == f.id }) {
                self.fingers[i].label = name
            } else {
                self.refresh(checkPassword: false)
                if let r, !r.ok { self.showAlert(r.friendlyError) }
            }
        }
    }

    // MARK: - helpers

    func openHelp() {
        if let u = URL(string: BuildConfig.helpURL) { NSWorkspace.shared.open(u) }
    }

    func openAccessibility() {
        if let u = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(u)
        }
    }

    /// Apple's own login-password change (it also keeps the login keychain in step).
    func openChangePassword() {
        let urls = ["x-apple.systempreferences:com.apple.Touch-ID-Settings.extension",
                    "x-apple.systempreferences:com.apple.Users-Groups-Settings.extension"]
        for s in urls {
            if let u = URL(string: s), NSWorkspace.shared.open(u) { return }
        }
    }

    func showAlert(_ text: String) {
        let a = NSAlert()
        a.messageText = text
        a.alertStyle = .warning
        a.addButton(withTitle: "OK")
        a.runModal()
    }
}

/// HFP_PRESSES_DEFAULT is a C int macro; keep the Swift side an Int.
let HFP_PRESSES_DEFAULT_SWIFT = Int(HFP_PRESSES_DEFAULT)
