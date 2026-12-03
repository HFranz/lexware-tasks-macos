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
//  TasksModel.swift
//  The data shown in the widget, how it is loaded from the API and how it
//  is turned into sections and lines (as on the Lexware Office dashboard).
//

import Foundation

// MARK: - Snapshot

/// Open items of one area (income or expenses).
struct OpenItemsSummary: Codable, Equatable {
    var count: Int
    var overdueCount: Int
    var openAmount: Decimal

    init(count: Int, overdueCount: Int, openAmount: Decimal) {
        self.count = count
        self.overdueCount = overdueCount
        self.openAmount = openAmount
    }

    /// Merges the results for status "open" and "overdue" (deduplicated by ID).
    /// "overdue" is a derived status in the API and cannot be combined with
    /// other statuses in one request.
    init(open: [VoucherListItem], overdue: [VoucherListItem]) {
        var byId: [String: VoucherListItem] = [:]
        for item in open + overdue { byId[item.id] = item }

        var overdueIds = Set(overdue.map(\.id))
        for item in open where item.voucherStatus == "overdue" { overdueIds.insert(item.id) }

        count = byId.count
        overdueCount = overdueIds.count
        openAmount = byId.values.reduce(Decimal(0)) { $0 + ($1.openAmount ?? $1.totalAmount ?? 0) }
    }
}

struct TasksSnapshot: Codable, Equatable {
    var income: OpenItemsSummary
    var expenses: OpenItemsSummary
    var openQuotations: Int
    var vouchersToReview: Int
    var voucherDrafts: Int
    var fetchedAt: Date

    static let sample = TasksSnapshot(
        income: OpenItemsSummary(count: 3, overdueCount: 1, openAmount: 4_280.50),
        expenses: OpenItemsSummary(count: 2, overdueCount: 0, openAmount: 612.30),
        openQuotations: 0,
        vouchersToReview: 1,
        voucherDrafts: 1,
        fetchedAt: Date()
    )
}

// MARK: - Loading

enum TasksLoader {
    /// Invoices from the invoicing module plus recorded income vouchers.
    static let incomeTypes = ["invoice", "downpaymentinvoice", "salesinvoice"]
    /// Incoming invoices.
    static let expenseTypes = ["purchaseinvoice"]
    /// Bookkeeping vouchers ("Belege" on the dashboard).
    static let bookkeepingTypes = ["salesinvoice", "salescreditnote", "purchaseinvoice", "purchasecreditnote"]

    /// Seven requests (plus further pages if needed), throttled to stay below 2 requests/s.
    static func load(apiKey: String) async throws -> TasksSnapshot {
        let client = LexwareClient(apiKey: apiKey)

        let incomeOpen = try await client.voucherList(types: incomeTypes, status: "open")
        let incomeOverdue = try await client.voucherList(types: incomeTypes, status: "overdue")
        let expensesOpen = try await client.voucherList(types: expenseTypes, status: "open")
        let expensesOverdue = try await client.voucherList(types: expenseTypes, status: "overdue")
        let quotations = try await client.voucherList(types: ["quotation"], status: "open")
        let unchecked = try await client.voucherList(types: ["any"], status: "unchecked")
        let drafts = try await client.voucherList(types: bookkeepingTypes, status: "draft")

        return TasksSnapshot(
            income: OpenItemsSummary(open: incomeOpen, overdue: incomeOverdue),
            expenses: OpenItemsSummary(open: expensesOpen, overdue: expensesOverdue),
            openQuotations: quotations.count,
            vouchersToReview: unchecked.count,
            voucherDrafts: drafts.count,
            fetchedAt: Date()
        )
    }
}

// MARK: - Sections and lines

struct TaskLine: Identifiable {
    enum Style { case normal, attention, done }

    let id: String
    let text: String
    var amount: String? = nil
    var style: Style = .normal
    /// Lexware Office page opened when the line is clicked in the widget
    var target: TasksTarget = .dashboard
}

struct TaskSection: Identifiable {
    let id: String
    let title: String
    /// Page opened when the section title is clicked in the widget
    let target: TasksTarget
    let lines: [TaskLine]
}

