// Copyright (c) 2026 Wormholy contributors
// SPDX-License-Identifier: MIT

import XCTest
@testable import WormholySwift

final class CustomHTTPProtocolTests: XCTestCase {
    @MainActor
    func testBodyLimitPreservesPrefixAcrossChunksAndBoundsStreamReads() async {
        let limit = RequestModel.bodyLimit
        let request = NSMutableURLRequest(url: URL(string: "https://example.invalid")!)
        let prefix = String(repeating: "a", count: limit - 1)
        let payload = Data((prefix + "é").utf8)
        request.httpBody = payload
        let model = RequestModel(request: request, session: nil)
        model.receive(Data([2]))
        model.receive(payload)
        model.receive(Data([3]))
        await withCheckedContinuation { continuation in
            DispatchQueue.main.async { continuation.resume() }
        }

        XCTAssertEqual(model.httpBody, payload.prefix(limit))
        XCTAssertEqual(model.originalRequestSize, payload.count)
        XCTAssertEqual(RequestModelBeautifier.bodyText(model.httpBody, truncated: true), prefix)
        XCTAssertEqual(model.dataResponse, Data([2]) + payload.prefix(limit - 1))
        XCTAssertEqual(model.originalResponseSize, payload.count + 2)
        XCTAssertNotNil(model.responseTruncation)
        XCTAssertNil(model.postmanItem)
        let stream = InputStream(data: payload).readBody(limit: limit)
        XCTAssertEqual(stream.data, model.httpBody)
        XCTAssertTrue(stream.truncated)
        XCTAssertFalse(InputStream(data: stream.data).readBody(limit: limit).truncated)
    }

    @MainActor
    func testHistoryTrimsOnLimitChangesAndResponseGrowth() async {
        let count = Wormholy.limit
        Storage.shared.clearRequests()
        defer {
            Storage.shared.clearRequests()
            Wormholy.limit = count
        }
        Wormholy.limit = nil
        let request = NSMutableURLRequest(url: URL(string: "https://example.invalid")!)
        request.httpBody = Data([1, 2])
        for _ in 0...200 {
            Storage.shared.saveRequest(RequestModel(request: request, session: nil))
        }
        XCTAssertEqual(Storage.shared.requests.count, 200)
        Wormholy.limit = 2
        XCTAssertEqual(Wormholy.limit, 2)
        XCTAssertEqual(Storage.shared.requests.count, 2)

        let storage = Storage(byteLimit: 8)
        let first = RequestModel(request: request, session: nil)
        let newest = RequestModel(request: request, session: nil)
        storage.saveRequest(first)
        storage.saveRequest(newest)
        newest.receive(Data(repeating: 3, count: 5))
        first.receive(Data(repeating: 4, count: 2))
        await withCheckedContinuation { continuation in
            DispatchQueue.main.async { continuation.resume() }
        }
        XCTAssertEqual(storage.requests, [newest])
    }

    @MainActor
    func testTruncationStillDeliversFullResponse() async throws {
        let enabled = Wormholy.isEnabled
        Wormholy.isEnabled = true
        Storage.shared.clearRequests()
        defer {
            Wormholy.isEnabled = enabled
            Storage.shared.clearRequests()
        }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubbedProtocol.self]
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        let url = URL(string: "https://example.invalid/large")!
        let (data, _) = try await session.data(from: url)
        XCTAssertEqual(data, StubResponseProtocol.largePayload)
        let model = try XCTUnwrap(Storage.shared.requests.first { $0.url == url.absoluteString })
        XCTAssertEqual(model.dataResponse, data.prefix(RequestModel.bodyLimit))
        XCTAssertEqual(model.originalResponseSize, data.count)
    }

    func testCanInitReturnsFalseForWebSocketUpgradeRequests() {
        Wormholy.isEnabled = true

        var request = URLRequest(url: URL(string: "https://example.com/socket")!)
        request.setValue("websocket", forHTTPHeaderField: "Upgrade")

        XCTAssertFalse(CustomHTTPProtocol.canInit(with: request))
    }

    func testCanInitReturnsTrueForRegularHTTPRequests() {
        Wormholy.isEnabled = true
        CustomHTTPProtocol.ignoredHosts = []

        let request = URLRequest(url: URL(string: "https://example.com/api")!)

        XCTAssertTrue(CustomHTTPProtocol.canInit(with: request))
    }

    func testDisablingAfterAcceptanceForwardsResponseWithoutRecording() {
        let wasEnabled = Wormholy.isEnabled
        Wormholy.isEnabled = true
        defer { Wormholy.isEnabled = wasEnabled }

        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [DisablingProtocol.self]
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }

        let completed = expectation(description: "Response delivered")
        session.dataTask(with: URL(string: "https://example.invalid/test")!) { data, response, error in
            XCTAssertNil(error)
            XCTAssertEqual((response as? HTTPURLResponse)?.statusCode, 200)
            XCTAssertEqual(data, Data("OK".utf8))
            completed.fulfill()
        }.resume()
        wait(for: [completed], timeout: 3)
    }
}

private class StubbedProtocol: CustomHTTPProtocol {
    override func startLoading() {
        session?.invalidateAndCancel()
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubResponseProtocol.self]
        session = URLSession(configuration: configuration, delegate: self, delegateQueue: nil)

        super.startLoading()
    }
}

private final class DisablingProtocol: StubbedProtocol {
    override func startLoading() {
        Wormholy.isEnabled = false
        super.startLoading()
        XCTAssertNil(currentRequest)
    }
}

private final class StubResponseProtocol: URLProtocol {
    static let largePayload = Data(repeating: 42, count: RequestModel.bodyLimit + 1)

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: request.url?.path == "/large" ? Self.largePayload : Data("OK".utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
