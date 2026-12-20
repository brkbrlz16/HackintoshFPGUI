// PromptView.swift - the panel's content, after macOS's Touch ID authentication panel
// SPDX-License-Identifier: GPL-2.0-or-later

import SwiftUI
import AppKit

struct PromptView: View {
    @ObservedObject var state: PromptState
    var usePassword: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .bottomTrailing) {
                if let icon = state.appIcon {
                    Image(nsImage: icon)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 64, height: 64)
                } else {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 40))
                        .foregroundStyle(.secondary)
                        .frame(width: 64, height: 64)
                }
            }
            .padding(.top, 22)
            .accessibilityHidden(true)

            Text(state.appName)
                .font(.system(size: 13, weight: .bold))
                .multilineTextAlignment(.center)
                .padding(.top, 12)

            Text(message)
                .font(.system(size: 11))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6)
                .padding(.horizontal, 22)

            FingerprintSymbol(size: 48)
                .padding(.top, 18)
                .accessibilityLabel("Fingerprint sensor")

            Text(state.retry.isEmpty ? " " : state.retry)
                .font(.system(size: 11))
                .foregroundStyle(Color(nsColor: .systemRed))
                .padding(.top, 8)
                .accessibilityHidden(state.retry.isEmpty)

            VStack(spacing: 8) {
                // No Cancel: macOS doesn't let us end the request from here (it would only open
                // the password dialog anyway). Esc = Use Password, where macOS's Cancel works.
                Button(action: usePassword) {
                    Text("Use Password…").frame(maxWidth: .infinity)
                }
                .controlSize(.large)
                .keyboardShortcut(.cancelAction)
            }
            .padding(.horizontal, 22)
            .padding(.top, 14)
            .padding(.bottom, 20)
        }
        .frame(width: 280)
    }

    private var message: String {
        if state.isAutofill {
            return "\(state.appName) wants to fill in your login password. Touch the fingerprint sensor, or click Use Password… to type it yourself."
        }
        if state.isSudo {
            return "\(state.appName) is trying to run a command as an administrator. Touch the fingerprint sensor, or click Use Password… to type your password in \(state.appName)."
        }
        return "\(state.appName) is trying to \(state.action). Touch the fingerprint sensor or enter your password to allow this."
    }
}
