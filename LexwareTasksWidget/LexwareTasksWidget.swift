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
//  LexwareTasksWidget.swift
//  Widget: the "Tasks" card of the Lexware Office dashboard, with refresh button.
//
//  The API key is a parameter of the widget configuration ("Edit Widget").
//  This needs no keychain sharing or App Group, so the project builds and
//  runs without an Apple Developer account ("Sign to Run Locally").
//

import AppIntents
import CryptoKit
import OSLog
import SwiftUI
import WidgetKit

/// Log output in the Console app: filter by "Subsystem: io.github.hfranz.LexwareTasks"
let widgetLog = Logger(subsystem: "io.github.hfranz.LexwareTasks", category: "Widget")

// MARK: - Configuration

/// Shown when the user edits the widget. macOS stores the values together
/// with the widget's configuration (not in the keychain).
struct TasksConfigurationIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Lexware Tasks"
    static var description = IntentDescription("Open items, quotations and vouchers from Lexware Office.")

    @Parameter(title: "API Key", description: "Your Lexware Office Public API key.")
    var apiKey: String?
}

// MARK: - Refresh

struct RefreshTasksIntent: AppIntent {
    static var title: LocalizedStringResource = "Refresh Tasks"
    static var isDiscoverable: Bool = false

    func perform() async throws -> some IntentResult {
        widgetLog.debug("RefreshTasksIntent performed")
        // WidgetKit reloads the timeline after a button intent anyway
        return .result()
    }
}

// MARK: - Last successful snapshot

/// Kept in the extension's UserDefaults so the widget can show the last
/// known state when the API cannot be reached (no App Group required).
/// One entry per API key (stored under a hash, never the key itself), so
/// several widgets for different Lexware accounts do not mix up their data.
enum SnapshotCache {
    private static var defaults: UserDefaults { .standard }

    private static func key(for apiKey: String) -> String {
        let digest = SHA256.hash(data: Data(apiKey.utf8))
        return "lastSnapshot." + digest.prefix(8).map { String(format: "%02x", $0) }.joined()
    }

    static func save(_ snapshot: TasksSnapshot, apiKey: String) {
        if let data = try? JSONEncoder().encode(snapshot) {
            defaults.set(data, forKey: key(for: apiKey))
        }
    }

    static func load(apiKey: String) -> TasksSnapshot? {
        guard let data = defaults.data(forKey: key(for: apiKey)) else { return nil }
        return try? JSONDecoder().decode(TasksSnapshot.self, from: data)
    }
}

// MARK: - Timeline

struct TasksEntry: TimelineEntry {
    enum State {
        /// `warning` is set when the snapshot is from the cache after a failed refresh
        case loaded(TasksSnapshot, warning: String?)
        case missingKey
        case failed(String)
    }

    let date: Date
    let state: State
}

struct TasksProvider: AppIntentTimelineProvider {
    /// macOS decides the exact time; this is the earliest next refresh.
    private static let refreshInterval: TimeInterval = 30 * 60

    func placeholder(in context: Context) -> TasksEntry {
        TasksEntry(date: Date(), state: .loaded(.sample, warning: nil))
    }

    func snapshot(for configuration: TasksConfigurationIntent, in context: Context) async -> TasksEntry {
        if context.isPreview { return placeholder(in: context) }
        return await Self.loadEntry(apiKey: configuration.apiKey)
    }

    func timeline(for configuration: TasksConfigurationIntent, in context: Context) async -> Timeline<TasksEntry> {
        let entry = await Self.loadEntry(apiKey: configuration.apiKey)
        let next = Date().addingTimeInterval(Self.refreshInterval)
        return Timeline(entries: [entry], policy: .after(next))
    }

    static func loadEntry(apiKey rawKey: String?) async -> TasksEntry {
        let apiKey = rawKey?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !apiKey.isEmpty else {
            widgetLog.notice("No API key configured")
            return TasksEntry(date: Date(), state: .missingKey)
        }
        do {
            let snapshot = try await TasksLoader.load(apiKey: apiKey)
            SnapshotCache.save(snapshot, apiKey: apiKey)
            widgetLog.debug("Snapshot loaded")
            return TasksEntry(date: Date(), state: .loaded(snapshot, warning: nil))
        } catch {
            widgetLog.error("Loading failed: \(error.localizedDescription, privacy: .public)")
            if let cached = SnapshotCache.load(apiKey: apiKey) {
                return TasksEntry(date: Date(), state: .loaded(cached, warning: error.localizedDescription))
            }
            return TasksEntry(date: Date(), state: .failed(error.localizedDescription))
        }
    }
}

// MARK: - Widget

