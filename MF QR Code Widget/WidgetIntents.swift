//
//  WidgetIntents.swift
//  MF QR Code Widget
//
//  The widget's two buttons: tap a name to show its code, and Back to the list.
//  They run inside the widget, without opening the app.
//

import AppIntents
import WidgetKit

struct ShowCodeIntent: AppIntent {
    static let title: LocalizedStringResource = "Show Code"
    static let isDiscoverable = false

    @Parameter(title: "Code") var codeID: String
    @Parameter(title: "Widget Size") var family: String

    init() {}

    init(code: UUID, family: WidgetFamily) {
        self.codeID = code.uuidString
        self.family = family.key
    }

    func perform() async throws -> some IntentResult {
        WidgetStore.show(UUID(uuidString: codeID), for: family)
        return .result()
    }
}

struct BackToListIntent: AppIntent {
    static let title: LocalizedStringResource = "Back to List"
    static let isDiscoverable = false

    @Parameter(title: "Widget Size") var family: String

    init() {}

    init(family: WidgetFamily) {
        self.family = family.key
    }

    func perform() async throws -> some IntentResult {
        WidgetStore.show(nil, for: family)
        return .result()
    }
}
