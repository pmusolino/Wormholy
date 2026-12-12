//
//  Storage.swift
//  Wormholy-SDK-iOS
//
//  Created by Paolo Musolino on 04/02/18.
//  Copyright © 2018 Wormholy. All rights reserved.
//

import Foundation

@MainActor
internal class Storage: NSObject, ObservableObject {

    static let shared = Storage()
    private let byteLimit: Int
    private var bodyBytes = 0

    init(byteLimit: Int = 32 * 1024 * 1024) {
        self.byteLimit = max(0, byteLimit)
    }

    private var countLimit: Int? { Wormholy.limit.map { max(0, $0.intValue) } }

    // The requests array is published to notify SwiftUI views of changes.
    @Published internal private(set) var requests: [RequestModel] = []

    // The webSocketConnections array is published to notify SwiftUI views of changes.
    @Published internal private(set) var webSocketConnections: [WebSocketModel] = []

    // Method to save a request
    internal func saveRequest(_ request: RequestModel?) {
        guard let request = request else { return }

        if let index = requests.firstIndex(where: { $0.id == request.id }) {
            let previous = requests[index]
            previous.storage = nil
            bodyBytes -= previous.retainedBytes
            requests[index] = request
        } else {
            requests.insert(request, at: 0)
        }
        request.storage = self
        adjustBodyBytes(by: request.retainedBytes)
    }

    func adjustBodyBytes(by delta: Int) {
        bodyBytes += delta
        trimRequests()
    }

    private func trimRequests() {
        let limit = countLimit ?? 200
        var end = requests.count
        while end > 0 && (end > limit || bodyBytes > byteLimit) {
            end -= 1
            let evicted = requests[end]
            evicted.storage = nil
            bodyBytes -= evicted.retainedBytes
        }
        if end < requests.count {
            requests.removeSubrange(end...)
        }
    }

    func trimHistory() {
        trimRequests()
        trimWebSocketConnections()
    }

    // Method to clear all requests
    internal func clearRequests() {
        requests.forEach { $0.storage = nil }
        bodyBytes = 0
        requests.removeAll()
    }

    // Method to save a WebSocket connection
    internal func saveWebSocketConnection(_ connection: WebSocketModel) {
        webSocketConnections.insert(connection, at: 0)
        trimWebSocketConnections()
    }

    private func trimWebSocketConnections() {
        if let limit = countLimit, webSocketConnections.count > limit {
            webSocketConnections.removeSubrange(limit...)
        }
    }

    // Method to clear all WebSocket connections
    internal func clearWebSocketConnections() {
        webSocketConnections.removeAll()
    }
}
