// Sheets.swift - the cards that slide over the pane (add, delete, passwords)
// SPDX-License-Identifier: GPL-2.0-or-later
//
// Shown as real sheets (as HuaweiSMCGUI does, which works in System Settings' helper process):
// a card drawn inside the page could sit off-screen, since System Settings scrolls the page.

import SwiftUI
import AppKit

struct SheetCard: View {
    @ObservedObject var model: PaneModel

    var body: some View {
        VStack(spacing: 0) {
            content
        }
        .padding(20)
        .frame(width: 380)
    }

    @ViewBuilder private var content: some View {
        switch model.sheet {
        case .none:
            EmptyView()
        case .enrollName:
            EnrollNameCard(model: model)
        case .enrolling:
            EnrollingCard(model: model)
        case .enrolled(let label):
            EnrolledCard(model: model, label: label)
        case .delete(let f):
            PasswordCard(model: model,
                         symbol: "trash", symbolColor: Color(nsColor: .systemRed),
                         title: "Delete “\(f.label)”?",
                         text: "This fingerprint will no longer unlock your Mac or approve requests. Enter your login password to delete it.",
                         action: "Delete", destructive: true) { model.delete(f, password: $0) }
        case .storePassword(let sw):
            StorePasswordCard(model: model, sw: sw)
        case .adminPassword(let sw, let on):
            PasswordCard(model: model,
                         symbol: "lock.fill", symbolColor: .secondary,
                         title: "\(on ? "Turn On" : "Turn Off") “\(sw.title)”",
                         text: "This changes a setting for everyone on this Mac. Enter your password to allow this.",
                         action: on ? "Turn On" : "Turn Off", destructive: false) { model.setSwitch(sw, on, password: $0) }
        case .calibrate:
            CalibrateCard(model: model)
        case .useFor:
            UseForCard(model: model)
        case .uninstall:
            UninstallCard(model: model)
        case .password:
            PasswordCard(model: model,
                         symbol: "touchid", symbolColor: Color(nsColor: .systemRed),
                         title: "Turn On Fingerprint",
                         text: "\(model.banner.text) Enter your login password once to use your fingerprint again.",
                         action: "OK", destructive: false) { model.enterPassword($0) }
        }
    }
}

// MARK: - pieces

struct CardHeader: View {
    var symbol: String
    var color: Color
    var title: String
    var text: String

    var body: some View {
        VStack(spacing: 10) {
            if symbol == "touchid" {
                FingerprintSymbol(size: 40)
            } else {
                Image(systemName: symbol)
                    .font(.system(size: 30))
                    .foregroundStyle(color)
            }
            Text(title)
                .font(.headline)
                .multilineTextAlignment(.center)
            Text(text)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, 14)
    }
}

struct ErrorLine: View {
    let text: String
    var body: some View {
        if !text.isEmpty {
            Text(text)
                .font(.callout)
                .foregroundStyle(Color(nsColor: .systemRed))
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.top, 8)
        }
    }
}

struct CardButtons: View {
    var cancel: () -> Void
    var action: String
    var destructive = false
    var enabled = true
    var working = false
    var perform: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            if working { ProgressView().controlSize(.small) }
            Spacer()
            Button("Cancel", action: cancel)
                .keyboardShortcut(.cancelAction)
            Button(role: destructive ? ButtonRole.destructive : nil, action: perform) {
                Text(action).frame(minWidth: 60)
            }
            .keyboardShortcut(.defaultAction)
            .disabled(!enabled || working)
        }
        .padding(.top, 16)
    }
}

