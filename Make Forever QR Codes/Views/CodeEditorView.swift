//
//  CodeEditorView.swift
//  Make Forever QR Codes
//
//  The form for one kind of code, with a live preview at the top.
//  On iPad sideways: the preview on the left and the form on the right.
//  On iPad standing up: like iPhone (the code on top, the form under it), just bigger.
//  Used both to make a new code and to edit a saved one.
//

import SwiftUI
import SwiftData

/// What's typed in the editor: the form, the colors and the icon switch.
@Observable
final class EditDraft {
    var fields = CodeFields()
    var foreground: Color = .black
    var background: Color = .white
    var showIcon = false
    var loaded = false
}

struct CodeEditorView: View {
    let type: CodeType
    var existing: SavedCode? = nil
    var onSaved: () -> Void = {}

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    /// The screen's shape and the Duo's fold, decided once for the whole app.
    @Environment(\.screenLayout) private var layout
    /// Shown in My Codes' right column (sideways or half-closed), not on its own.
    var inColumn = false
    /// Sideways: how tall the settings are, so both sides scroll as one page.
    @State private var settingsHeight: CGFloat = 1000
    /// iPhone Duo half-closed: split exactly on the fold (only when on its own).
    private var fold: Fold? { inColumn ? nil : layout.fold }
    /// Sideways on a wide screen: the code on the left, the settings on the right.
    private var sideways: Bool { layout.isWide && layout.isLandscape && !(inColumn && layout.fold != nil) }

    /// What you typed. My Codes can hand one in, so turning the iPad
    /// (which rebuilds My Codes) keeps you on Edit with everything you typed.
    var draft: EditDraft? = nil
    @State private var ownDraft = EditDraft()
    private var d: EditDraft { draft ?? ownDraft }
    private var dd: Bindable<EditDraft> { Bindable(d) }

    @State private var askName = false
    @State private var name = ""
    @State private var showContactPicker = false

    private var payload: String? { type.payload(from: d.fields) }
    private var fg: UIColor { UIColor(d.foreground) }
    private var bg: UIColor { UIColor(d.background) }
    private var byteCount: Int { payload.map { Data($0.utf8).count } ?? 0 }
    private var tooLong: Bool { byteCount > QRRenderer.maxBytes }

    var body: some View {
        Group {
            if let fold {
                // iPhone Duo half-closed: the code on the left page, the settings on the
                // right page, on one page: both move together when you scroll.
                ScrollView {
                    HStack(alignment: .top, spacing: 0) {
                        previewColumn
                            .frame(width: fold.leftWidth)
                        Color.clear.frame(width: fold.gap, height: 1)
                        settingsColumn
                            .frame(width: fold.rightWidth)
                    }
                }
                .fullPageGroupedBackground()
            } else if sideways {
                // iPad sideways: the code on the left, the settings on the right,
                // on one page: both sides move together when you scroll.
                ScrollView {
                    HStack(alignment: .top, spacing: 0) {
                        previewColumn
                            .frame(maxWidth: .infinity)
                        settingsColumn
                            .frame(maxWidth: .infinity)
                    }
                }
                .fullPageGroupedBackground()
            } else {
                Form {
                    Section {
                        preview
                            .frame(maxWidth: layout.isWide ? 400 : 260)
                            .frame(maxWidth: .infinity)
                            .listRowBackground(Color.clear)
                    } footer: {
                        previewNotes
                    }
                    settings
                }
            }
        }
        .navigationTitle(existing == nil ? type.title : String(localized: "Edit \(type.title)"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { save() }
                    .disabled(payload == nil || tooLong)
            }
        }
        .alert("Name this code", isPresented: $askName) {
            TextField("Name", text: $name)
            Button("Save") { insertNew() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("For example \"Bakery menu\" or \"Home Wi-Fi\".")
        }
        .background(
            ContactPicker(isPresented: $showContactPicker) { contact in
                d.fields.fill(from: contact)
            }
            .frame(width: 0, height: 0)
        )
        .onAppear(perform: loadExisting)
    }

    /// Sideways or half-closed: the code and its notes, as one column.
    private var previewColumn: some View {
        VStack(alignment: .leading, spacing: 16) {
            preview
                .frame(maxWidth: 460)
                .frame(maxWidth: .infinity)
            previewNotes
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(32)
    }

    /// Sideways or half-closed: the settings, sized to fit so the whole page scrolls as one.
    private var settingsColumn: some View {
        Form { settings }
            .scrollDisabled(true)
            .onScrollGeometryChange(for: CGFloat.self) { $0.contentSize.height } action: { _, height in
                if height > 0 { settingsHeight = height }
            }
            .frame(height: settingsHeight)
    }

    private var preview: some View {
        QRCodeImage(payload: tooLong ? "" : payload, foreground: fg, background: bg,
                    icon: d.showIcon ? type : nil)
    }

    private var previewNotes: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("When scanned: \(type.scanResultInSentence).")
            if tooLong {
                Text("Too much text for one QR code. Make it shorter.")
                    .foregroundStyle(.red)
            } else if d.showIcon && byteCount > QRRenderer.maxBytesWithIcon {
                Text("This code is too long for an icon, so it's shown without one.")
                    .foregroundStyle(.orange)
            } else if byteCount > QRRenderer.denseBytes {
                Text("This code is getting dense. It may be hard to scan from a small screen; keep it shorter if you can.")
                    .foregroundStyle(.orange)
            }
        }
    }

