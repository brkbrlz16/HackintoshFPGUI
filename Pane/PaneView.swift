// PaneView.swift - "Fingerprint & Password", laid out like System Settings' own panes
// SPDX-License-Identifier: GPL-2.0-or-later

import SwiftUI
import AppKit

struct PaneView: View {
    @ObservedObject var model: PaneModel

    var body: some View {
        ZStack {
            Form {
                if model.banner != .none {
                    Section { BannerRow(model: model) }
                }
                Section {
                    FingerTiles(model: model)
                } footer: {
                    Text("Use a fingerprint to unlock your Mac, approve administrator requests and run sudo in Terminal. Fingerprints stay on this Mac. After a restart, and every 48 hours, your password is needed once to turn them back on.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("Use fingerprint for") {
                    ForEach(Switch.allCases) { sw in
                        SwitchRow(model: model, sw: sw)
                    }
                }
                Section {
                    LabeledContent {
                        Button("Change…") { model.openChangePassword() }
                    } label: {
                        Text("A login password has been set for this user")
                    }
                    LabeledContent {
                        Button(model.passwordStored ? "Update…" : "Store…") {
                            model.openSheet(.storePassword(nil))
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Login password for the lock screen")
                            Text(storedText)
                                .font(.footnote)
                                .foregroundStyle(model.passwordStored && !model.passwordValid ? Color(nsColor: .systemOrange) : .secondary)
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .disabled(model.sheet != .none)

            if model.sheet != .none {
                Color.black.opacity(0.18)
                    .ignoresSafeArea()
                    .transition(.opacity)
                SheetCard(model: model)
                    .transition(.scale(scale: 0.96).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.18), value: model.sheet)
        .frame(minWidth: 560, idealWidth: 668, minHeight: 520)
    }

    private var storedText: String {
        if !model.passwordStored { return "Not stored. Needed to unlock and for autofill." }
        if !model.passwordValid { return "Out of date. Update it after changing your login password." }
        return "Stored in the System keychain, readable only by the system."
    }
}

// MARK: - banner

struct BannerRow: View {
    @ObservedObject var model: PaneModel

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: "info.circle")
                .font(.system(size: 18))
                .foregroundStyle(Color.accentColor)
            Text(model.banner.text)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            if let b = model.banner.button {
                Button(b) { model.bannerAction() }
            }
        }
        .padding(.vertical, 2)
    }
}

// MARK: - fingers

struct FingerTiles: View {
    @ObservedObject var model: PaneModel

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 18) {
                ForEach(model.fingers) { f in
                    FingerTile(model: model, finger: f)
                }
                AddTile { model.openSheet(.enrollName) }
                    .disabled(model.banner == .noService || model.banner == .noReader)
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 4)
        }
    }
}

struct FingerTile: View {
    @ObservedObject var model: PaneModel
    let finger: Finger
    @State private var hovering = false
    @State private var name = ""
    @FocusState private var editing: Bool

    var body: some View {
        VStack(spacing: 6) {
            ZStack(alignment: .topLeading) {
                Circle()
                    .fill(Color(nsColor: .controlBackgroundColor))
                    .overlay(Circle().strokeBorder(Color.secondary.opacity(0.25), lineWidth: 1))
                    .frame(width: 62, height: 62)
                    .overlay(FingerprintSymbol(size: 34))
                if hovering {
                    Button {
                        model.openSheet(.delete(finger))
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(Color(nsColor: .windowBackgroundColor))
                            .frame(width: 20, height: 20)
                            .background(Circle().fill(Color.secondary))
                            .shadow(color: .black.opacity(0.3), radius: 1, y: 1)
                    }
                    .buttonStyle(.plain)
                    .offset(x: -4, y: -4)
                    .help("Delete “\(finger.label)”")
                    .accessibilityLabel("Delete \(finger.label)")
                }
            }
            TextField("Name", text: $name)
                .textFieldStyle(.plain)
                .multilineTextAlignment(.center)
                .font(.callout)
                .frame(width: 90)
                .focused($editing)
                .onSubmit { model.rename(finger, to: name) }
                .onChange(of: editing) { now in
                    if !now { model.rename(finger, to: name) }
                }
            if finger.learned > 0 {
                Text("Improved \(finger.learned)×")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .help("Areas of this finger learned while you used it")
            }
        }
        .frame(width: 96)
        .onHover { hovering = $0 }
        .onAppear { name = finger.label }
        .onChange(of: finger.label) { name = $0 }
    }
}

struct AddTile: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Circle()
                    .strokeBorder(Color.secondary.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    .frame(width: 62, height: 62)
                    .overlay(Image(systemName: "plus").font(.system(size: 18)).foregroundStyle(.secondary))
                Text("Add Fingerprint")
                    .font(.callout)
                    .foregroundStyle(.primary)
            }
            .frame(width: 96)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - switches

struct SwitchRow: View {
    @ObservedObject var model: PaneModel
    let sw: Switch

    var body: some View {
        let on = Binding<Bool>(
            get: { model.binding(for: sw) },
            set: { model.toggle(sw, to: $0) })
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(sw.title)
                Text(note)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            if model.busySwitches.contains(sw) {
                ProgressView().controlSize(.small)
            }
            Toggle(sw.title, isOn: on)
                .labelsHidden()
                .toggleStyle(.switch)
                .disabled(!enabled)
        }
    }

    private var enabled: Bool {
        if model.busySwitches.contains(sw) { return false }
        if case .noService = model.banner { return false }
        if case .oldService = model.banner { return false }
        if sw.systemWide && !model.isAdmin { return false }
        return true
    }

    private var note: String {
        if sw.systemWide && !model.isAdmin { return sw.note + " Only an administrator can change this." }
        return sw.note
    }
}
