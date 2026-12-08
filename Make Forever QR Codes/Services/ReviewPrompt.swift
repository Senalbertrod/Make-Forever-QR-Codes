//
//  ReviewPrompt.swift
//  Make Forever QR Codes
//
//  When to show Apple's rating box (iPhone and iPad only).
//  Only right after you make and save a code, once you have saved at least
//  5 codes, and at most once per app version. Apple decides if the box really
//  shows (at most 3 times a year), so nothing else is added around it.
//
//  Two small settings, new in 1.2.1. They have safe defaults, and nothing
//  about how codes are saved changes.
//

import Foundation

enum ReviewPrompt {
    /// How many codes you have saved (made or scanned). Starts at 0.
    static let savedCountKey = "reviewSavedCount"
    /// The app version that last asked for a rating. Starts empty (never asked).
    static let lastAskedVersionKey = "reviewLastAskedVersion"

    /// Saves needed before the box is ever asked for.
    static let savesNeeded = 5

    private static var defaults: UserDefaults { .standard }

    private static var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    }

    /// Call after a new code is saved. `codesInMyCodes` is how many codes are
    /// saved now, so people who already had codes before 1.2.1 count them too.
    static func noteSaved(codesInMyCodes: Int) {
        let counted = defaults.integer(forKey: savedCountKey) + 1
        defaults.set(max(counted, codesInMyCodes), forKey: savedCountKey)
    }

    /// Whether it's a good time to ask: enough saves, and not yet in this version.
    static var shouldAsk: Bool {
        defaults.integer(forKey: savedCountKey) >= savesNeeded
            && defaults.string(forKey: lastAskedVersionKey) != currentVersion
    }

    /// Remember that this version has asked, so it asks no more until the next update.
    static func markAsked() {
        defaults.set(currentVersion, forKey: lastAskedVersionKey)
    }
}
