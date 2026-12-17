// PaneView.swift - "Fingerprint & Password", laid out like System Settings' own pages
// SPDX-License-Identifier: GPL-2.0-or-later
//
// Built from SettingsStyle.swift's groups and rows (not SwiftUI's Form), at a fixed width, so
// FingerprintPane can measure the page's height before System Settings reads it. System Settings
// sizes an old-style pane once, at load, so the height must never change afterwards: every row
// is always present, the status row is always there (it says "ready" when nothing is wrong),
// and texts don't grow or shrink with the state.

import SwiftUI
import AppKit

struct PaneView: View {
    @ObservedObject var model: PaneModel

    init(model: PaneModel) {
        _model = ObservedObject(wrappedValue: model)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsMetrics.groupSpacing) {
            SettingsGroup { StatusRow(model: model) }

            SettingsGroup(footer: introText,
                          note: "Touch the sensor to see which fingerprint it recognizes.",
                          showNote: !model.fingers.isEmpty && model.serviceUsable) {
                FingerTiles(model: model)
            }

            SettingsGroup(header: "Use fingerprint for:") {
                ForEach(Array(Switch.allCases.enumerated()), id: \.element) { i, sw in
                    if i > 0 { SettingsDivider() }
                    SwitchRow(model: model, sw: sw)
                }
            }

            SettingsGroup {
                SettingsRow(title: "Fingerprint sensor",
                            subtitle: "If your fingerprints aren’t recognized reliably, recalibrate the sensor.") {
                    Button("Recalibrate…") { model.startCalibrate() }
                        .disabled(!model.serviceUsable)
                }
            }

            SettingsGroup {
                SettingsRow(title: "A login password has been set for this user") {
                    Button("Change…") { model.openChangePassword() }
                }
                SettingsDivider()
                SettingsRow(title: "Stored login password", subtitle: storedText) {
                    Button(model.passwordStored ? "Update…" : "Store…") {
                        model.openSheet(.storePassword(nil))
                    }
                    .disabled(!model.serviceUsable)
                }
            }

            SettingsGroup {
                SettingsRow(title: "Uninstall Fingerprint & Password",
                            subtitle: "Removes Fingerprint & Password, your fingerprints and all settings from this Mac.") {
                    Button("Uninstall…") { model.openSheet(.uninstall) }
                }
            }

            HStack {
                Spacer()
                HelpButton { model.openHelp() }
                    .frame(width: 21, height: 21)
                    .help("Fingerprint & Password help")
            }
        }
        .padding(.horizontal, SettingsMetrics.pageInset)
        .padding(.top, SettingsMetrics.pageTopInset)
        .padding(.bottom, SettingsMetrics.pageInset)
        .frame(width: SettingsMetrics.paneWidth, alignment: .topLeading)
        .sheet(isPresented: Binding(get: { model.sheet != .none },
                                    set: { if !$0 { model.closeSheet() } })) {
            SheetCard(model: model)
        }
    }

    private var introText: String {
        "Use your fingerprint to unlock your Mac, approve administrator requests and use sudo in Terminal. Your password is required after your Mac restarts, or when your fingerprint hasn’t been used for 48 hours."
    }

    private var storedText: String {
        if !model.passwordStored { return "Required to unlock your Mac and autofill passwords with your fingerprint." }
        if !model.passwordValid { return "Out of date. Update it to match your new login password." }
        return "Stored in the System keychain, where only macOS can read it."
    }
}

// MARK: - status (always present, so the page height never changes)

struct StatusRow: View {
    @ObservedObject var model: PaneModel

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: ok ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .font(.system(size: 17))
                .foregroundStyle(ok ? Color(nsColor: .systemGreen) : Color(nsColor: .systemOrange))
            Text(text)
                .lineLimit(2)
                .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
            if let b = model.banner.button {
                Button(b) { model.bannerAction() }
                    .disabled(model.working && model.sheet == .none)
            }
        }
        .padding(.horizontal, SettingsMetrics.rowInsetH)
        .padding(.vertical, SettingsMetrics.rowInsetV)
        .frame(height: 52)
    }

    private var ok: Bool { model.banner == .none }

    private var text: String {
        if !model.loaded { return "Checking the fingerprint sensor…" }
        if ok {
            return model.fingers.isEmpty ? "Add a fingerprint to get started."
                                         : "Fingerprint is ready."
        }
        return model.banner.text
    }
}

// MARK: - fingers (like Apple's Touch ID pane)

