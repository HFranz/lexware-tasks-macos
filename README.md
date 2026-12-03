<h1 align="center">Lexware Tasks for macOS</h1>

<p align="center">
  <a href="https://github.com/HFranz/lexware-tasks-macos/actions/workflows/build.yml"><img src="https://github.com/HFranz/lexware-tasks-macos/actions/workflows/build.yml/badge.svg" alt="Build"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-GPLv3-blue.svg" alt="License: GPL v3"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-lightgrey.svg" alt="macOS 14+">
</p>

A desktop and Notification Center widget for macOS that shows the **"Tasks" card of the [Lexware Office](https://www.lexware.de/) dashboard**: open items, overdue invoices, open quotations and vouchers to review, fetched through the Lexware Public API.

Requires macOS 14 or later and a Lexware Office plan with access to the Public API. The layout was designed for macOS 27.

> This is an independent open source project. It is not affiliated with or endorsed by Lexware.
> Lexware is a trademark of its respective owner.

## Contents

```
LexwareTasks.xcodeproj
LexwareTasks/                   Container app (API key settings, connection test, app icon)
Shared/                         Included in both targets
  LexwareAPI.swift              Client for the voucherlist endpoint, throttling, retries
  TasksModel.swift              Snapshot, loading, sections and lines
  KeychainStore.swift           API key in the data protection keychain (shared access group)
  TaskViews.swift               SwiftUI views for the sections
  Localizable.xcstrings         UI strings in English (source language) and German
LexwareTasksWidget/             WidgetKit extension
  LexwareTasksWidget.swift      Timeline provider, widget, refresh intent, previews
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
Clicking the widget outside the button opens the Lexware Office dashboard in the browser.
If a refresh fails (offline, API error), the widget keeps showing the last successful state with a warning symbol and its time.

## App

The app is needed so that macOS registers the widget. In it you enter the API key, test the connection and see a preview of the widget content.
Closing the window quits the app; the widget keeps working on its own.

You create the API key in Lexware Office in the Public API section of the add-ons/extensions.

## Languages

English is the source language, German is translated (String Catalogs `Localizable.xcstrings` and `InfoPlist.xcstrings`).
Amounts and times follow the system's region settings. Any other system language falls back to English.

## Privacy

- The API key is stored in the macOS data protection keychain, in an access group shared only by the app and its widget extension.
- The app and the widget only connect to `api.lexware.io`. No data is sent anywhere else and nothing is collected.
- The widget keeps the last successful result (counts and amounts, no names or voucher details) in the extension's `UserDefaults`, so it can show it while offline.
- Both run in the macOS App Sandbox with the outgoing network entitlement only.

## Building and installing

1. Open `LexwareTasks.xcodeproj` in Xcode.
2. Select your team for **both** targets under *Signing & Capabilities* (a free Personal Team is sufficient).
   The keychain access group shared by app and widget requires a valid signature.
3. Change the bundle identifiers to your own namespace, e.g. `com.example.LexwareTasks` and `com.example.LexwareTasks.Widget`. The widget's identifier must start with the app's identifier.
   Adjust the keychain access group in both `.entitlements` files accordingly.
4. Run the **LexwareTasks** scheme (⌘R) once, enter your API key and click **Test Connection**.
5. Right-click the desktop → "Edit Widgets…" → search for "Lexware Tasks".

For permanent use, create an archive via *Product → Archive* and export it:

- with a paid Apple Developer account: *Distribute App → Direct Distribution* (signed with Developer ID and notarized),
- with a free Personal Team: *Distribute App → Debugging*.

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

- **"Add your API key…" although a key is stored:** app and widget are signed with different teams, or the keychain access group differs between the two `.entitlements` files.
- **"The API key is invalid…":** create a new key in Lexware Office and enter it again.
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
