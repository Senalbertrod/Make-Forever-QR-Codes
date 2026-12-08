//
//  SettingsView.swift
//  Make Forever QR Codes
//
//  Things you can change, one section each. The App section with the
//  version always stays last. The information texts are in About.
//

import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("appearance") private var appearance: Appearance = .device

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Appearance", selection: $appearance) {
                        ForEach(Appearance.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    // Switch right away, including this open screen.
                    .onChange(of: appearance) { appearance.apply() }
                } header: {
                    Text("Appearance")
                } footer: {
                    Text("Automatic follows the light or dark setting of your \(Device.name).")
                }

                // Keep this section last.
                Section("App") {
                    // Always here. Opens the App Store's "write a review" page.
                    Link(destination: Self.reviewURL) {
                        Label("Rate Make Forever QR", systemImage: "star")
                    }
                    .accessibilityHint("Opens the App Store to write a review.")
                    LabeledContent("Version", value: versionAndBuild)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    /// The App Store's page for writing a review of Make Forever QR.
    private static let reviewURL = URL(string: "https://apps.apple.com/app/id6828174976?action=write-review")!

    /// The version with the build number after it, like "1.2 (5)".
    private var versionAndBuild: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        guard let build = info?["CFBundleVersion"] as? String else { return version }
        return "\(version) (\(build))"
    }
}
