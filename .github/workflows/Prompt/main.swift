// main.swift - HFPPrompt: the Touch ID-style panel for administrator requests
// SPDX-License-Identifier: GPL-2.0-or-later
//
// A small background app (one per login session, started by a LaunchAgent). It says hello to
// hfpd; when an administrator request needs a finger, hfpd asks it to show the panel, updates
// it after a miss, and closes it when the request ends. The panel never sees a password: its
// buttons only tell hfpd "use the password instead" or "cancel the request".

import AppKit

let app = NSApplication.shared
let controller = PromptController()
app.delegate = controller
app.setActivationPolicy(.accessory)
app.run()
