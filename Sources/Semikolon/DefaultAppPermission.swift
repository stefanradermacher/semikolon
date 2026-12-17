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
import SwiftUI
import UniformTypeIdentifiers

/// Whether macOS lets Semikolon change default apps. It does not let every app in the sandbox: macOS 15
/// turns the request down without asking the user. Since macOS 26.4 it asks about every file
/// type, and then also on behalf of sandboxed apps (known for macOS 27). Where it does not, the
/// settings say how to do it in the Finder instead of offering a button that cannot work.
@MainActor
enum DefaultAppPermission {
    /// The version of macOS that turned a change down; after an update, it is worth another try.
    static let refusedKey = "defaultApp.refusedVersion"

    /// `refused` is the value of `refusedKey`, for views that follow it.
    static func isGranted(refused: String? = UserDefaults.standard.string(forKey: refusedKey)) -> Bool {
        allows(ProcessInfo.processInfo.operatingSystemVersion, refused: refused)
    }

    nonisolated static func allows(_ version: OperatingSystemVersion, refused: String?) -> Bool {
        (version.majorVersion, version.minorVersion) >= (26, 4) && refused != name(of: version)
    }

    nonisolated static func name(of version: OperatingSystemVersion) -> String {
        "\(version.majorVersion).\(version.minorVersion).\(version.patchVersion)"
    }

    enum Failure: Equatable {
        /// The user chose to keep the current app.
        case declined
        /// The sandbox does not allow the change.
        case refused
        case other
    }

    /// Why a change failed. Both a "keep" and the sandbox come as "The file could not be opened";
    /// only the error underneath tells them apart.
    nonisolated static func failure(_ error: any Error) -> Failure {
        var next: NSError? = error as NSError
        while let error = next {
            switch (error.domain, error.code) {
            case (NSOSStatusErrorDomain, -128), (NSCocoaErrorDomain, NSUserCancelledError): return .declined
            case (NSOSStatusErrorDomain, -54): return .refused
            default: next = error.userInfo[NSUnderlyingErrorKey] as? NSError
            }
        }
        return .other
    }

    /// Makes an app the default for a type; macOS asks the user to confirm. What is neither the
    /// user's choice nor the sandbox is reported here.
    static func setDefault(_ application: URL, for type: UTType) async {
        do {
            try await NSWorkspace.shared.setDefaultApplication(at: application, toOpen: type)
        } catch {
            switch failure(error) {
            case .declined:
                break
            case .refused:
                UserDefaults.standard.set(name(of: ProcessInfo.processInfo.operatingSystemVersion), forKey: refusedKey)
            case .other:
                show(String(localized: "Die Standard-App konnte nicht geändert werden."),
                     error.localizedDescription + "\n\n" + String(localized: "Im Finder geht es auch:") + " " + steps)
            }
        }
    }

    // MARK: The way through the Finder

    static var instructions: String { introduction + " " + steps }

    /// Tells how to do it in the Finder, if macOS has just turned the change down.
    static func explainIfRefused() {
        if !isGranted() { show(introduction, steps) }
    }

    private static var introduction: String {
        String(localized: "Unter dieser macOS-Version lässt sich die Standard-App nur im Finder festlegen.")
    }

    private static var steps: String {
        String(localized: "Wähle eine CSV- oder TSV-Datei aus, öffne „Ablage → Informationen“, wähle unter „Öffnen mit“ Semikolon und klicke auf „Alle ändern …“. Das gilt jeweils für eins der beiden Formate.")
    }

    private static func show(_ message: String, _ explanation: String) {
        let alert = NSAlert()
        alert.messageText = message
        alert.informativeText = explanation
        alert.runModal()
    }
}

/// Below the settings: how to make Semikolon the default in the Finder, until it is for everything.
struct DefaultAppInstructions: View {
    @State private var isNeeded = !DefaultAppOffer.isDefaultForAll

    var body: some View {
        Group {
            if isNeeded { Text(DefaultAppPermission.instructions) }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            isNeeded = !DefaultAppOffer.isDefaultForAll
        }
    }
}