struct FingerTiles: View {
    @ObservedObject var model: PaneModel

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 8) {
                ForEach(model.fingers) { f in
                    FingerTile(model: model, finger: f)
                }
                AddTile { model.openSheet(.enrollName) }
                    .disabled(!model.serviceUsable || model.banner == .noReader)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 14)
        }
        .frame(height: 124)
    }
}

struct FingerTile: View {
    @ObservedObject var model: PaneModel
    let finger: Finger
    @State private var hovering = false
    @State private var editing = false
    @State private var name = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 8) {
            ZStack(alignment: .topLeading) {
                Circle()
                    .fill(Color.primary.opacity(0.06))
                    .frame(width: 64, height: 64)
                    .overlay(FingerprintSymbol(size: 36))
                    .overlay(                       // this finger is on the reader (Apple's way)
                        Circle()
                            .strokeBorder(Color.accentColor, lineWidth: 3)
                            .opacity(model.touchedFinger == finger.id ? 1 : 0)
                            .animation(.easeOut(duration: 0.2), value: model.touchedFinger)
                    )
                if hovering && !editing {
                    Button {
                        model.openSheet(.delete(finger))
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 18))
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(Color(nsColor: .windowBackgroundColor), Color.secondary)
                    }
                    .buttonStyle(.plain)
                    .offset(x: -5, y: -5)
                    .help("Delete “\(finger.label)”")
                    .accessibilityLabel("Delete \(finger.label)")
                }
            }
            .frame(width: 64, height: 64)

            ZStack {
                if editing {
                    TextField("", text: $name)
                        .labelsHidden()
                        .textFieldStyle(.roundedBorder)
                        .multilineTextAlignment(.center)
                        .focused($focused)
                        .onSubmit(commit)
                        .onExitCommand { editing = false; name = finger.label }
                        .onChange(of: focused) { f in if !f { commit() } }
                } else {
                    Text(finger.label)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                        .onTapGesture { startEditing() }
                }
            }
            .frame(width: 100, height: 22)
        }
        .frame(width: 104)
        .onHover { hovering = $0 }
        .help(tooltip)
    }

    private var tooltip: String {
        var t = "Click the name to rename this fingerprint."
        if finger.learned > 0 { t += "\nRecognition has improved \(finger.learned) \(finger.learned == 1 ? "time" : "times") with use." }
        return t
    }

    private func startEditing() {
        name = finger.label
        editing = true
        DispatchQueue.main.async { focused = true }
    }

    private func commit() {
        guard editing else { return }
        editing = false
        model.rename(finger, to: name)
    }
}

struct AddTile: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Circle()
                    .strokeBorder(Color.secondary.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    .frame(width: 64, height: 64)
                    .overlay(Image(systemName: "plus").font(.system(size: 20)).foregroundStyle(.secondary))
                Text("Add Fingerprint")
                    .lineLimit(1)
                    .frame(height: 22)
            }
            .frame(width: 104)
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
        SettingsRow(title: sw.title, subtitle: sw.note) {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small).opacity(model.busySwitches.contains(sw) ? 1 : 0)
                Toggle("", isOn: Binding(get: { model.binding(for: sw) },
                                         set: { model.toggle(sw, to: $0) }))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    // Tahoe draws switches a size up: "mini" is System Settings' own switch (34 x 15 pt,
                    // as in Apple's panes and HuaweiSMC's); "small" came out 42 pt, the default 52 pt
                    .controlSize(.mini)
                    .disabled(!enabled)
                    .help(sw.systemWide && !model.isAdmin ? "Only an administrator can change this." : "")
            }
        }
    }

    private var enabled: Bool {
        model.serviceUsable && !model.busySwitches.contains(sw) && (!sw.systemWide || model.isAdmin)
    }
}

// MARK: - the round "?" button of System Settings' panes

struct HelpButton: NSViewRepresentable {
    let action: () -> Void

    func makeNSView(context: Context) -> NSButton {
        let b = NSButton(title: "", target: context.coordinator, action: #selector(Coordinator.click))
        b.bezelStyle = .helpButton
        b.setAccessibilityLabel("Help")
        return b
    }

    func updateNSView(_ nsView: NSButton, context: Context) {
        context.coordinator.action = action
    }

    func makeCoordinator() -> Coordinator { Coordinator(action: action) }

    final class Coordinator: NSObject {
        var action: () -> Void
        init(action: @escaping () -> Void) { self.action = action }
        @objc func click() { action() }
    }
}
