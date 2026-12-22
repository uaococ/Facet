// SPDX-License-Identifier: GPL-3.0-only
//
//  FacetLog.swift
//  App-wide, timestamped session log — same shape as GestaltX's:
//  "[HH:mm:ss] [tag] message" plain lines, monospaced text, share + clear.
//

import SwiftUI
import UIKit

@MainActor
final class FacetLog: ObservableObject {
    static let shared = FacetLog()

    @Published private(set) var lines: [String] = []
    private let capacity = 1200
    private var observer: NSObjectProtocol?

    private init() {
        // The hotd0g access layer forwards every step over this notification
        // (connected / bootstrap / carrier / grant / lease …), so the session
        // log reads like GestaltX's [worse_query] lines.
        observer = NotificationCenter.default.addObserver(
            forName: Notification.Name("CardFace.access.log"),
            object: nil,
            queue: nil
        ) { note in
            guard let message = note.userInfo?["message"] as? String else { return }
            FacetLog.shared.append("[hotd0g] \(message)")
        }
    }

    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "HH:mm:ss"
        return f
    }()

    /// Append one line from any thread.
    nonisolated func append(_ text: String) {
        let line = "[\(Self.formatter.string(from: .now))] \(text)"
        Task { @MainActor in
            self.lines.append(line)
            if self.lines.count > self.capacity {
                self.lines.removeFirst(self.lines.count - self.capacity)
            }
        }
    }

    func clear() { lines.removeAll() }

    var text: String { lines.joined(separator: "\n") + (lines.isEmpty ? "" : "\n") }
}

struct ShareSheet: UIViewControllerRepresentable {
    let export: TemporaryExport
    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: [export.url], applicationActivities: nil)
        controller.completionWithItemsHandler = { _, _, _, _ in export.cleanUp() }
        return controller
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
