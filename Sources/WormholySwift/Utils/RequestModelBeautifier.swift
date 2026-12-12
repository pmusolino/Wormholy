//
//  RequestModelBeautifier.swift
//  Wormholy-iOS
//
//  Created by Paolo Musolino on 18/04/18.
//  Copyright © 2018 Wormholy. All rights reserved.
//

import UIKit
import SwiftUI

internal class RequestModelBeautifier {
    
    static func overview(request: RequestModel) -> (LocalizedStringKey, String) {
        let url = "**URL:** \(request.url)\n"
        let method = "**Method:** \(request.method)\n"
        let responseCode = "**Response Code:** \(request.code != 0 ? "\(request.code)" : "-")\n"
        let requestStartTime = "**Request Start Time:** \(request.requestStartDate?.stringWithFormat(dateFormat: "MMM d yyyy - HH:mm:ss") ?? "-")\n"
        let requestEndTime = "**Request End Time:** \(request.requestEndDate?.stringWithFormat(dateFormat: "MMM d yyyy - HH:mm:ss") ?? "-")\n"
        let responseStartTime = "**Response Start Time:** \(request.responseStartDate?.stringWithFormat(dateFormat: "MMM d yyyy - HH:mm:ss") ?? "-")\n"
        let responseEndTime = "**Response End Time:** \(request.responseEndDate?.stringWithFormat(dateFormat: "MMM d yyyy - HH:mm:ss") ?? "-")\n"
        let duration = "**Duration:** \(request.duration?.formattedMilliseconds() ?? "-")\n"
        let requestBodyBytesBeforeEncoding = "**Request Body Bytes Before Encoding:** \(request.countOfRequestBodyBytesBeforeEncoding ?? 0)\n"
        let requestBodyBytesSent = "**Request Body Bytes Sent:** \(request.countOfRequestBodyBytesSent ?? 0)\n"
        let requestHeaderBytesSent = "**Request Header Bytes Sent:** \(request.countOfRequestHeaderBytesSent ?? 0)\n"
        let responseBodyBytesAfterDecoding = "**Response Body Bytes After Decoding:** \(request.countOfResponseBodyBytesAfterDecoding ?? 0)\n"
        let responseBodyBytesReceived = "**Response Body Bytes Received:** \(request.countOfResponseBodyBytesReceived ?? 0)\n"
        let responseHeaderBytesReceived = "**Response Header Bytes Received:** \(request.countOfResponseHeaderBytesReceived ?? 0)"
        
        let combinedString = [
            url, method, responseCode, requestStartTime, requestEndTime, responseStartTime, responseEndTime, duration,
            requestBodyBytesBeforeEncoding, requestBodyBytesSent, requestHeaderBytesSent,
            responseBodyBytesAfterDecoding, responseBodyBytesReceived, responseHeaderBytesReceived
        ].joined()
        
        return (LocalizedStringKey(combinedString), combinedString)
    }
    
    static func header(_ headers: [String: String]?) -> (LocalizedStringKey, String) {
        guard let headerDictionary = headers else {
            return (LocalizedStringKey("-"), "-")
        }
        let combinedString = headerDictionary.map { "**\($0.key):** \($0.value)" }.joined(separator: "\n")
        return (LocalizedStringKey(combinedString), combinedString)
    }
    
    static func bodyText(_ data: Data?, truncated: Bool) -> String? {
        guard let data else { return nil }
        if let text = String(data: data, encoding: .utf8) {
            return text.prettyPrintedJSON ?? text
        }
        // A byte limit can split the final UTF-8 scalar.
        guard truncated, let start = data.suffix(3).lastIndex(where: { $0 & 0xC0 != 0x80 }),
              (0xC2...0xF4).contains(data[start]),
              data.distance(from: start, to: data.endIndex) < (~data[start]).leadingZeroBitCount else {
            return nil
        }
        return String(data: data[..<start], encoding: .utf8)
    }

    static func txtExport(request: RequestModel) -> String {
        var txt: String = ""
        txt += "*** Overview *** \n"
        txt += "\(String(describing: overview(request: request).1))\n\n"
        txt += "*** Request Header *** \n"
        txt += "\(String(describing: header(request.headers).1))\n\n"
        txt += "*** Request Body *** \n"
        if let notice = request.requestTruncation { txt += notice + "\n" }
        txt += "\(bodyText(request.httpBody, truncated: request.requestTruncation != nil) ?? "-")\n\n"
        txt += "*** Response Header *** \n"
        txt += "\(String(describing: header(request.responseHeaders).1))\n\n"
        txt += "*** Response Body *** \n"
        if let notice = request.responseTruncation { txt += notice + "\n" }
        txt += "\(bodyText(request.dataResponse, truncated: request.responseTruncation != nil) ?? "-")\n\n"
        txt += "------------------------------------------------------------------------\n"
        txt += "------------------------------------------------------------------------\n"
        txt += "------------------------------------------------------------------------\n\n\n\n"
        return txt
    }
    
    static func curlExport(request: RequestModel) -> String {
        request.curlRequest
    }
}

extension String {
    var prettyPrintedJSON: String? {
        guard let stringData = self.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: stringData, options: []),
              let jsonData = try? JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted,.sortedKeys]),
              let formattedJSON = String(data: jsonData, encoding: .utf8) else { return nil }

        return formattedJSON.replacingOccurrences(of: "\\/", with: "/")
    }
}