/// A title, a text, one password field and two buttons.
struct PasswordCard: View {
    @ObservedObject var model: PaneModel
    var symbol: String
    var symbolColor: Color
    var title: String
    var text: String
    var action: String
    var destructive: Bool
    var perform: (String) -> Void
    @State private var password = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 0) {
            CardHeader(symbol: symbol, color: symbolColor, title: title, text: text)
            SecureField("Password", text: $password)
                .textFieldStyle(.roundedBorder)
                .focused($focused)
                .onSubmit(go)
            ErrorLine(text: model.sheetError)
            CardButtons(cancel: model.closeSheet, action: action, destructive: destructive,
                        enabled: !password.isEmpty, working: model.working, perform: go)
        }
        .onAppear { focused = true }
        .onChange(of: model.sheetError) { e in if !e.isEmpty { password = ""; focused = true } }
    }

    private func go() {
        guard !password.isEmpty, !model.working else { return }
        model.sheetError = ""
        perform(password)
    }
}

// MARK: - add a fingerprint

struct EnrollNameCard: View {
    @ObservedObject var model: PaneModel
    @State private var name = ""
    @State private var password = ""
    @FocusState private var field: Int?

    var body: some View {
        VStack(spacing: 0) {
            CardHeader(symbol: "touchid", color: Color(nsColor: .systemRed), title: "Add Fingerprint",
                       text: "Name the finger, then enter your login password to add it.")
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 10) {
                GridRow {
                    Text("Name").gridColumnAlignment(.trailing)
                    TextField(model.nextLabel, text: $name)
                        .textFieldStyle(.roundedBorder)
                        .focused($field, equals: 0)
                        .onSubmit { field = 1 }
                }
                GridRow {
                    Text("Password")
                    SecureField("Required", text: $password)
                        .textFieldStyle(.roundedBorder)
                        .focused($field, equals: 1)
                        .onSubmit(go)
                }
            }
            ErrorLine(text: model.sheetError)
            CardButtons(cancel: model.closeSheet, action: "OK", enabled: !password.isEmpty,
                        working: model.working, perform: go)
        }
        .onAppear { field = 0 }
    }

    private func go() {
        guard !password.isEmpty else { return }
        model.startEnroll(label: name, password: password)
        password = ""
    }
}

struct EnrollingCard: View {
    @ObservedObject var model: PaneModel
    @State private var nudge = false

    var body: some View {
        VStack(spacing: 12) {
            Text(title).font(.headline)
            Text(text)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: 34, alignment: .top)
            Group {
                if model.enrollPhase == .starting || model.enrollPhase == .calibrating {
                    NoTouchFingerprint()
                } else {
                    EnrollRidges(lit: lit)
                }
            }
                .scaleEffect(model.enrollPhase == .lift ? 0.97 : 1)
                .offset(x: nudge ? 6 : 0)
                .animation(.easeOut(duration: 0.15), value: model.enrollPhase)
                .padding(.vertical, 6)
            Text(model.enrollRetry.isEmpty ? " " : model.enrollRetry)
                .font(.callout)
                .foregroundStyle(Color(nsColor: .systemOrange))
            ErrorLine(text: model.sheetError)
            HStack {
                Spacer()
                Button(model.sheetError.isEmpty ? "Cancel" : "Close") { model.closeSheet() }
                    .keyboardShortcut(.cancelAction)
                if model.enrollPhase == .adjust && model.sheetError.isEmpty {
                    Button("Continue") { model.continueEnroll() }
                        .keyboardShortcut(.defaultAction)
                }
            }
        }
        .onChange(of: model.enrollRetry) { r in
            guard !r.isEmpty else { return }
            withAnimation(.interpolatingSpring(stiffness: 900, damping: 8)) { nudge = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                withAnimation(.interpolatingSpring(stiffness: 900, damping: 8)) { nudge = false }
            }
        }
    }

    private var lit: Int {
        let stages = max(1, model.enrollStages)
        return min(Ridges.big.count, Int((Double(model.enrollStage) / Double(stages) * Double(Ridges.big.count)).rounded()))
    }

    // Wording after Apple's Touch ID setup.
    private var title: String {
        switch model.enrollPhase {
        case .calibrating, .starting: return "Getting Ready"
        case .adjust: return "Adjust Your Grip"
        case .place, .lift: return model.enrollRound >= 2 ? "Adjust Your Grip" : "Place Your Finger"
        }
    }

    private var text: String {
        switch model.enrollPhase {
        case .calibrating, .starting: return "Keep your finger off the reader for a moment."
        case .adjust: return "Next, place the edges of your fingertip on the reader, instead of the centre."
        case .place, .lift: return model.enrollRound >= 2 ? "Place the edges of your fingertip on the reader."
                                                         : "Lift and rest your finger on the reader repeatedly."
        }
    }
}

