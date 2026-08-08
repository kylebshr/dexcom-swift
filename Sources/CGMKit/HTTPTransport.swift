//
//  HTTPTransport.swift
//  CGMKit
//
//  Created by Kyle Bashour on 8/8/26.
//

import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Performs HTTP requests on behalf of a client. ``URLSessionTransport`` is
/// the default everywhere a transport is accepted; provide a custom
/// implementation to stub requests in tests or route them through a proxy.
public protocol HTTPTransport: Sendable {
    func data(for request: URLRequest) async throws -> (Data, URLResponse)
}

/// The standard transport: a `URLSession`.
public struct URLSessionTransport: HTTPTransport {
    public var session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        try await session.data(for: request)
    }
}
