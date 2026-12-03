# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [1.1.0] - 2026-12-03

### Added

- Medium and Large widget: clicking an area opens the matching Lexware Office
  page (open items of customers or vendors, voucher drafts) instead of the
  dashboard.

### Fixed

- Clicking the widget now opens the Lexware Office dashboard in the browser.
  The click goes through the app (URL scheme `lexwaretasks://`), because
  macOS always passes widget clicks to the containing app.

## [1.0.0] - 2026-12-03

### Added

- Widget showing the "Tasks" card of the Lexware Office dashboard in three
  sizes: Small (key figures), Medium (2 × 2 grid) and Large (stacked, as on
  the dashboard).
- Income and expenses: open items with open amount and overdue invoices.
  Open quotations. Vouchers to review and voucher drafts.
- Refresh button in the widget (App Intents) and automatic refresh roughly
  every 30 minutes. The last successful state is shown with a warning when
  a refresh fails.
- Clicking the widget opens the Lexware Office dashboard in the browser.
- API key as a parameter of the widget configuration ("Edit Widget"), so the
  project builds and runs without an Apple Developer account. Several widgets
  can show different Lexware accounts. The README explains how the key is
  stored.
- Companion app to test an API key (without storing it) and preview the
  widget content.
- Throttling to stay below the API rate limit of 2 requests per second,
  with exponential backoff on HTTP 429.
- English and German localization.
- App icon.

[Unreleased]: https://github.com/HFranz/lexware-tasks-macos/compare/v1.1.0...HEAD
[1.1.0]: https://github.com/HFranz/lexware-tasks-macos/compare/v1.0.0...v1.1.0
[1.0.0]: https://github.com/HFranz/lexware-tasks-macos/releases/tag/v1.0.0
