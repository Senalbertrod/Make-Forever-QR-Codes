//
//  CodesWidget.swift
//  MF QR Code Widget
//
//  The "My Codes" widget for the Home Screen and the widget page, in every size
//  (small, medium, large, and extra large on iPad). It lists the names of the
//  codes added with the widget button; tap a name to show its code, and Back
//  to return to the list.
//
//  Very private (think Wi-Fi passwords): while the iPhone or iPad is locked it
//  shows only a lock, not even the names. Everything appears after Face ID,
//  Touch ID or the passcode unlocks it.
//

import AppIntents
import SwiftUI
import WidgetKit

// MARK: - Timeline

struct CodesEntry: TimelineEntry {
    let date: Date
    /// nil: the iPhone or iPad is locked.
    let codes: [WidgetCode]?
    /// The code this widget size is showing (nil: the list).
    let shownID: UUID?
    /// The sample shown in the widget gallery (no real names).
    var isSample = false

    var shownCode: WidgetCode? {
        guard let shownID else { return nil }
        return codes?.first { $0.id == shownID }
    }
}

struct CodesProvider: TimelineProvider {
    func placeholder(in context: Context) -> CodesEntry {
        CodesEntry(date: .now, codes: Self.samples, shownID: nil, isSample: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (CodesEntry) -> Void) {
        // The gallery shows made-up names, never real ones.
        completion(context.isPreview ? placeholder(in: context) : entry(for: context.family))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CodesEntry>) -> Void) {
        let entry = entry(for: context.family)
        // Read while locked: try again later. Otherwise the app asks for an update when codes change.
        let policy: TimelineReloadPolicy = entry.codes == nil ? .after(.now.addingTimeInterval(15 * 60)) : .never
        completion(Timeline(entries: [entry], policy: policy))
    }

    private func entry(for family: WidgetFamily) -> CodesEntry {
        switch WidgetStore.load() {
        case .locked:
            CodesEntry(date: .now, codes: nil, shownID: nil)
        case .codes(let codes):
            CodesEntry(date: .now, codes: codes, shownID: WidgetStore.shown(for: family.key))
        }
    }

    private static let samples: [WidgetCode] = [
        WidgetCode(id: UUID(), name: String(localized: "Home Wi-Fi"), symbol: "wifi", png: Data()),
        WidgetCode(id: UUID(), name: String(localized: "My Website"), symbol: "link", png: Data()),
        WidgetCode(id: UUID(), name: String(localized: "Business Card"), symbol: "person.crop.rectangle", png: Data()),
        WidgetCode(id: UUID(), name: String(localized: "Guest Wi-Fi"), symbol: "wifi", png: Data()),
    ]
}

// MARK: - Widget

struct CodesWidget: Widget {
    let kind = "CodesWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: CodesProvider()) { entry in
            CodesWidgetView(entry: entry)
        }
        .configurationDisplayName("My Codes")
        .description("Codes you add with the widget button. Hidden until you unlock.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge])
        // Only the Home Screen and the widget page: not StandBy, CarPlay or a Mac.
        .disfavoredLocations([.standBy, .carPlay, .iPhoneWidgetsOnMac],
                             for: [.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge])
    }
}

// MARK: - Views

/// Opens My Codes in the app.
let myCodesURL = URL(string: "makeforeverqr://mycodes")!

struct CodesWidgetView: View {
    let entry: CodesEntry
    @Environment(\.widgetFamily) private var family
    /// Contains .privacy while the iPhone or iPad is locked.
    @Environment(\.redactionReasons) private var redaction

    var body: some View {
        Group {
            if entry.codes == nil || (redaction.contains(.privacy) && !entry.isSample) {
                LockedView()
            } else if let code = entry.shownCode {
                ShownCodeView(code: code)
                    .privacySensitive()
            } else if let codes = entry.codes, !codes.isEmpty {
                CodeListView(codes: codes, isSample: entry.isSample)
                    .privacySensitive()
            } else {
                EmptyCodesView()
            }
        }
        .containerBackground(.background, for: .widget)
        .widgetURL(myCodesURL)
    }
}

