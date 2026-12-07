//
//  WideLayout.swift
//  Make Forever QR Codes
//
//  The app decides its layout in one place, from the whole screen, all at once:
//  how big it is, which way it's turned, and (iPhone Duo) where the fold is.
//  Every screen reads that same answer, so opening, closing or turning the
//  phone or iPad switches in one step, without in-between screens.
//
//  - Wide layouts: when the screen is big both ways. That's an iPad (unless in
//    a narrow split screen) and an iPhone Duo when it's open. A closed Duo, or
//    any other iPhone (even a big one turned sideways), keeps the iPhone layout.
//  - Side by side: wide and wider than tall, or the Duo half-closed like a book.
//

import SwiftUI
import UIKit

struct ScreenLayout: Equatable {
    var size: CGSize = .zero
    /// iPhone Duo half-closed: the fold (nil otherwise).
    var fold: Fold? = nil

    /// Big both ways (iPad, open iPhone Duo).
    var isWide: Bool { fold != nil || min(size.width, size.height) >= 580 }
    /// Wider than tall.
    var isLandscape: Bool { size.width > size.height }
    /// Two sides: wide and sideways, or the Duo half-closed.
    var sideBySide: Bool { fold != nil || (isWide && isLandscape) }
}

extension EnvironmentValues {
    @Entry var screenLayout = ScreenLayout()
}

/// Measures the whole screen and hands the layout to everything inside, in the
/// same moment it changes (no waiting, no animation in between).
///
/// The keyboard doesn't count: typing must never switch the layout. Without
/// this, a 13-inch iPad standing up looked "sideways" once the keyboard took
/// the bottom of the screen, the form jumped across and the text box lost the
/// cursor (same for the open iPhone Duo, which fell back to the iPhone layout).
struct ScreenLayoutReader<Content: View>: View {
    @ViewBuilder var content: Content
    /// The screen measured as if the keyboard weren't there.
    @State private var sizeWithoutKeyboard: CGSize = .zero

    var body: some View {
        GeometryReader { proxy in
            let layout = ScreenLayout(size: layoutSize(proxy.size), fold: Fold.find(in: proxy))
            content
                .environment(\.screenLayout, layout)
                .transaction(value: layout) { $0.animation = nil }
        }
        .background {
            GeometryReader { full in
                Color.clear
                    .onChange(of: full.size, initial: true) { _, size in
                        sizeWithoutKeyboard = size
                    }
            }
            .ignoresSafeArea(.keyboard)
        }
    }

    /// The keyboard only ever takes height, never width. So when the width is
    /// the same, use the height without the keyboard. When the width changed
    /// (turning the iPad, resizing a split screen) the measurement may be a
    /// moment old, so the live size is used and the layout still switches in one step.
    private func layoutSize(_ size: CGSize) -> CGSize {
        guard sizeWithoutKeyboard.width == size.width,
              sizeWithoutKeyboard.height > size.height else { return size }
        return CGSize(width: size.width, height: sizeWithoutKeyboard.height)
    }
}

/// What to call this device in the app's text: "iPad" on iPad, "iPhone" on iPhone.
enum Device {
    @MainActor
    static var name: String {
        UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone"
    }
}
