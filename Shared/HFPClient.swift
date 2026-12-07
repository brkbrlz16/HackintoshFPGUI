// HFPClient.swift - talking to hfpd (HackintoshFP's fingerprint service) from Swift
// SPDX-License-Identifier: GPL-2.0-or-later

import Foundation
import CHFP

/// A reply or event from the service, with typed getters.
struct HFPMessage {
    let raw: [String: Any]

    init(_ d: [String: Any]) { raw = d }

    var ok: Bool { bool(HFP_KEY_OK) }
    var error: String { string(HFP_KEY_ERROR) }
    var message: String { string(HFP_KEY_MESSAGE) }
    var event: String { string(HFP_KEY_EVENT) }

    func string(_ k: String) -> String { raw[k] as? String ?? "" }
    func bool(_ k: String) -> Bool { (raw[k] as? NSNumber)?.boolValue ?? false }
    func int(_ k: String) -> Int { (raw[k] as? NSNumber)?.intValue ?? 0 }
    func array(_ k: String) -> [HFPMessage] {
        (raw[k] as? [Any] ?? []).compactMap { ($0 as? [String: Any]).map(HFPMessage.init) }
    }

    /// What to show a person for a failed reply.
    var friendlyError: String {
        switch error {
        case HFP_ERR_BAD_PASSWORD: return "The password is incorrect."
        case HFP_ERR_LOCKED_OUT: return message.isEmpty ? "Too many incorrect passwords. Try again later." : sentence(message)
        case HFP_ERR_NO_DEVICE: return "The fingerprint reader isn’t responding."
        case HFP_ERR_BUSY: return "The fingerprint reader is busy. Try again in a moment."
        case HFP_ERR_NOT_ADMIN: return "Only an administrator can change this."
        case HFP_ERR_TIMEOUT: return "No finger was detected."
        case HFP_ERR_NO_PASSWORD: return "Your login password needs to be stored first."
        case HFP_ERR_PASSWORD_OUTDATED: return "The stored login password is out of date."
        case HFP_ERR_STORAGE: return "The change couldn’t be saved."
        case HFP_ERR_PASSWORD_REQUIRED: return "Your password is required to turn on fingerprint."
        case "": return "The fingerprint service didn’t answer."
        default:
            if message.isEmpty { return "Something went wrong (\(error))." }
            return sentence(message)
        }
    }

    /// "the reader is busy" -> "The reader is busy."
    private func sentence(_ s: String) -> String {
        guard let first = s.first else { return s }
        let rest = String(s.dropFirst())
        let end = s.hasSuffix(".") ? "" : "."
        return String(first).uppercased() + rest + end
    }
}

/// One shared connection. Every callback runs on the main queue.
final class HFPClient {
    static let shared = HFPClient()

    private var eventHandlers: [UUID: (HFPMessage) -> Void] = [:]
    private var resetHandlers: [UUID: () -> Void] = [:]
    private var started = false

    private func start() {
        guard !started else { return }
        started = true
        hfpc_start({ [weak self] d in
            guard let self, let dict = (d as NSDictionary?) as? [String: Any] else { return }
            let m = HFPMessage(dict)
            for h in self.eventHandlers.values { h(m) }
        }, { [weak self] in
            guard let self else { return }
            for h in self.resetHandlers.values { h() }
        })
    }

    @discardableResult
    func onEvent(_ h: @escaping (HFPMessage) -> Void) -> UUID {
        start()
        let id = UUID()
        eventHandlers[id] = h
        return id
    }

    @discardableResult
    func onReset(_ h: @escaping () -> Void) -> UUID {
        start()
        let id = UUID()
        resetHandlers[id] = h
        return id
    }

    func remove(_ id: UUID) {
        eventHandlers[id] = nil
        resetHandlers[id] = nil
    }

    /// Send a request; `reply` gets nil when the service isn't reachable.
    func send(_ op: String, _ fields: [String: Any] = [:], reply: ((HFPMessage?) -> Void)? = nil) {
        start()
        var req = fields
        req[HFP_KEY_OP] = op
        let cf = req as NSDictionary as CFDictionary
        if let reply {
            hfpc_send(cf) { d in
                reply(((d as NSDictionary?) as? [String: Any]).map(HFPMessage.init))
            }
        } else {
            hfpc_send(cf, nil)
        }
    }
}
