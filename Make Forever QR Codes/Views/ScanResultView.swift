//
//  ScanResultView.swift
//  Make Forever QR Codes
//
//  What a scanned code holds and what to do with it.
//  Nothing opens by itself, and nothing is kept unless the person taps Save.
//  On iPhone it slides up as a sheet; on iPad it shows beside the camera.
//

import Contacts
import SwiftData
import SwiftUI

struct ScanResultView: View {
    let code: ScannedCode
    /// Set when shown beside the camera (iPad) instead of as a sheet.
    var onDone: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.modelContext) private var modelContext

    @State private var showAddContact = false
    @State private var showAddEvent = false
    @State private var askName = false
    @State private var name = ""
    @State private var saved = false
    @State private var copied: String?
    @State private var joining = false
    @State private var joinResult: WiFiJoiner.Outcome?

    var body: some View {
        if let onDone {
            // Beside the camera: its own title and Done button on top
            VStack(spacing: 0) {
                HStack {
                    Text("Scanned Code").font(.headline)
                    Spacer()
                    Button("Done", action: onDone)
                        .fontWeight(.semibold)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
                details
            }
            .background(Color(.systemGroupedBackground))
        } else {
            NavigationStack {
                details
                    .navigationTitle("Scanned Code")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { dismiss() }
                        }
                    }
            }
        }
    }

    private var details: some View {
        List {
            Section {
                Label(code.title, systemImage: code.symbol)
                    .font(.headline)
                content
            }

            Section { actions }

            Section {
                if saved {
                    Label("Saved to My Codes", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                } else {
                    Button("Save to My Codes", systemImage: "square.and.arrow.down") {
                        name = code.suggestedName
                        askName = true
                    }
                }
            } footer: {
                if !saved { Text("Not saved unless you tap Save.") }
            }
        }
        .alert("Name this code", isPresented: $askName) {
            TextField("Name", text: $name)
            Button("Save") { save() }
            Button("Cancel", role: .cancel) {}
        }
        .sheet(isPresented: $showAddContact) {
            if case .contact(let contact?) = code.kind {
                ContactAdder(contact: contact) { showAddContact = false }
                    .ignoresSafeArea()
            }
        }
        .sheet(isPresented: $showAddEvent) {
            if case .event(let info) = code.kind {
                EventAdder(info: info) { showAddEvent = false }
                    .ignoresSafeArea()
            }
        }
        .sensoryFeedback(.success, trigger: copied)
    }

    // MARK: What's inside

    @ViewBuilder
    private var content: some View {
        switch code.kind {
        case .link(let url), .social(_, let url), .location(let url), .appLink(let url, _):
            // The site name comes from the link that will really open.
            if let parts = LinkParts(url.absoluteString) {
                VStack(alignment: .leading, spacing: 4) {
                    // A font where I, l, 1, 0 and O all look different, so swapped
                    // letters are easy to spot.
                    Text(parts.site)
                        .font(.title2.weight(.bold).monospaced())
                        .textSelection(.enabled)
                    Text(LinkSafety.visible(code.raw.trimmed))
                        .font(.footnote.monospaced())
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
            } else {
                Text(url.absoluteString)
                    .font(.body.monospaced())
                    .textSelection(.enabled)
            }

        case .contact(let contact):
            if let contact {
                ContactSummary(contact: contact)
            } else {
                Text(code.raw).font(.footnote.monospaced()).textSelection(.enabled)
            }

        case .event(let e):
            VStack(alignment: .leading, spacing: 4) {
                Text(e.title.isEmpty ? "Event" : e.title).font(.title3.weight(.semibold))
                if let start = e.start {
                    Text(e.allDay ? start.formatted(date: .complete, time: .omitted)
                                  : start.formatted(date: .complete, time: .shortened))
                }
                if !e.location.isEmpty { Text(e.location).foregroundStyle(.secondary) }
                if !e.notes.isEmpty { Text(e.notes).font(.footnote).foregroundStyle(.secondary) }
            }

        case .wifi(let w):
            LabeledContent("Network", value: w.ssid.isEmpty ? String(localized: "No name") : w.ssid)
            LabeledContent("Security", value: w.security.title)
            if w.security != .none {
                LabeledContent("Password", value: w.password)
                    .textSelection(.enabled)
            }
            if w.hidden { LabeledContent("Hidden network", value: String(localized: "Yes")) }

        case .text:
            Text(LinkSafety.visible(code.raw))
                .textSelection(.enabled)
        }
    }

    // MARK: Buttons

    @ViewBuilder
    private var actions: some View {
        switch code.kind {
        case .link, .social, .location, .appLink:
            Button(openTitle, systemImage: "arrow.up.forward.square") {
                openLink()
            }
            Button("Copy Link", systemImage: "doc.on.doc") { copy(code.raw.trimmed) }

        case .contact(let contact):
            if contact != nil {
                Button("Add to Contacts", systemImage: "person.crop.circle.badge.plus") { showAddContact = true }
            }
            Button("Copy", systemImage: "doc.on.doc") { copy(code.raw) }

        case .event:
            Button("Add to Calendar", systemImage: "calendar.badge.plus") { showAddEvent = true }

        case .wifi(let w):
            // One tap to join (iPhone, iPad and iPhone Duo all show this same list).
            if !w.ssid.isEmpty {
                Button {
                    join(w)
                } label: {
                    HStack {
                        Label("Join Network", systemImage: "wifi")
                        if joining {
                            Spacer()
                            ProgressView()
                        }
                    }
                }
                .disabled(joining)
                if let joinResult { joinMessage(joinResult, network: w.ssid) }
            }
            // Backup: join by hand in Settings.
            if !w.password.isEmpty {
                Button("Copy Password", systemImage: "key") { copy(w.password) }
            }
            Button("Copy Network Name", systemImage: "doc.on.doc") { copy(w.ssid) }
            Text("If joining doesn't work, go to Settings › Wi-Fi, pick the network and paste the password.")
                .font(.footnote)
                .foregroundStyle(.secondary)

        case .text:
            Button("Copy", systemImage: "doc.on.doc") { copy(code.raw) }
        }

        if let copied {
            Label(copied, systemImage: "checkmark")
                .font(.footnote)
                .foregroundStyle(.green)
        }
    }

    private var openTitle: String {
        switch code.kind {
        case .appLink(_, let app):
            app == ScanKind.anotherApp ? String(localized: "Open") : String(localized: "Open in \(app)")
        case .social: String(localized: "Open Profile")
        case .location: String(localized: "Open in Maps")
        default: String(localized: "Open Website")
        }
    }

    private func openLink() {
        switch code.kind {
        case .link(let url), .social(_, let url), .location(let url), .appLink(let url, _):
            openURL(url)
        default:
            break
        }
    }

    private func join(_ wifi: WiFiInfo) {
        joining = true
        joinResult = nil
        Task {
            joinResult = await WiFiJoiner.join(wifi)
            joining = false
        }
    }

    @ViewBuilder
    private func joinMessage(_ result: WiFiJoiner.Outcome, network: String) -> some View {
        switch result {
        case .joined:
            Label("Joined \(network)", systemImage: "checkmark")
                .font(.footnote)
                .foregroundStyle(.green)
        case .alreadyJoined:
            Label("Your \(Device.name) is already on \(network)", systemImage: "checkmark")
                .font(.footnote)
                .foregroundStyle(.green)
        case .cancelled:
            EmptyView()
        case .notConfirmed:
            Label("Your \(Device.name) couldn't connect. The password in the code may be wrong.",
                  systemImage: "exclamationmark.triangle")
                .font(.footnote)
                .foregroundStyle(.orange)
        case .failed(let reason):
            Label("Couldn't join. \(reason)", systemImage: "exclamationmark.triangle")
                .font(.footnote)
                .foregroundStyle(.orange)
        }
    }

    private func copy(_ text: String) {
        UIPasteboard.general.string = text
        switch code.kind {
        case .wifi(let w) where text == w.password && !text.isEmpty: copied = String(localized: "Copied password")
        case .wifi: copied = String(localized: "Copied network name")
        case .link, .social, .location, .appLink: copied = String(localized: "Copied link")
        default: copied = String(localized: "Copied text")
        }
    }

    private func save() {
        let finalName = name.trimmed.isEmpty ? code.suggestedName : name.trimmed
        let newCode = SavedCode(name: finalName, type: code.savedType, payload: code.raw.trimmed,
                                fields: code.savedFields, isScanned: true)
        modelContext.insert(newCode)
        // Saved right away, so the new code gets its lasting ID now. My Codes
        // remembers the open code by that ID; saving later changed it and the
        // open code vanished ("Pick a code") on the next change, like the star.
        try? modelContext.save()
        ReviewPrompt.noteSaved(codesInMyCodes: (try? modelContext.fetchCount(FetchDescriptor<SavedCode>())) ?? 0)
        saved = true
    }
}

private struct ContactSummary: View {
    let contact: CNContact

    private func has(_ key: String) -> Bool { contact.isKeyAvailable(key) }

    private var name: String {
        let parts = [has(CNContactGivenNameKey) ? contact.givenName : "",
                     has(CNContactFamilyNameKey) ? contact.familyName : ""]
        let full = parts.filter { !$0.isEmpty }.joined(separator: " ")
        return full.isEmpty ? String(localized: "No name") : full
    }

    private var company: String {
        has(CNContactOrganizationNameKey) ? contact.organizationName : ""
    }

    private var lines: [String] {
        var out: [String] = []
        if has(CNContactPhoneNumbersKey) { out += contact.phoneNumbers.map { $0.value.stringValue } }
        if has(CNContactEmailAddressesKey) { out += contact.emailAddresses.map { $0.value as String } }
        if has(CNContactUrlAddressesKey) { out += contact.urlAddresses.map { $0.value as String } }
        return out
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(name).font(.title3.weight(.semibold))
            if !company.isEmpty { Text(company).foregroundStyle(.secondary) }
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                Text(line).font(.footnote).foregroundStyle(.secondary)
            }
        }
    }
}