struct LexwareTasksWidget: Widget {
    static let kind = "LexwareTasksWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: Self.kind, intent: TasksConfigurationIntent.self, provider: TasksProvider()) { entry in
            LexwareTasksWidgetView(entry: entry)
        }
        .configurationDisplayName("Lexware Tasks")
        .description("Open items, quotations and vouchers from Lexware Office.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct LexwareTasksWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TasksEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Header()
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .clipped()
                // Dimmed immediately after clicking refresh until new data is ready
                .invalidatableContent()
        }
        .containerBackground(.fill.tertiary, for: .widget)
        // Clicks launch the app via the URL scheme; the app opens the page in
        // the browser. Medium and Large: each section and line opens its own
        // page (Link). Everything else, and the whole Small widget: dashboard.
        .widgetURL(TasksLinks.widgetURL(for: .dashboard))
    }

    @ViewBuilder
    private var content: some View {
        switch entry.state {
        case .missingKey:
            Message(symbol: "key", text: String(localized: "Right-click the widget, choose “Edit Widget” and enter your API key."))
        case .failed(let message):
            Message(symbol: "exclamationmark.triangle", text: message)
        case .loaded(let snapshot, let warning):
            VStack(alignment: .leading, spacing: 6) {
                switch family {
                case .systemSmall:
                    SmallSummary(snapshot: snapshot)
                case .systemMedium:
                    TaskSectionsView(snapshot: snapshot, layout: .grid, style: .compact,
                                     link: TasksLinks.widgetURL(for:))
                default:
                    TaskSectionsView(snapshot: snapshot, layout: .column, style: .regular,
                                     link: TasksLinks.widgetURL(for:))
                }
                Spacer(minLength: 0)
                Footer(fetchedAt: snapshot.fetchedAt, warning: warning)
            }
        }
    }
}

/// "Tasks" with the refresh button on the right, as on the Lexware dashboard.
private struct Header: View {
    var body: some View {
        HStack {
            Text("Tasks")
                .font(.headline)
            Spacer()
            Button(intent: RefreshTasksIntent()) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 11, weight: .semibold))
                    .frame(width: 18, height: 18)
                    .background(Circle().fill(.quaternary))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .accessibilityLabel(Text("Refresh"))
        }
    }
}

private struct Footer: View {
    let fetchedAt: Date
    let warning: String?

    var body: some View {
        HStack(spacing: 4) {
            if warning != nil {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(Color.taskAttention)
            }
            Text(text)
        }
        .font(.system(size: 9))
        .foregroundStyle(.tertiary)
        .lineLimit(1)
        .help(warning ?? "")
    }

    private var text: String {
        let calendar = Calendar.autoupdatingCurrent
        let time = calendar.isDateInToday(fetchedAt)
            ? fetchedAt.formatted(date: .omitted, time: .shortened)
            : fetchedAt.formatted(date: .abbreviated, time: .shortened)
        return warning == nil
            ? String(localized: "As of \(time)")
            : String(localized: "Outdated, as of \(time)")
    }
}

/// Small widget: four key figures instead of the full sections.
private struct SmallSummary: View {
    let snapshot: TasksSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Metric(value: snapshot.income.count, label: String(localized: "open income"))
            Metric(value: snapshot.income.overdueCount + snapshot.expenses.overdueCount,
                   label: String(localized: "overdue"), highlight: true)
            Metric(value: snapshot.expenses.count, label: String(localized: "open expenses"))
            Metric(value: snapshot.vouchersToReview + snapshot.voucherDrafts,
                   label: String(localized: "open vouchers"))
        }
    }

    private struct Metric: View {
        let value: Int
        let label: String
        var highlight = false

        var body: some View {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(value, format: .number)
                    .font(.system(size: 15, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(highlight && value > 0 ? Color.taskAttention : Color.primary)
                Text(label)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
        }
    }
}

private struct Message: View {
    let symbol: String
    let text: String

    var body: some View {
        VStack {
            Spacer(minLength: 0)
            Label(text, systemImage: symbol)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}

// MARK: - Previews

#Preview("Small", as: .systemSmall) {
    LexwareTasksWidget()
} timeline: {
    TasksEntry(date: .now, state: .loaded(.sample, warning: nil))
}

#Preview("Medium", as: .systemMedium) {
    LexwareTasksWidget()
} timeline: {
    TasksEntry(date: .now, state: .loaded(.sample, warning: nil))
}

#Preview("Large", as: .systemLarge) {
    LexwareTasksWidget()
} timeline: {
    TasksEntry(date: .now, state: .loaded(.sample, warning: nil))
    TasksEntry(date: .now, state: .loaded(.sample, warning: "Offline"))
    TasksEntry(date: .now, state: .missingKey)
}
