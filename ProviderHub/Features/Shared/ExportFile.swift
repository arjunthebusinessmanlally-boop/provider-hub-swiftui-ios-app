import CoreTransferable
import SwiftUI
import UniformTypeIdentifiers

/// Lets ShareLink offer JSON as a named file. The JSON is only built when shared.
struct ExportFile<Content: Encodable & Sendable>: Transferable {
    let name: String
    let content: Content

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .json) { export in
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(export.name)
            try JSONCoding.encoder().encode(export.content).write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
    }
}
