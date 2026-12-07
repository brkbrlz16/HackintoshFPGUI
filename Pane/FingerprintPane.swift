// FingerprintPane.swift - the System Settings pane's entry point
// SPDX-License-Identifier: GPL-2.0-or-later
//
// System Settings (Tahoe) shows old-style panes from a helper process at the size the pane's
// view has when it loads, and scrolls that as a whole; later size changes are ignored. So the
// page is measured by SwiftUI itself before System Settings looks (sizeThatFits works before
// the view is on screen; fittingSize doesn't), at the width System Settings gives panes, and
// SwiftUI is told not to resize the view afterwards. Same approach as HuaweiSMCGUI 1.0.4+.
//
// The @objc name must match NSPrincipalClass in the bundle's Info.plist (PANE_CLASS in
// config.sh), so a rename of the Swift module never breaks loading.

import AppKit
import PreferencePanes
import SwiftUI

@objc(HFPFingerprintPane)
final class FingerprintPane: NSPreferencePane {
    private let model = PaneModel()
    private var host: NSHostingView<PaneView>?   // mainView doesn't keep the view alive

    override func loadMainView() -> NSView {
        model.refresh(checkPassword: true)
        let host = NSHostingView(rootView: PaneView(model: model))
        host.sizingOptions = []
        host.frame = NSRect(origin: .zero, size: pageSize())
        self.host = host
        mainView = host
        mainViewDidLoad()
        return host
    }

    /// The page's full size at the pane width, measured by SwiftUI.
    private func pageSize() -> NSSize {
        let measure = NSHostingController(rootView: PaneView(model: model))
        let fit = measure.sizeThatFits(in: NSSize(width: SettingsMetrics.paneWidth, height: 100_000))
        return NSSize(width: SettingsMetrics.paneWidth, height: max(300, ceil(fit.height)))
    }

    override func didSelect() {
        super.didSelect()
        model.appeared()
        if let host {
            let size = pageSize()
            if host.frame.size != size { host.setFrameSize(size) }
        }
    }

    override func willUnselect() {
        model.disappeared()
        super.willUnselect()
    }
}
