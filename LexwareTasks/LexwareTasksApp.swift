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
//  LexwareTasksApp.swift
//  Container app. Required so that macOS registers the widget. Used to
//  test an API key and preview the widget content, and to open the matching
//  Lexware Office page when the widget is clicked (URL scheme lexwaretasks://).
//

import AppKit
import SwiftUI

@main
struct LexwareTasksApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Window("Lexware Tasks", id: "main") {
            ContentView()
        }
        .windowResizability(.contentSize)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    /// false when macOS launched the app only to handle a URL (widget click)
    private var isDefaultLaunch = true

    func applicationDidFinishLaunching(_ notification: Notification) {
        isDefaultLaunch = (notification.userInfo?[NSApplication.launchIsDefaultUserInfoKey] as? Bool) ?? true
        if !isDefaultLaunch {
            // Launched by a widget click: do not show the window
            hideWindows()
            DispatchQueue.main.async { self.hideWindows() }
        }
    }

    /// Widget click: open the matching Lexware Office page in the browser.
    /// If the app was launched only for this, quit again right away.
    func application(_ application: NSApplication, open urls: [URL]) {
        guard let url = urls.first(where: { $0.scheme == TasksLinks.urlScheme }) else { return }
        NSWorkspace.shared.open(TasksLinks.target(from: url).url)
        if !isDefaultLaunch {
            NSApp.terminate(nil)
        }
    }

    /// Closing the window quits the app; the widget keeps running on its own.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    /// orderOut instead of close, so the app does not quit before the URL arrives
    private func hideWindows() {
        NSApp.windows.forEach { $0.orderOut(nil) }
    }
}