struct EnrolledCard: View {
    @ObservedObject var model: PaneModel
    let label: String

    var body: some View {
        VStack(spacing: 12) {
            EnrollRidges(lit: Ridges.big.count)
            Text("Fingerprint Is Ready").font(.headline)
            Text(model.firstFinger ? "Next, choose what your fingerprint is used for."
                                   : "“\(label)” works wherever fingerprint is turned on below.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                if model.firstFinger {
                    Button("Continue") { model.showUseFor() }
                        .keyboardShortcut(.defaultAction)
                } else {
                    Button("Done") { model.closeSheet() }
                        .keyboardShortcut(.defaultAction)
                }
            }
            .padding(.top, 4)
        }
    }
}

// MARK: - after the first finger: "Use Fingerprint For" (like a Mac's Touch ID setup)

struct UseForCard: View {
    @ObservedObject var model: PaneModel
    @State private var chosen: Set<Switch> = []
    @State private var password = ""
    @State private var ready = false
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            CardHeader(symbol: "touchid", color: Color(nsColor: .systemRed), title: "Use Fingerprint For",
                       text: "Choose what your fingerprint can do. You can change this later in Fingerprint & Password.")
            VStack(alignment: .leading, spacing: 8) {
                ForEach(model.useForChoices) { sw in
                    Toggle(isOn: Binding(get: { chosen.contains(sw) },
                                         set: { if $0 { chosen.insert(sw) } else { chosen.remove(sw) } })) {
                        Text(sw.title)
                    }
                    .toggleStyle(.checkbox)
                }
            }
            .padding(.leading, 4)
            if chosen.contains(.unlock) || chosen.contains(.autofill) {
                HStack(alignment: .top) {
                    Text("Unlocking and password prompts also need “HFP Agent” turned on in Privacy & Security › Accessibility.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    Button("Open Settings…") { model.openAccessibility() }
                }
                .padding(.top, 12)
            }
            if model.setupPassword == nil {
                SecureField("Password", text: $password)
                    .textFieldStyle(.roundedBorder)
                    .focused($focused)
                    .onSubmit(go)
                    .padding(.top, 12)
            }
            ErrorLine(text: model.sheetError)
            HStack(spacing: 10) {
                if model.working { ProgressView().controlSize(.small) }
                Spacer()
                Button("Not Now") { model.closeSheet() }
                    .keyboardShortcut(.cancelAction)
                    .disabled(model.working)
                Button(action: go) { Text("Turn On").frame(minWidth: 60) }
                    .keyboardShortcut(.defaultAction)
                    .disabled(chosen.isEmpty || model.working || (model.setupPassword == nil && password.isEmpty))
            }
            .padding(.top, 16)
        }
        .onAppear {
            guard !ready else { return }
            ready = true
            // every use ticked; waking from sleep is a power setting, so it starts unticked
            chosen = Set(model.useForChoices.filter { $0 != .wake })
            focused = model.setupPassword == nil
        }
    }

    private func go() {
        guard !model.working, !chosen.isEmpty else { return }
        model.applyUseFor(model.useForChoices.filter { chosen.contains($0) }, password: password)
    }
}

// MARK: - uninstall everything

struct UninstallCard: View {
    @ObservedObject var model: PaneModel

