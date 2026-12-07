// FingerprintPane.swift - the System Settings pane's entry point
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The @objc name must match NSPrincipalClass in the bundle's Info.plist (PANE_CLASS in
// config.sh), so a rename of the Swift module never breaks loading.

import AppKit
import PreferencePanes
import SwiftUI

@objc(HFPFingerprintPane)
final class FingerprintPane: NSPreferencePane {
    private let model = PaneModel()
    private var host: NSView?        // mainView doesn't keep the view alive (an "assign" property)

    override func loadMainView() -> NSView {
        let host = NSHostingView(rootView: PaneView(model: model))
        self.host = host
        host.frame = NSRect(x: 0, y: 0, width: 668, height: 600)
        host.autoresizingMask = [.width, .height]
        mainView = host
        mainViewDidLoad()
        return host
    }

    override func didSelect() {
        super.didSelect()
        model.appeared()
    }

    override func willUnselect() {
        model.disappeared()
        super.willUnselect()
    }
}
