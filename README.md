<p align="center">
  <img src="docs/social-preview.png" alt="Lexware Tasks: macOS widget showing open items, overdue invoices, quotations and vouchers from Lexware Office" width="100%">
</p>

<h1 align="center">Lexware Tasks for macOS</h1>

<p align="center">
  <a href="https://github.com/HFranz/lexware-tasks-macos/actions/workflows/build.yml"><img src="https://github.com/HFranz/lexware-tasks-macos/actions/workflows/build.yml/badge.svg" alt="Build"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-GPLv3-blue.svg" alt="License: GPL v3"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-lightgrey.svg" alt="macOS 14+">
</p>

A desktop and Notification Center widget for macOS that shows the **"Tasks" card of the [Lexware Office](https://www.lexware.de/) dashboard**: open items, overdue invoices, open quotations and vouchers to review, fetched through the Lexware Public API.

Requires macOS 14 or later and a Lexware Office plan with access to the Public API. The layout was designed for macOS 27.
No Apple Developer account is needed to build and run it.

> This is an independent open source project. It is not affiliated with or endorsed by Lexware.
> Lexware is a trademark of its respective owner.

## Screenshot

<p>
  <img src="docs/screenshots/widget-large.png" alt="Large widget: income with open items and an overdue invoice, expenses, quotations and vouchers" width="340">
</p>

## Contents

```
LexwareTasks.xcodeproj
LexwareTasks/                   Container app (connection test, preview, app icon, URL scheme lexwaretasks://)
Shared/                         Included in both targets
  LexwareAPI.swift              Client for the voucherlist endpoint, throttling, retries
  TasksModel.swift              Snapshot, loading, sections and lines
  TaskViews.swift               SwiftUI views for the sections
  Localizable.xcstrings         UI strings in English (source language) and German
LexwareTasksWidget/             WidgetKit extension
  LexwareTasksWidget.swift      Configuration intent (API key), timeline provider, widget, refresh intent, previews
```

## What is shown

The Lexware Office dashboard card has six areas. The Public API provides the data for four of them.

| Dashboard area | In the widget | API request (`GET /v1/voucherlist`) |
|---|---|---|
| Finances: suggestions to review, bank transactions to assign | no | no API endpoint for bank transactions |
| Income: open items, overdue invoices | yes | `invoice, downpaymentinvoice, salesinvoice` with status `open` and `overdue` |
| Expenses: open items, overdue invoices | yes | `purchaseinvoice` with status `open` and `overdue` |
| Wages & salaries | no | no API endpoint for payroll |
| Quotations: open quotations | yes | `quotation` with status `open` |
| Vouchers: to review, drafts | yes | `any` with status `unchecked`; bookkeeping voucher types with status `draft` |

In addition, the widget shows the open amount for income and expenses.

Notes:

- `overdue` is a derived status in the API and cannot be combined with other statuses, so `open` and `overdue` are requested separately and merged by voucher ID.
- Credit notes are not counted as open items. If your numbers differ from the dashboard, the voucher types can be adjusted in `TasksLoader` (`TasksModel.swift`).
- The API allows 2 requests per second. Requests are spaced 600 ms apart and retried with exponential backoff on HTTP 429. One refresh takes 7 requests (about 4–5 seconds).

## Widget sizes

| Size   | Layout                                                         |
|--------|----------------------------------------------------------------|
| Small  | Four key figures: open income, overdue, open expenses, open vouchers |
| Medium | The four areas as a 2 × 2 grid, compact                        |
| Large  | The four areas stacked with dividers, as on the Lexware dashboard |

The widget refreshes roughly every 30 minutes (macOS decides the exact time) or immediately via the ↻ button in its header.
Clicking the widget opens Lexware Office in the browser. In the Medium and Large widget, each area opens its own page:

| Click on                  | Opens                                   |
|---------------------------|-----------------------------------------|
| Income                    | Open items of customers                 |
| Expenses                  | Open items of vendors                   |
| Voucher drafts            | Voucher list filtered to drafts         |
| Anything else, Small widget | Dashboard                             |

On macOS a widget click always launches the widget's own app, so this goes through the app: it receives `lexwaretasks://<target>` (e.g. `lexwaretasks://income`), opens the matching page and quits again without showing its window (if it was not already open).
The app maps each target to a fixed address (`TasksTarget` in `TasksModel.swift`), so the URL scheme cannot be used to open arbitrary addresses.
If a refresh fails (offline, API error), the widget keeps showing the last successful state with a warning symbol and its time.

## Setting up the API key

You create the API key in Lexware Office in the Public API section of the add-ons/extensions (Lexware Office XL or higher).

Choose **individual permissions** and enable only:

- **Belegliste filtern und abrufen** (filter and retrieve the voucher list)

The widget uses no other endpoint, so the key cannot read contacts, download documents or change anything in Lexware Office.
Permissions cannot be changed later; if you need different ones, create a new key and delete the old one.

The key is entered in the widget itself:

1. Right-click the widget → "Edit Widget".
2. Paste the key into the "API Key" field and **press Return**, then click "Done".
   macOS only takes over the value after Return; clicking "Done" right away discards it.
   To check, open "Edit Widget" again: the field must still contain the key.

Each widget has its own configuration, so you can place several widgets for different Lexware accounts side by side.
Please read the notes on how the key is stored under [Privacy and security](#privacy-and-security).

## App

The app is needed so that macOS registers the widget. In it you can test an API key and see a preview of the widget content.
The app does not store the key: it only lives in the window until you close it.
Closing the window quits the app; the widget keeps working on its own.

## Languages

English is the source language, German is translated (String Catalogs `Localizable.xcstrings` and `InfoPlist.xcstrings`).
Amounts and times follow the system's region settings. Any other system language falls back to English.

## Privacy and security

**How the API key is stored – please read this.**
The API key is a parameter of the widget configuration. macOS stores it together with the widget's settings in your user account.
It is **not** stored in the keychain and **not** encrypted by this project. It is also shown in plain text in the "Edit Widget" dialog.
Anyone with access to your unlocked user account (or to an unencrypted backup of it) could read the key and use it to access your Lexware Office data through the API.

Why it is done this way: sharing a keychain item between an app and its widget requires a keychain access group, and that requires a provisioning profile, i.e. an Apple Developer account.
To keep the project buildable for everyone without an account, the key lives in the widget configuration instead.

Recommendations:

- Use FileVault and a screen lock, and keep your backups encrypted.
- Use this widget only on a Mac that only you use.
- Revoke the key in Lexware Office when you no longer use the widget, or if the Mac is lost.

Everything else:

- The app and the widget only connect to `api.lexware.io`. No data is sent anywhere else and nothing is collected.
- The widget only reads data (`GET` requests). It never creates or changes anything in Lexware Office.
- The widget keeps the last successful result (counts and amounts, no names or voucher details) in the extension's `UserDefaults`, so it can show it while offline. It is stored under a hash of the API key, never the key itself.
- The connection test in the app keeps the key in memory only.
- Both run in the macOS App Sandbox with the outgoing network entitlement only.

## Building and installing

1. Open `LexwareTasks.xcodeproj` in Xcode.
2. Signing: no account is needed. Leave *Team* empty (*None*) for both targets under *Signing & Capabilities*; Xcode then signs with "Sign to Run Locally".
   If you have an Apple Developer account, you can select your team instead.
3. Optional: change the bundle identifiers to your own namespace, e.g. `com.example.LexwareTasks` and `com.example.LexwareTasks.Widget`. The widget's identifier must start with the app's identifier.
4. Run the **LexwareTasks** scheme (⌘R) once. Optionally test your API key there.
5. Right-click the desktop → "Edit Widgets…" → search for "Lexware Tasks" and add it.
6. Right-click the widget → "Edit Widget" → enter the API key and press Return (see [Setting up the API key](#setting-up-the-api-key)).

For permanent use, create an archive via *Product → Archive* and export it:

- with a paid Apple Developer account: *Distribute App → Direct Distribution* (signed with Developer ID and notarized),
- without an account or with a free Personal Team: *Distribute App → Debugging*, or copy the built app from *Product → Show Build Folder in Finder*.

Then move the app to `/Applications` and launch it once.

## Updating

1. Increase the build number (*General → Identity → Build*) in both targets.
2. Build, replace the app in `/Applications` and launch it once.
3. If the widget still shows the old version: `killall NotificationCenter chronod`, or remove the widget and add it again.

To check which version of the extension is registered:

```bash
pluginkit -mAvvv -p com.apple.widgetkit-extension | grep -A4 LexwareTasks
```

Old copies (e.g. in `~/Library/Developer/Xcode/DerivedData`) can confuse macOS and should be deleted.

## Troubleshooting

- **"… requires a provisioning profile":** an entitlement that needs an account was added (e.g. keychain sharing or App Groups). The project itself only uses the App Sandbox and outgoing network access, which work without an account.
- **"Right-click the widget…" although a key was entered:** the key was not taken over. Enter it again and press Return before clicking "Done".
  Also check that the field does not contain only spaces, and that the widget was not removed and added again (each new widget starts without a key).
  A widget added before an update may still use an old configuration: run `killall NotificationCenter chronod`, then remove the widget and add it again.
- **"The API key is invalid…":** create a new key in Lexware Office and enter it again in the widget.
- **Logs:** Console app, filter `subsystem:io.github.hfranz.LexwareTasks` (enable debug messages). The logs contain HTTP status codes and item counts, never the API key.

## Changelog

See [`CHANGELOG.md`](CHANGELOG.md).

## Contributing

Bug reports and feature requests are welcome via [GitHub Issues](https://github.com/HFranz/lexware-tasks-macos/issues).
Never post your API key or accounting data in an issue.
When adding user-facing text, please add the German translation to `Localizable.xcstrings` as well.
By contributing, you agree that your contributions are licensed under GPL-3.0-or-later.

## License

Copyright (C) 2026 Heinrich Franz

This program is free software: you can redistribute it and/or modify
it under the terms of the GNU General Public License as published by
the Free Software Foundation, either version 3 of the License, or
(at your option) any later version.

This program is distributed in the hope that it will be useful,
but WITHOUT ANY WARRANTY; without even the implied warranty of
MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
GNU General Public License for more details.

The full license text is in [`LICENSE`](LICENSE)
(see also <https://www.gnu.org/licenses/gpl-3.0.html>).

SPDX-License-Identifier: `GPL-3.0-or-later`