    var body: some View {
        VStack(spacing: 0) {
            CardHeader(symbol: "trash", color: Color(nsColor: .systemRed),
                       title: "Uninstall Fingerprint & Password?",
                       text: "This removes the fingerprint service and this pane completely: your fingerprints, every setting, the stored login password and the logs. sudo, administrator requests and the lock screen go back to your password only. System Settings closes when it’s done.")
            ErrorLine(text: model.sheetError)
            HStack(spacing: 10) {
                if model.working {
                    ProgressView().controlSize(.small)
                    Text("Uninstalling…").font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Cancel") { model.closeSheet() }
                    .keyboardShortcut(.cancelAction)
                    .disabled(model.working)
                Button(role: .destructive) { model.uninstallEverything() } label: {
                    Text("Uninstall…").frame(minWidth: 60)
                }
                .keyboardShortcut(.defaultAction)
                .disabled(model.working)
            }
            .padding(.top, 16)
        }
    }
}

// MARK: - recalibrate the reader

struct CalibrateCard: View {
    @ObservedObject var model: PaneModel

    var body: some View {
        VStack(spacing: 12) {
            Text(title).font(.headline)
            Text(text)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: 34, alignment: .top)
            Group {
                switch model.calibratePhase {
                case .off: NoTouchFingerprint()
                case .touch: EnrollRidges(lit: 0)
                case .done: EnrollRidges(lit: Ridges.big.count)
                }
            }
            .padding(.vertical, 6)
            ErrorLine(text: model.sheetError)
            HStack {
                Spacer()
                if model.calibratePhase == .done || !model.sheetError.isEmpty {
                    Button("Done") { model.closeSheet() }.keyboardShortcut(.defaultAction)
                } else {
                    Button("Cancel") { model.closeSheet() }.keyboardShortcut(.cancelAction)
                }
            }
        }
    }

    private var title: String {
        switch model.calibratePhase {
        case .off: return "Keep Your Finger Off"
        case .touch: return "Touch the Reader Once"
        case .done: return "Reader Recalibrated"
        }
    }

    private var text: String {
        switch model.calibratePhase {
        case .off: return "The reader is measuring itself with nothing on it. Don’t touch it for a moment."
        case .touch: return "Rest any finger on the reader to confirm the new calibration."
        case .done: return "If a finger is still recognised poorly, delete it and add it again."
        }
    }
}

// MARK: - the stored login password (lock screen, autofill)

struct StorePasswordCard: View {
    @ObservedObject var model: PaneModel
    let sw: Switch?
    @State private var password = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            CardHeader(symbol: "touchid", color: Color(nsColor: .systemRed), title: title,
                       text: "This Mac has no Secure Enclave, so after your finger is recognised your login password is typed in for you. It’s kept in the System keychain, readable only by the system.")
            Text("1. Enter your login password").font(.callout.weight(.semibold))
            SecureField("Password", text: $password)
                .textFieldStyle(.roundedBorder)
                .focused($focused)
                .onSubmit(go)
                .padding(.top, 6)
            Text("2. Allow the unlock helper").font(.callout.weight(.semibold)).padding(.top, 14)
            HStack(alignment: .top) {
                Text("Turn on “HFP Agent” in Privacy & Security › Accessibility so it can type the password.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                Button("Open Settings…") { model.openAccessibility() }
            }
            .padding(.top, 6)
            ErrorLine(text: model.sheetError)
            CardButtons(cancel: model.closeSheet, action: sw == nil ? "Save" : "Turn On",
                        enabled: !password.isEmpty, working: model.working, perform: go)
        }
        .onAppear { focused = true }
        .onChange(of: model.sheetError) { e in if !e.isEmpty { password = ""; focused = true } }
    }

    private var title: String {
        switch sw {
        case .some(.unlock): return "Unlock Your Mac with a Fingerprint"
        case .some(.autofill): return "Use Your Fingerprint for Autofill"
        default: return model.passwordStored ? "Update Your Stored Password" : "Store Your Login Password"
        }
    }

    private func go() {
        guard !password.isEmpty, !model.working else { return }
        model.sheetError = ""
        model.storePassword(password, then: sw)
    }
}
