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
import UniformTypeIdentifiers

/// Semikolon is the app for CSV and TSV only, but opens other delimited text when asked to: any
/// file that is not one of its own types is read as a table.
final class DocumentController: NSDocumentController {
    /// What the open panels offer besides the two types of the app, without claiming them.
    nonisolated static let openableTypes: [UTType] = [.commaSeparatedText, .tabSeparatedText, .delimitedText, .plainText]
        + ["tab", "psv", "dsv"].compactMap { UTType(filenameExtension: $0) }

    /// A foreign file keeps its own type: as CSV, saving would aim at a neighbour named „.csv“,
    /// which the sandbox does not allow.
    override func documentClass(forType typeName: String) -> AnyClass? {
        super.documentClass(forType: typeName) ?? CSVDocument.self
    }

    override func beginOpenPanel(_ openPanel: NSOpenPanel, forTypes inTypes: [String]?,
                                 completionHandler: @escaping (Int) -> Void) {
        super.beginOpenPanel(openPanel, forTypes: inTypes.map { $0 + Self.openableTypes.map(\.identifier) },
                             completionHandler: completionHandler)
    }
}
