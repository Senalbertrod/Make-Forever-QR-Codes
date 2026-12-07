//
//  WidgetCodes.swift
//  MF QR Code Widget
//
//  Reads the codes the app shared with the widget, and remembers which code
//  each widget size is showing.
//

import Foundation
import WidgetKit

/// One code as the widget sees it. The same struct lives in the app (WidgetSync.swift).
struct WidgetCode: Codable, Identifiable {
    var id: UUID
    var name: String
    var symbol: String
    var png: Data
}

enum WidgetStore {
    static let appGroup = "group.com.senalbert.Make-Forever-QR-Codes"
    static let fileName = "widget-codes.plist"

    enum Result {
        /// The codes, in My Codes order (empty: none added yet).
        case codes([WidgetCode])
        /// The iPhone or iPad is locked, so the file can't be read.
        case locked
    }

    static func load() -> Result {
        guard let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)?
            .appending(path: fileName) else { return .codes([]) }
        // Nothing added yet (the file only appears once the app shares codes).
        guard FileManager.default.fileExists(atPath: url.path) else { return .codes([]) }
        // The file is locked by the encryption until the iPhone or iPad is unlocked.
        guard let data = try? Data(contentsOf: url) else { return .locked }
        return .codes((try? PropertyListDecoder().decode([WidgetCode].self, from: data)) ?? [])
    }

    // MARK: - Which code each widget size is showing

    private static var defaults: UserDefaults? { UserDefaults(suiteName: appGroup) }

    static func shown(for family: String) -> UUID? {
        defaults?.string(forKey: "widgetShown.\(family)").flatMap(UUID.init(uuidString:))
    }

    static func show(_ id: UUID?, for family: String) {
        defaults?.set(id?.uuidString, forKey: "widgetShown.\(family)")
    }
}

extension WidgetFamily {
    /// A name to remember the shown code by (each size keeps its own).
    var key: String { String(describing: self) }
}
