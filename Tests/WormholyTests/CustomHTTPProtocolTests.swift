// Copyright (c) 2026 Wormholy contributors
// SPDX-License-Identifier: MIT

import XCTest
@testable import WormholySwift

final class CustomHTTPProtocolTests: XCTestCase {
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

private final class DisablingProtocol: CustomHTTPProtocol {
    override func startLoading() {
        session?.invalidateAndCancel()
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubResponseProtocol.self]
        session = URLSession(configuration: configuration, delegate: self, delegateQueue: nil)

        Wormholy.isEnabled = false
        super.startLoading()
        XCTAssertNil(currentRequest)
    }
}

private final class StubResponseProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data("OK".utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