    /// The form: what goes in the code, the icon and the colors.
    @ViewBuilder
    private var settings: some View {
        CodeFormSections(type: type, fields: dd.fields, showContactPicker: $showContactPicker)

        Section {
            Toggle("Icon in the middle", isOn: dd.showIcon)
        } footer: {
            Text("Adds a small \(type.titleInSentence) icon. The code still scans, it just gets a little denser.")
        }

        Section {
            ColorPicker("Code color", selection: dd.foreground, supportsOpacity: false)
            ColorPicker("Background", selection: dd.background, supportsOpacity: false)
            if d.foreground != .black || d.background != .white {
                Button("Back to black and white") {
                    d.foreground = .black
                    d.background = .white
                }
            }
        } header: {
            Text("Colors")
        } footer: {
            if let warning = QRRenderer.colorWarning(foreground: fg, background: bg) {
                Text(warning).foregroundStyle(.orange)
            } else {
                Text("Black on white always scans best.")
            }
        }
    }

    private func loadExisting() {
        guard !d.loaded else { return }
        d.loaded = true
        guard let existing else { return }
        d.fields = existing.fields
        d.foreground = Color(uiColor: existing.foreground)
        d.background = Color(uiColor: existing.background)
        d.showIcon = existing.showIcon
    }

    private func save() {
        guard let payload, !tooLong else { return }
        if let existing {
            existing.payload = payload
            existing.fieldsData = d.fields.encoded()
            existing.foregroundHex = fg.hexString
            existing.backgroundHex = bg.hexString
            existing.showIcon = d.showIcon
            dismiss()
        } else {
            name = type.suggestedName(from: d.fields)
            askName = true
        }
    }

    private func insertNew() {
        guard let payload else { return }
        let finalName = name.trimmed.isEmpty ? type.suggestedName(from: d.fields) : name.trimmed
        let code = SavedCode(name: finalName, type: type, payload: payload, fields: d.fields,
                             foregroundHex: fg.hexString, backgroundHex: bg.hexString, showIcon: d.showIcon)
        modelContext.insert(code)
        // Saved right away, so the new code gets its lasting ID now. My Codes
        // remembers the open code by that ID; saving later changed it and the
        // open code vanished ("Pick a code") on the next change, like the star.
        try? modelContext.save()
        ReviewPrompt.noteSaved(codesInMyCodes: (try? modelContext.fetchCount(FetchDescriptor<SavedCode>())) ?? 0)
        dismiss()
        onSaved()
    }
}

/// The form fields for each kind of code.
struct CodeFormSections: View {
    let type: CodeType
    @Binding var fields: CodeFields
    @Binding var showContactPicker: Bool

