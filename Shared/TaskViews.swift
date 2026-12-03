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
//  TaskViews.swift
//  SwiftUI views shared by the app (preview after the connection test)
//  and the widget.
//

import SwiftUI

extension Color {
    /// Orange for items that need attention (as on the Lexware dashboard)
    static let taskAttention = Color(red: 0.93, green: 0.45, blue: 0.0)
    /// Green check mark for "nothing to do"
    static let taskDone = Color(red: 0.10, green: 0.60, blue: 0.35)
}

/// Font sizes for the different widget sizes and the app.
struct TaskStyle {
    let lineSize: CGFloat
    let titleSize: CGFloat
    let lineSpacing: CGFloat

    static let compact = TaskStyle(lineSize: 10, titleSize: 11, lineSpacing: 2)
    static let regular = TaskStyle(lineSize: 12, titleSize: 13, lineSpacing: 3)
    static let large = TaskStyle(lineSize: 14, titleSize: 15, lineSpacing: 4)
}

struct TaskLineView: View {
    let line: TaskLine
    let style: TaskStyle

    var body: some View {
        HStack(spacing: 6) {
            if line.style == .done {
                Image(systemName: "checkmark.circle")
                    .foregroundStyle(Color.taskDone)
            }
            Text(line.text)
                .foregroundStyle(line.style == .attention ? Color.taskAttention : Color.primary)
            Spacer(minLength: 4)
            if let amount = line.amount {
                Text(amount)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
        .font(.system(size: style.lineSize))
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }
}

/// Builds the URL a click opens. Only set in the widget; in the app the
/// sections are not clickable.
typealias TaskLinkBuilder = (TasksTarget) -> URL

struct TaskSectionView: View {
    let section: TaskSection
    let style: TaskStyle
    var link: TaskLinkBuilder? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: style.lineSpacing) {
            linked(section.target) {
                Text(section.title)
                    .font(.system(size: style.titleSize, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            ForEach(section.lines) { line in
                linked(line.target) { TaskLineView(line: line, style: style) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func linked<Content: View>(_ target: TasksTarget, @ViewBuilder _ content: () -> Content) -> some View {
        if let link {
            Link(destination: link(target)) {
                content().contentShape(Rectangle())
            }
        } else {
            content()
        }
    }
}

/// All four sections, either stacked with dividers (as on the Lexware
/// dashboard) or as a 2 × 2 grid.
struct TaskSectionsView: View {
    enum Layout { case column, grid }

    let snapshot: TasksSnapshot
    let layout: Layout
    let style: TaskStyle
    var link: TaskLinkBuilder? = nil

    var body: some View {
        let sections = snapshot.sections
        switch layout {
        case .column:
            VStack(alignment: .leading, spacing: style.lineSpacing * 2) {
                ForEach(Array(sections.enumerated()), id: \.element.id) { index, section in
                    if index > 0 { Divider() }
                    TaskSectionView(section: section, style: style, link: link)
                }
            }
        case .grid:
            Grid(alignment: .topLeading, horizontalSpacing: 14, verticalSpacing: style.lineSpacing * 2) {
                GridRow {
                    TaskSectionView(section: sections[0], style: style, link: link)
                    TaskSectionView(section: sections[1], style: style, link: link)
                }
                GridRow {
                    TaskSectionView(section: sections[2], style: style, link: link)
                    TaskSectionView(section: sections[3], style: style, link: link)
                }
            }
        }
    }
}

#Preview {
    TaskSectionsView(snapshot: .sample, layout: .column, style: .regular)
        .padding()
        .frame(width: 320)
}