/// Locked: no names, no codes.
private struct LockedView: View {
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "lock.fill")
                .font(.title2)
                .foregroundStyle(.secondary)
            Text("Unlock to see your codes")
                .font(.footnote.weight(.medium))
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Unlocked, but no codes have been added yet.
private struct EmptyCodesView: View {
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "widget.small.badge.plus")
                .font(.title2)
                .foregroundStyle(.tint)
            Text("Tap the widget button on a code to add it here")
                .font(.footnote)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct WidgetHeader: View {
    var body: some View {
        Label("My Codes", systemImage: "qrcode")
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The names. As many as fit, in My Codes order, then "+3 more" (opens the app).
private struct CodeListView: View {
    let codes: [WidgetCode]
    var isSample = false
    @Environment(\.widgetFamily) private var family

    /// Wide sizes get a second column only once the first one is full,
    /// so a few codes use the whole width instead of being squeezed.
    private var columns: Int {
        switch family {
        case .systemMedium, .systemExtraLarge: codes.count > rowsPerColumn ? 2 : 1
        default: 1
        }
    }

    private var rowsPerColumn: Int {
        switch family {
        case .systemSmall, .systemMedium: 3
        default: 7
        }
    }

    private var capacity: Int { columns * rowsPerColumn }
    /// The codes that get a row (one slot goes to "+3 more" when they don't all fit).
    private var shown: [WidgetCode] {
        codes.count <= capacity ? codes : Array(codes.prefix(capacity - 1))
    }
    private var moreCount: Int { codes.count - shown.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            WidgetHeader()
            HStack(alignment: .top, spacing: 8) {
                ForEach(0..<columns, id: \.self) { column in
                    VStack(spacing: 6) {
                        ForEach(slots(in: column), id: \.self) { slot in
                            if slot < shown.count {
                                CodeRow(code: shown[slot], isSample: isSample)
                            } else if slot == shown.count, moreCount > 0 {
                                MoreRow(count: moreCount)
                            } else {
                                Color.clear.frame(maxHeight: .infinity)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
    }

    /// The slots in one column, filling the first column top to bottom first.
    private func slots(in column: Int) -> [Int] {
        Array((column * rowsPerColumn)..<((column + 1) * rowsPerColumn))
    }
}

private struct CodeRow: View {
    let code: WidgetCode
    var isSample = false
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Button(intent: ShowCodeIntent(code: code.id, family: family)) {
            HStack(spacing: 8) {
                // The small size leaves the room to the name.
                if family != .systemSmall {
                    Image(systemName: code.symbol)
                        .font(.footnote)
                        .foregroundStyle(.tint)
                        .frame(width: 18)
                }
                Text(code.name)
                    .font(family == .systemSmall ? .footnote.weight(.medium) : .subheadline.weight(.medium))
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, family == .systemSmall ? 8 : 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.fill.tertiary, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(isSample)
        .accessibilityHint("Shows the code")
    }
}

private struct MoreRow: View {
    let count: Int

    var body: some View {
        Link(destination: myCodesURL) {
            HStack {
                Text("+\(count) more")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.tint)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .accessibilityHint("Opens My Codes")
    }
}

/// One code, big enough to scan, with Back to the list.
private struct ShownCodeView: View {
    let code: WidgetCode
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .systemMedium:
            HStack(spacing: 14) {
                qrImage
                VStack(alignment: .leading, spacing: 6) {
                    Label(code.name, systemImage: code.symbol)
                        .font(.headline)
                        .lineLimit(3)
                    Spacer(minLength: 0)
                    backButton
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        case .systemSmall:
            VStack(spacing: 4) {
                HStack {
                    backButton
                    Spacer(minLength: 0)
                }
                qrImage
            }
        default:
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    backButton
                    Spacer(minLength: 0)
                    Label(code.name, systemImage: code.symbol)
                        .font(.headline)
                        .lineLimit(1)
                }
                qrImage
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    @ViewBuilder
    private var qrImage: some View {
        if let image = UIImage(data: code.png) {
            Image(uiImage: image)
                .resizable()
                .interpolation(.none)
                // Keep the code's own colors, so it still scans in tinted Home Screens.
                .widgetAccentedRenderingMode(.fullColor)
                .scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .accessibilityLabel(Text("QR code: \(code.name)"))
        }
    }

    private var backButton: some View {
        Button(intent: BackToListIntent(family: family)) {
            Label("Back", systemImage: "chevron.backward")
                .font(.footnote.weight(.semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, family == .systemSmall ? 3 : 6)
                .background(.fill.tertiary, in: Capsule())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.tint)
    }
}

#Preview(as: .systemMedium) {
    CodesWidget()
} timeline: {
    CodesEntry(date: .now, codes: [], shownID: nil)
    CodesEntry(date: .now, codes: nil, shownID: nil)
}
