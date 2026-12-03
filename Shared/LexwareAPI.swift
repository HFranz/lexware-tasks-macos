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
//  LexwareAPI.swift
//  Minimal client for the Lexware Public API (voucherlist endpoint only).
//  Docs: https://developers.lexware.io/docs/
//

import Foundation
import OSLog

/// Log output in the Console app: filter by "Subsystem: io.github.hfranz.LexwareTasks"
let apiLog = Logger(subsystem: "io.github.hfranz.LexwareTasks", category: "API")

// MARK: - Models

struct VoucherListPage: Decodable {
    let content: [VoucherListItem]
    let totalPages: Int
    let totalElements: Int
    let last: Bool?
}

struct VoucherListItem: Decodable {
    let id: String
    let voucherType: String
    let voucherStatus: String
    let voucherNumber: String?
    let dueDate: String?
    let totalAmount: Decimal?
    /// May be null, e.g. for drafts or non-invoice vouchers.
    let openAmount: Decimal?
}

// MARK: - Errors

enum LexwareAPIError: LocalizedError {
    case missingAPIKey
    case unauthorized
    case rateLimited
    case http(Int)
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return String(localized: "No API key stored.")
        case .unauthorized:
            return String(localized: "The API key is invalid or lacks permission.")
        case .rateLimited:
            return String(localized: "Lexware API rate limit reached. Please try again later.")
        case .http(let code):
            return String(localized: "Lexware API error (HTTP \(code)).")
        case .invalidResponse:
            return String(localized: "Invalid response from the Lexware API.")
        }
    }
}

// MARK: - Throttle

/// The API allows at most 2 requests per second per client.
/// Requests are spaced 600 ms apart to stay safely below that.
actor RequestThrottle {
    private var last: ContinuousClock.Instant?
    private let minInterval: Duration = .milliseconds(600)

    func wait() async throws {
        let clock = ContinuousClock()
        if let last {
            let next = last.advanced(by: minInterval)
            if clock.now < next {
                try await Task.sleep(until: next, clock: clock)
            }
        }
        last = clock.now
    }
}

// MARK: - Client

struct LexwareClient {
    static let baseURL = URL(string: "https://api.lexware.io/v1/")!

    private let apiKey: String
    private let session: URLSession
    private let throttle = RequestThrottle()

    init(apiKey: String, session: URLSession = .shared) {
        self.apiKey = apiKey
        self.session = session
    }

    /// Returns all vouchers (across all pages) with the given types and status.
    /// `status` must be a single value: "overdue" cannot be combined with others.
    func voucherList(types: [String], status: String) async throws -> [VoucherListItem] {
        var items: [VoucherListItem] = []
        var page = 0
        while true {
            var components = URLComponents(
                url: Self.baseURL.appendingPathComponent("voucherlist"),
                resolvingAgainstBaseURL: false
            )!
            components.queryItems = [
                URLQueryItem(name: "voucherType", value: types.joined(separator: ",")),
                URLQueryItem(name: "voucherStatus", value: status),
                URLQueryItem(name: "size", value: "250"),
                URLQueryItem(name: "page", value: String(page)),
            ]
            let result: VoucherListPage = try await get(components.url!)
            items += result.content
            let isLast = result.last ?? (page + 1 >= result.totalPages)
            if isLast || result.content.isEmpty || page + 1 >= result.totalPages { break }
            page += 1
        }
        apiLog.debug("voucherlist \(status, privacy: .public): \(items.count, privacy: .public) items")
        return items
    }

    private func get<T: Decodable>(_ url: URL, attempt: Int = 0) async throws -> T {
        try await throttle.wait()

        var request = URLRequest(url: url)
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.timeoutInterval = 15

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw LexwareAPIError.invalidResponse }

        switch http.statusCode {
        case 200:
            return try JSONDecoder().decode(T.self, from: data)
        case 401, 403:
            throw LexwareAPIError.unauthorized
        case 429:
            // Retry with exponential backoff (1 s, 2 s, 4 s), as recommended by Lexware
            guard attempt < 3 else { throw LexwareAPIError.rateLimited }
            apiLog.notice("HTTP 429, retry \(attempt + 1, privacy: .public)")
            try await Task.sleep(for: .seconds(1 << attempt))
            return try await get(url, attempt: attempt + 1)
        default:
            apiLog.error("HTTP \(http.statusCode, privacy: .public): \(String(decoding: data.prefix(500), as: UTF8.self), privacy: .public)")
            throw LexwareAPIError.http(http.statusCode)
        }
    }
}
