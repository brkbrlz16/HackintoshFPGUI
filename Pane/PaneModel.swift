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
        case .autofill: return "Filling macOS password prompts"
        case .admin: return "Approving administrator requests"
        case .sudo: return "Using sudo in Terminal"
        case .lockMessage: return "Showing a hint on the lock screen"
        }
    }

    var note: String {
        switch self {
        case .unlock: return "Also wakes the display when it has gone dark."
        case .wake: return "Touch the reader to wake your Mac; the next touch unlocks it. The reader stays on while your Mac sleeps."
        case .autofill: return "Types your login password when macOS asks for it: opening Passwords, or Safari’s Other Passwords…"
        case .admin: return "For all administrators of this Mac."
        case .sudo: return "For all users of this Mac."
        case .lockMessage: return "“Touch the fingerprint reader to unlock”, or why your password is needed. Replaces your lock-screen message while on."
        }
    }

    /// Whole-Mac switches: an administrator and their password.
    var systemWide: Bool { self == .admin || self == .sudo || self == .lockMessage || self == .wake }
    /// Needs the stored login password (the agent types it).
    var needsStoredPassword: Bool { self == .unlock || self == .autofill }
}

enum Banner: Equatable {
    case none
    case noService                // hfpd not installed / not running
    case oldService(String)       // hfpd too old for this pane
    case noReader
    case passwordRequired(String) // Touch ID's rules
    case storedOutdated
    case noAccessibility(Bool)    // the helper can't type (true: not even running)

    var text: String {
        switch self {
        case .none: return ""
        case .noService: return "The fingerprint service isn’t running. Install HackintoshFP \(BuildConfig.needsInfra) or later."
        case .oldService(let v): return "The fingerprint service (\(v)) is older than this pane needs. Install HackintoshFP \(BuildConfig.needsInfra) or later."
        case .noReader: return "The fingerprint reader isn’t responding."
        case .passwordRequired(let why): return "Your password is required to turn on fingerprint \(why)."
        case .storedOutdated: return "The stored login password is out of date, so the lock screen can’t use your fingerprint."
        case .noAccessibility(let notRunning):
            return notRunning ? "The unlock helper (HFP Agent) isn’t running, so the lock screen can’t use your fingerprint."
                              : "Turn on HFP Agent in Privacy & Security › Accessibility so your fingerprint can unlock the lock screen."
        }
    }

    var button: String? {
        switch self {
        case .noReader, .noService, .oldService: return "Try Again"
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
}

enum CalibratePhase: Equatable { case off, touch, done }

enum EnrollPhase: Equatable { case starting, place, lift, calibrating, adjust }

final class PaneModel: ObservableObject {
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

    private var eventToken: UUID?
    private var resetToken: UUID?
    private var timer: Timer?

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
        refresh(checkPassword: true)
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 8, repeats: true) { [weak self] _ in
            guard let self, self.sheet == .none, !self.working else { return }
            self.refresh(checkPassword: false)
        }
    }

    func disappeared() {
        timer?.invalidate()
        timer = nil
        if sheet == .enrolling { cancelEnroll() }
    }

    func refresh(checkPassword: Bool) {
        HFPClient.shared.send(HFP_OP_SETTINGS_GET) { [weak self] r in
            guard let self else { return }
            self.loaded = true
            guard let r else { self.banner = .noService; return }
            if !r.ok {
                if r.error == HFP_ERR_BAD_REQUEST { self.serviceTooOld() } else { self.banner = .noService }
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
            case HFP_REASON_ATTEMPTS: banner = .passwordRequired("after too many unrecognised fingers")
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
        default: refresh(checkPassword: true)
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
        sheet = .none
        sheetError = ""
        working = false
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
            enrollRetry = m.message.isEmpty ? "Try again." : m.message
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