extension TasksSnapshot {
    /// Income, Expenses, Quotations, Vouchers (in the order of the Lexware dashboard).
    var sections: [TaskSection] {
        [
            TaskSection(id: "income", title: String(localized: "Income"), target: .income,
                        lines: Self.openItemLines(income, id: "income", target: .income)),
            TaskSection(id: "expenses", title: String(localized: "Expenses"), target: .expenses,
                        lines: Self.openItemLines(expenses, id: "expenses", target: .expenses)),
            TaskSection(id: "quotations", title: String(localized: "Quotations"), target: .quotations,
                        lines: quotationLines),
            TaskSection(id: "vouchers", title: String(localized: "Vouchers"), target: .vouchers,
                        lines: voucherLines),
        ]
    }

    private static func openItemLines(_ summary: OpenItemsSummary, id: String, target: TasksTarget) -> [TaskLine] {
        guard summary.count > 0 else {
            return [TaskLine(id: "\(id).none", text: String(localized: "No open items"), style: .done, target: target)]
        }
        var lines = [TaskLine(id: "\(id).open",
                              text: String(localized: "\(summary.count) open items"),
                              amount: summary.openAmount.currencyString,
                              target: target)]
        if summary.overdueCount > 0 {
            lines.append(TaskLine(id: "\(id).overdue",
                                  text: String(localized: "\(summary.overdueCount) overdue invoices"),
                                  style: .attention,
                                  target: target))
        }
        return lines
    }

    private var quotationLines: [TaskLine] {
        guard openQuotations > 0 else {
            return [TaskLine(id: "quotations.none", text: String(localized: "No open quotations"), style: .done, target: .quotations)]
        }
        return [TaskLine(id: "quotations.open", text: String(localized: "\(openQuotations) open quotations"), target: .quotations)]
    }

    private var voucherLines: [TaskLine] {
        var lines: [TaskLine] = []
        if vouchersToReview > 0 {
            lines.append(TaskLine(id: "vouchers.review", text: String(localized: "\(vouchersToReview) vouchers to review"), target: .vouchersToReview))
        }
        if voucherDrafts > 0 {
            lines.append(TaskLine(id: "vouchers.drafts", text: String(localized: "\(voucherDrafts) voucher drafts"), target: .voucherDrafts))
        }
        return lines.isEmpty
            ? [TaskLine(id: "vouchers.none", text: String(localized: "Nothing to review"), style: .done, target: .vouchers)]
            : lines
    }
}

// MARK: - Links

/// Lexware Office pages that can be opened from the widget.
/// The widget only passes the raw value (lexwaretasks://<target>); the app
/// maps it to a fixed URL, so the URL scheme cannot open arbitrary addresses.
enum TasksTarget: String, CaseIterable {
    case dashboard
    case income
    case expenses
    case quotations
    case vouchers
    case vouchersToReview
    case voucherDrafts

    var url: URL {
        switch self {
        case .dashboard:
            return URL(string: "https://app.lexware.de/dashboard/")!
        case .income:
            return URL(string: "https://app.lexware.de/dashboard-detail#!/openItems?contactType=customer")!
        case .expenses:
            return URL(string: "https://app.lexware.de/dashboard-detail#!/openItems?contactType=vendor")!
        case .quotations, .vouchers, .vouchersToReview:
            // No dedicated page known yet
            return URL(string: "https://app.lexware.de/dashboard/")!
        case .voucherDrafts:
            return URL(string: "https://app.lexware.de/vouchers#!/VoucherList/?filter=draft")!
        }
    }
}

enum TasksLinks {
    /// Custom URL scheme of the app (see LexwareTasks/Info.plist).
    /// A widget click always launches the containing app; the app then opens
    /// the page in the browser.
    static let urlScheme = "lexwaretasks"

    static func widgetURL(for target: TasksTarget) -> URL {
        URL(string: "\(urlScheme)://\(target.rawValue)")!
    }

    /// lexwaretasks://<target> → target; unknown values fall back to the dashboard
    static func target(from url: URL) -> TasksTarget {
        TasksTarget(rawValue: url.host ?? "") ?? .dashboard
    }
}

// MARK: - Formatting

extension Decimal {
    /// Amounts are always in EUR (the API only supports EUR); the format follows the system region.
    var currencyString: String {
        formatted(.currency(code: "EUR"))
    }
}
