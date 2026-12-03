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
//  Connection test for an API key and a preview of the widget content.
//  The key is not stored; it is configured in the widget itself.
//

import SwiftUI

struct ContentView: View {
    @State private var apiKey = ""
    @State private var isTesting = false
    @State private var snapshot: TasksSnapshot?
    @State private var message: String?
    @State private var isError = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("The API key is entered in the widget itself: right-click the widget, choose “Edit Widget” and fill in “API Key”. Here you can test a key before that. It is not stored by the app.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 8) {
                SecureField(String(localized: "API key"), text: $apiKey)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { Task { await test() } }

                Button("Test Connection") { Task { await test() } }
                    .keyboardShortcut(.defaultAction)
                    .disabled(isTesting || trimmedKey.isEmpty)

                if isTesting {
                    ProgressView().controlSize(.small)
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

    /// Loads the same data as the widget with the entered key. The key only
    /// lives in this view's state and is gone when the window is closed.
    private func test() async {
        guard !trimmedKey.isEmpty, !isTesting else { return }
        isTesting = true
        defer { isTesting = false }
        do {
            snapshot = try await TasksLoader.load(apiKey: trimmedKey)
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
