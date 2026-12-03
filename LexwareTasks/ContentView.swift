//
//  Lexware Tasks
//  Copyright (C) 2026 Heinrich Franz
//
//  This program is free software: you can redistribute it and/or modify
//  it under the terms of the GNU General Public License as published by
//  the Free Software Foundation, either version 3 of the License, or
//  (at your option) any later version.
//
//  This program is distributed in the hope that it will be useful,
//  but WITHOUT ANY WARRANTY; without even the implied warranty of
//  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
//  GNU General Public License for more details.
//
//  You should have received a copy of the GNU General Public License
//  along with this program.  If not, see <https://www.gnu.org/licenses/>.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//
//  ContentView.swift
//  API key settings, connection test and a preview of the widget content.
//

import SwiftUI
import WidgetKit

struct ContentView: View {
    @State private var apiKey = ""
    @State private var hasStoredKey = KeychainStore.read() != nil
    @State private var isTesting = false
    @State private var snapshot: TasksSnapshot?
    @State private var message: String?
    @State private var isError = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Enter your Lexware Office Public API key. It is stored in your keychain and shared only with the widget.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            SecureField(
                hasStoredKey ? String(localized: "Key stored (enter a new one to replace it)") : String(localized: "API key"),
                text: $apiKey
            )
            .textFieldStyle(.roundedBorder)
            .onSubmit(save)

            HStack(spacing: 8) {
                Button("Save", action: save)
                    .keyboardShortcut(.defaultAction)
                    .disabled(trimmedKey.isEmpty)

                Button("Test Connection") { Task { await test() } }
                    .keyboardShortcut("t", modifiers: .command)
                    .disabled(isTesting || (!hasStoredKey && trimmedKey.isEmpty))

                if isTesting {
                    ProgressView().controlSize(.small)
                }

                Spacer()

                if hasStoredKey {
                    Button("Remove Key", role: .destructive, action: remove)
                }
            }

            if let message {
                Text(message)
                    .font(.callout)
                    .foregroundStyle(isError ? Color.red : Color.secondary)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let snapshot {
                TaskSectionsView(snapshot: snapshot, layout: .column, style: .regular)
                    .padding(16)
                    .background(.background.secondary, in: RoundedRectangle(cornerRadius: 16))
            }

            Text("To add the widget: right-click the desktop → “Edit Widgets…” → search for “Lexware Tasks” and choose Small, Medium or Large.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Divider()

            // License notice (GPLv3, section 5d: "Appropriate Legal Notices")
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    Text(verbatim: "© 2026 Heinrich Franz ·")
                    Text("Free software under the GNU General Public License v3 or later, without any warranty.")
                    Link("License", destination: URL(string: "https://www.gnu.org/licenses/gpl-3.0.html")!)
                }
                Text("Not affiliated with or endorsed by Lexware. Lexware is a trademark of its respective owner.")
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
        .padding(24)
        .frame(width: 560)
    }

    private var trimmedKey: String {
        apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func save() {
        guard !trimmedKey.isEmpty else { return }
        do {
            try KeychainStore.save(trimmedKey)
            apiKey = ""
            hasStoredKey = true
            show(String(localized: "Key saved."), error: false)
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            show(error.localizedDescription, error: true)
        }
    }

    private func remove() {
        KeychainStore.delete()
        hasStoredKey = false
        snapshot = nil
        show(String(localized: "Key removed."), error: false)
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Uses the entered key if there is one, otherwise the stored key.
    private func test() async {
        guard let key = trimmedKey.isEmpty ? KeychainStore.read() : trimmedKey else {
            show(LexwareAPIError.missingAPIKey.localizedDescription, error: true)
            return
        }
        isTesting = true
        defer { isTesting = false }
        do {
            snapshot = try await TasksLoader.load(apiKey: key)
            show(String(localized: "Connection successful."), error: false)
        } catch {
            snapshot = nil
            show(error.localizedDescription, error: true)
        }
    }

    private func show(_ text: String, error: Bool) {
        message = text
        isError = error
    }
}

#Preview {
    ContentView()
}
