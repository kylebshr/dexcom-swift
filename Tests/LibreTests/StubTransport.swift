import CGMKit
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// A transport that replays canned responses in order and records the
/// requests it receives.
final class StubTransport: HTTPTransport, @unchecked Sendable {
    struct NoResponseQueued: Error {}

    private let lock = NSLock()
    private var responses: [(statusCode: Int, body: Data)] = []
    private var recorded: [URLRequest] = []

    var requests: [URLRequest] {
        lock.lock()
        defer { lock.unlock() }
        return recorded
    }

    func enqueue(statusCode: Int = 200, json: String) {
        lock.lock()
        defer { lock.unlock() }
        responses.append((statusCode, Data(json.utf8)))
    }

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        try dequeue(request)
    }

    private func dequeue(_ request: URLRequest) throws -> (Data, URLResponse) {
        lock.lock()
        defer { lock.unlock() }

        recorded.append(request)

        guard !responses.isEmpty else {
            throw NoResponseQueued()
        }

        let (statusCode, body) = responses.removeFirst()
        let response = HTTPURLResponse(
            url: request.url!,
            statusCode: statusCode,
            httpVersion: "HTTP/1.1",
            headerFields: nil
        )!

        return (body, response)
    }
}

/// Records values delivered to `@Sendable` callbacks, like `onSessionChange`.
final class Recorder<Value>: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [Value] = []

    var values: [Value] {
        lock.lock()
        defer { lock.unlock() }
        return storage
    }

    func record(_ value: Value) {
        lock.lock()
        defer { lock.unlock() }
        storage.append(value)
    }
}
