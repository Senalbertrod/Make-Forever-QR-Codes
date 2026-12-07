//
//  WidgetSync.swift
//  Make Forever QR Codes
//
//  Gives the Home Screen widget the codes the person added with the widget
//  button. The iPhone or iPad draws each code as a picture and keeps one small
//  file in a folder shared only with the widget (an App Group). The file is
//  locked by the iPhone's or iPad's encryption whenever it's locked, so nothing
//  can be read from it until Face ID, Touch ID or the passcode unlocks it.
//  The saved codes themselves stay where they always were.
//

import Foundation
import UIKit
import WidgetKit

/// One code as the widget sees it. The same struct lives in the widget.
struct WidgetCode: Codable, Identifiable {
    var id: UUID
    var name: String
    var symbol: String
    var png: Data
}

enum WidgetSync {
    static let appGroup = "group.com.senalbert.Make-Forever-QR-Codes"
    static let fileName = "widget-codes.plist"

    private static var fileURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)?
            .appending(path: fileName)
    }

    /// Call with the widget's codes (already in My Codes order) whenever they change.
    static func update(_ codes: [SavedCode]) {
        guard let url = fileURL else { return }
        let list = codes.compactMap { code -> WidgetCode? in
            guard let png = code.image(size: 600)?.pngData() else { return nil }
            return WidgetCode(id: code.id, name: code.name, symbol: code.type.symbol, png: png)
        }
        guard let data = try? PropertyListEncoder().encode(list) else { return }
        if let old = try? Data(contentsOf: url), old == data { return }
        do {
            try data.write(to: url, options: [.atomic, .completeFileProtection])
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            // Tried again the next time the widget's codes change.
        }
    }

    /// The widget may have been asked to update while the iPhone or iPad was
    /// locked (it then shows the lock). Ask again now that it's open.
    static func refresh() {
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// The same order as My Codes: favorites first (if any), then by the kinds'
    /// order chosen with Arrange, newest first inside each kind.
    static func ordered(_ codes: [SavedCode], typeOrder: [CodeType]) -> [SavedCode] {
        let newestFirst = codes.sorted { $0.createdAt > $1.createdAt }
        let parts = codes.contains(where: \.isFavorite)
            ? [newestFirst.filter(\.isFavorite), newestFirst.filter { !$0.isFavorite }]
            : [newestFirst]
        return parts.flatMap { part in typeOrder.flatMap { type in part.filter { $0.type == type } } }
    }
}
