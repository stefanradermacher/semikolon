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

/// Addresses used in the About window and the Help menu, kept in one place.
enum AppLinks {
    static let moreProjects = URL(string: "https://stefanradermacher.com/projects")!
    static let productPage = URL(string: "https://stefanradermacher.com/projects/semikolon")!
    static let help = URL(string: "https://stefanradermacher.com/projects/semikolon/support")!
    static let privacy = URL(string: "https://stefanradermacher.com/projects/semikolon/datenschutz")!
    static let sourceCode = URL(string: "https://github.com/stefanradermacher/semikolon")!
    static let reportIssue = URL(string: "https://github.com/stefanradermacher/semikolon/issues/new")!

    /// Opens the manual that comes with the app, in the language of the app, in the default
    /// PDF viewer. It lives in the bundle, so it matches this version and needs no network.
    static func openManual() {
        let german = Bundle.main.preferredLocalizations.first?.hasPrefix("de") == true
        guard let url = Bundle.main.url(forResource: german ? "Semikolon-Handbuch" : "Semikolon-Manual", withExtension: "pdf")
        else { return NSSound.beep() }
        NSWorkspace.shared.open(url)
    }
}

/// A small window with SwiftUI content and no visible title bar, for "About" and "Support".
/// Each is made once and shown again; closing only hides it.
final class InfoWindowController: NSWindowController, NSWindowDelegate {
    static let about = InfoWindowController(title: String(localized: "Über Semikolon"), content: AboutView())
    static let support = InfoWindowController(title: String(localized: "Semikolon unterstützen"), content: SupportView())

    /// The size is set here, not through `sizingOptions = .preferredContentSize`: there the window
    /// changed its own size in the middle of a layout pass, which changed the safe area under the
    /// title bar, which asked for the next pass. On macOS 15 AppKit could end the app over this
    /// ("more Update Constraints in Window passes than there are views").
    private init(title: String, content: some View) {
        let style: NSWindow.StyleMask = [.titled, .closable, .fullSizeContentView]
        let titleBarHeight = NSWindow.frameRect(forContentRect: .zero, styleMask: .titled).height
        let resizer = Resizer()
        let sized = content
            .padding(.top, titleBarHeight)
            .onGeometryChange(for: CGSize.self, of: \.size) { size in
                // Not at once: this can come from within a layout pass.
                DispatchQueue.main.async { resizer.window?.fitContent(to: size) }
            }
        let controller = NSHostingController(rootView: sized.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top))
        controller.sizingOptions = []
        controller.safeAreaRegions = []
        let window = NSWindow(contentViewController: controller)
        window.styleMask = style
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.title = title
        window.isMovableByWindowBackground = true
        window.isRestorable = false
        window.isReleasedWhenClosed = false
        window.standardWindowButton(.miniaturizeButton)?.isHidden = true
        window.standardWindowButton(.zoomButton)?.isHidden = true
        // The right size from the start, so that the window can be centered before it shows.
        window.fitContent(to: NSHostingController(rootView: sized).sizeThatFits(in: CGSize(width: 440, height: 10_000)))
        super.init(window: window)
        window.delegate = self
        resizer.window = window
    }

    /// Lets the content reach the window, which is made after it.
    private final class Resizer {
        weak var window: NSWindow?
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func showWindow(_ sender: Any?) {
        if window?.isVisible != true { window?.center() }
        super.showWindow(sender)
    }
}

private extension NSWindow {
    /// Sets the size of the content and keeps the top edge in place.
    func fitContent(to size: CGSize) {
        let size = CGSize(width: size.width.rounded(.up), height: size.height.rounded(.up))
        guard size.width > 0, size.height > 0, frame.size != size else { return }
        setFrame(NSRect(x: frame.minX, y: frame.maxY - size.height, width: size.width, height: size.height), display: true)
    }
}

struct AboutView: View {
    @Environment(\.colorScheme) private var colorScheme

    private var version: String {
        let info = Bundle.main.infoDictionary ?? [:]
        let short = info["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info["CFBundleVersion"] as? String ?? "1"
        return "Version \(short) (\(build))"
    }

    private var copyright: String {
        Bundle.main.infoDictionary?["NSHumanReadableCopyright"] as? String ?? ""
    }

    var body: some View {
        VStack(spacing: 18) {
            header
            promises
            TipJarView()
            links
            footer
        }
        .padding(.horizontal, 28)
        .padding(.top, 8)
        .padding(.bottom, 20)
        .frame(width: 440)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var header: some View {
        VStack(spacing: 6) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 112, height: 112)
                .accessibilityHidden(true)
            Text(verbatim: "Semikolon")
                .font(.system(size: 26, weight: .semibold))
            Text(version)
                .font(.callout)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
            Text("Ein CSV-Editor.\nSuchen, filtern, bearbeiten – ohne die Datei umzudeuten.")
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 4)
            if let nameNote {
                Text(nameNote)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// Only for English readers: what the German app name means.
    private var nameNote: String? {
        guard Bundle.main.preferredLocalizations.first?.hasPrefix("en") == true else { return nil }
        return "“Semikolon” [zemiˈkoːlɔn] is the German word for “semicolon”."
    }

    /// What the app promises: free, open, without ads, without collecting data.
    private var promises: some View {
        VStack(alignment: .leading, spacing: 10) {
            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 8) {
                GridRow {
                    promise("Kostenlos", "gift")
                    promise("Open Source (Apache 2.0)", "chevron.left.forwardslash.chevron.right")
                }
                GridRow {
                    promise("Werbefrei", "rectangle.slash")
                    promise("Keine Datensammlung", "hand.raised")
                }
            }
            Text("Semikolon hat kein Tracking, keine Analyse und keine Werbung und baut selbst keine Verbindungen ins Internet auf; nur ein freiwilliges Trinkgeld läuft über den App Store. Deine Dateien und Einstellungen bleiben auf deinem Mac.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
    }

    private func promise(_ title: LocalizedStringKey, _ symbol: String) -> some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: symbol)
                .foregroundStyle(.tint)
                .frame(width: 18)
        }
        // Each column is only as wide as its longest entry, so nothing wraps.
        .fixedSize(horizontal: true, vertical: false)
    }

    private var links: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                monogram
                Link("Semikolon im Web", destination: AppLinks.productPage)
                separator
                Link("Weitere Werkzeuge von mir", destination: AppLinks.moreProjects)
            }
            HStack(spacing: 6) {
                Link("Hilfe", destination: AppLinks.help)
                separator
                Link("Quellcode auf GitHub", destination: AppLinks.sourceCode)
                separator
                Link("Datenschutz", destination: AppLinks.privacy)
            }
        }
        .font(.callout)
        .fixedSize()
    }

    private var separator: some View {
        Text(verbatim: "·").foregroundStyle(.secondary)
    }

    @ViewBuilder
    private var monogram: some View {
        let name = colorScheme == .dark ? "Monogram-Dark" : "Monogram"
        if let url = Bundle.main.url(forResource: name, withExtension: "png"),
           let image = NSImage(contentsOf: url) {
            Image(nsImage: image)
                .resizable()
                .frame(width: 18, height: 18)
                .opacity(0.8)
                .accessibilityHidden(true)
        }
    }

    private var footer: some View {
        VStack(spacing: 2) {
            Text("\(copyright) · Apache-Lizenz 2.0")
            Text("Nur Apple-Frameworks, keine Fremdkomponenten.")
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
    }
}