    var body: some View {
        switch type {
        case .link:
            Section("Website") {
                TextField("example.com", text: $fields.url)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }

        case .contact:
            Section {
                Button("Fill from my contact card", systemImage: "person.crop.circle") {
                    showContactPicker = true
                }
            } footer: {
                Text("Pick a contact to fill in the form. The app only sees the contact you pick.")
            }
            Section("Name") {
                TextField("First name", text: $fields.firstName)
                    .textContentType(.givenName)
                TextField("Last name", text: $fields.lastName)
                    .textContentType(.familyName)
                TextField("Company", text: $fields.company)
                    .textContentType(.organizationName)
                TextField("Job title", text: $fields.jobTitle)
                    .textContentType(.jobTitle)
            }
            LabeledLinesSection(title: "Phone", addTitle: "Add phone", placeholder: "Phone",
                                lines: $fields.phones, labels: ContactLimits.phoneLabels,
                                max: ContactLimits.phones, kind: .phone)
            LabeledLinesSection(title: "Email", addTitle: "Add email", placeholder: "Email",
                                lines: $fields.emails, labels: ContactLimits.emailLabels,
                                max: ContactLimits.emails, kind: .email)
            LabeledLinesSection(title: "Website", addTitle: "Add website", placeholder: "example.com",
                                lines: $fields.websites, labels: ContactLimits.websiteLabels,
                                max: ContactLimits.websites, kind: .link)
            AddressesSection(addresses: $fields.addresses)
            SocialProfilesSection(profiles: $fields.socials)

        case .social:
            Section {
                Picker("App", selection: $fields.socialService) {
                    ForEach(SocialService.allCases) { Text($0.title).tag($0) }
                }
                if fields.socialService == .other {
                    TextField("Link to your profile", text: $fields.socialHandle)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } else {
                    TextField("Username", text: $fields.socialHandle)
                        .keyboardType(.twitter)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
            } header: {
                Text("Social profile")
            } footer: {
                if fields.socialHandle.trimmed.isEmpty {
                    Text(fields.socialService == .other
                         ? "Paste the link to your profile."
                         : "Type your username, like @yourname. A full link works too.")
                } else {
                    Text("Opens \(fields.socialService.link(for: fields.socialHandle))")
                }
            }

        case .wifi:
            Section {
                TextField("Network name", text: $fields.ssid)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Picker("Security", selection: $fields.security) {
                    ForEach(WiFiSecurity.allCases) { Text($0.title).tag($0) }
                }
                if fields.security != .none {
                    TextField("Password", text: $fields.password)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
                Toggle("Hidden network", isOn: $fields.hiddenNetwork)
            } header: {
                Text("Wi-Fi")
            } footer: {
                Text("Guests scan the code and join without typing the password.")
            }

        case .text:
            Section("Text") {
                TextField("Your text", text: $fields.text, axis: .vertical)
                    .lineLimit(4...12)
            }

        case .phone:
            Section("Phone number") {
                TextField("+1 555 123 4567", text: $fields.phoneNumber)
                    .keyboardType(.phonePad)
                    .textContentType(.telephoneNumber)
            }

        case .message:
            Section("Text message") {
                TextField("Phone number", text: $fields.messageNumber)
                    .keyboardType(.phonePad)
                    .textContentType(.telephoneNumber)
                TextField("Message (optional)", text: $fields.messageText, axis: .vertical)
                    .lineLimit(2...6)
            }

        case .email:
            Section("Email") {
                TextField("To", text: $fields.emailTo)
                    .keyboardType(.emailAddress)
                    .textContentType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                TextField("Subject (optional)", text: $fields.emailSubject)
                TextField("Message (optional)", text: $fields.emailBody, axis: .vertical)
                    .lineLimit(2...6)
            }

        case .location:
            Section {
                Picker("Find by", selection: $fields.locationMode) {
                    ForEach(LocationMode.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                if fields.locationMode == .address {
                    TextField("Address", text: $fields.address, axis: .vertical)
                        .lineLimit(1...3)
                } else {
                    TextField("Latitude (for example 40.7484)", text: $fields.latitude)
                        .keyboardType(.numbersAndPunctuation)
                    TextField("Longitude (for example -73.9857)", text: $fields.longitude)
                        .keyboardType(.numbersAndPunctuation)
                }
                TextField("Place name (optional)", text: $fields.placeName)
            } header: {
                Text("Location")
            } footer: {
                Text("Opens in Maps when scanned. Viewing the map needs internet.")
            }

        case .event:
            Section("Event") {
                TextField("Title", text: $fields.eventTitle)
                Toggle("All day", isOn: $fields.eventAllDay)
                DatePicker("Starts", selection: $fields.eventStart,
                           displayedComponents: fields.eventAllDay ? [.date] : [.date, .hourAndMinute])
                DatePicker("Ends", selection: $fields.eventEnd, in: fields.eventStart...,
                           displayedComponents: fields.eventAllDay ? [.date] : [.date, .hourAndMinute])
                TextField("Location (optional)", text: $fields.eventLocation)
                TextField("Notes (optional)", text: $fields.eventNotes, axis: .vertical)
                    .lineLimit(2...6)
            }
        }
    }
}

private extension View {
    /// The gray page color behind the whole screen, all the way to the bottom,
    /// even when the content is shorter than the screen (a big iPad turned
    /// sideways used to show plain white under the settings).
    func fullPageGroupedBackground() -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
    }
}
