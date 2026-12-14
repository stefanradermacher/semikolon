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

@main
final class AppDelegate: NSObject, NSApplicationDelegate {
    static func main() {
        let app = NSApplication.shared
        // The first document controller that is made is the one everybody gets.
        _ = DocumentController()
        let delegate = AppDelegate()
        app.delegate = delegate
        app.mainMenu = MainMenu.build()
        withExtendedLifetime(delegate) { app.run() }
    }

    private lazy var settings = SettingsWindowController()

    @objc func showSettings(_ sender: Any?) { settings.showWindow(sender) }

    @objc func showAbout(_ sender: Any?) { InfoWindowController.about.showWindow(sender) }
    @objc func showSupport(_ sender: Any?) { InfoWindowController.support.showWindow(sender) }
    @objc func openHelp(_ sender: Any?) { NSWorkspace.shared.open(AppLinks.help) }
    @objc func openManual(_ sender: Any?) { AppLinks.openManual() }
    @objc func openProductPage(_ sender: Any?) { NSWorkspace.shared.open(AppLinks.productPage) }
    @objc func openSourceCode(_ sender: Any?) { NSWorkspace.shared.open(AppLinks.sourceCode) }
    @objc func sendFeedback(_ sender: Any?) { NSWorkspace.shared.open(AppLinks.reportIssue) }

    func applicationShouldOpenUntitledFile(_ sender: NSApplication) -> Bool { false }

    /// Started without a file: the Open dialog is the useful start for a CSV editor.
    func applicationDidFinishLaunching(_ notification: Notification) {
        TipJar.shared.startListening()
        // Files that started the app arrive about now; the dialog would block them.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            if NSDocumentController.shared.documents.isEmpty, NSApp.windows.allSatisfy({ !$0.isVisible }) {
                NSDocumentController.shared.openDocument(nil)
            }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool { true }
}
