// Copyright 2026 Stefan Radermacher
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

import AppKit

/// A small panel saying that something is going on, on its own or as a sheet over a window.
final class ProgressPanel {
    private let panel: NSPanel
    private let bar: NSProgressIndicator
    private let onCancel: (() -> Void)?

    /// With `cancel`, the panel has a button that calls it.
    init(_ text: String, cancel: (() -> Void)? = nil) {
        onCancel = cancel
        let extra: CGFloat = cancel == nil ? 0 : 36
        panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 320, height: 76 + extra), styleMask: [.titled], backing: .buffered,
                        defer: true)
        bar = NSProgressIndicator(frame: NSRect(x: 20, y: 18 + extra, width: 280, height: 16))
        panel.isReleasedWhenClosed = false
        panel.isRestorable = false
        let label = NSTextField(labelWithString: text)
        label.lineBreakMode = .byTruncatingMiddle
        label.frame = NSRect(x: 18, y: 44 + extra, width: 284, height: 17)
        bar.style = .bar
        bar.minValue = 0
        bar.maxValue = 1
        bar.startAnimation(nil)
        panel.contentView?.addSubview(label)
        panel.contentView?.addSubview(bar)
        if cancel != nil {
            let button = NSButton(title: String(localized: "Abbrechen"), target: self, action: #selector(cancelPressed))
            button.bezelStyle = .rounded
            button.keyEquivalent = "\u{1b}"
            button.frame = NSRect(x: 220, y: 10, width: 90, height: 24)
            panel.contentView?.addSubview(button)
        }
    }

    @objc private func cancelPressed() { onCancel?() }

    /// How much is done; until the first call the bar only shows that work goes on.
    func show(_ share: Double) {
        bar.isIndeterminate = false
        bar.doubleValue = share
    }

    func orderFront() {
        panel.center()
        panel.orderFront(nil)
    }

    func begin(on window: NSWindow) {
        window.beginSheet(panel)
    }

    func close() {
        panel.sheetParent?.endSheet(panel)
        panel.close()
    }
}
