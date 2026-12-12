//
//  RequestDetailView.swift
//  Wormholy
//
//  Created by Paolo Musolino on 21/11/24.
//

import SwiftUI

internal struct RequestDetailView: View {
    @State private var showAlert = false
    @State private var alertMessage = ""
    @ObservedObject var request: RequestModel
    @State private var shareSheetPayload: ShareSheetPayload?

    var body: some View {
        List {
            Section("Overview") {
                Text(RequestModelBeautifier.overview(request: request).0)
                    .onTapGesture {
                        copyToClipboard(text: RequestModelBeautifier.overview(request: request).1)
                    }
            }

            Section("Request Header") {
                Text(RequestModelBeautifier.header(request.headers).0)
                    .onTapGesture {
                        copyToClipboard(text: RequestModelBeautifier.header(request.headers).1)
                    }
            }

            Section("Request Body") {
                if let notice = request.requestTruncation {
                    Text(notice).foregroundStyle(.secondary)
                }
                if let httpBody = request.httpBody {
                    NavigationLink("View body") {
                        BodyDetailView(dataBody: httpBody, kind: .request, truncated: request.requestTruncation != nil)
                    }
                } else {
                    Text("No body available")
                        .foregroundStyle(.secondary)
                }
            }

            Section("Response Header") {
                Text(RequestModelBeautifier.header(request.responseHeaders).0)
                    .onTapGesture {
                        copyToClipboard(text: RequestModelBeautifier.header(request.responseHeaders).1)
                    }
            }

            Section("Response Body") {
                if let notice = request.responseTruncation {
                    Text(notice).foregroundStyle(.secondary)
                }
                if let dataResponse = request.dataResponse {
                    NavigationLink("View body") {
                        BodyDetailView(dataBody: dataResponse, kind: .response, truncated: request.responseTruncation != nil)
                    }
                } else {
                    Text("No body available")
                        .foregroundStyle(.secondary)
                }
            }

            if let errorDescription = request.errorClientDescription {
                Section("Error") {
                    Text("**Error**: \(errorDescription)")
                        .foregroundColor(.red)
                        .onTapGesture {
                            copyToClipboard(text: errorDescription)
                        }
                }
            }
        }
        .textSelection(.enabled)
        .listStyle(.insetGrouped)
        .navigationTitle(URL(string: request.url)?.path ?? "Request Detail")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button("Share", systemImage: "square.and.arrow.up") {
                        presentShareSheet(with: .flat)
                    }
                    Button("Share as cURL", systemImage: "terminal") {
                        presentShareSheet(with: .curl)
                    }
                    .disabled(request.requestTruncation != nil)
                    Button("Share as Postman", systemImage: "shippingbox") {
                        presentShareSheet(with: .postman)
                    }
                    .disabled(request.requestTruncation != nil)
                } label: {
                    Label("More", systemImage: "ellipsis.circle")
                }
            }
        }
        .sheet(item: $shareSheetPayload) { payload in
            ShareUtils.shareRequests(requests: payload.requests, requestExportOption: payload.exportOption)
        }
        .alert(alertMessage, isPresented: $showAlert) {
            Button("OK", role: .cancel) { }
        }
    }

    private func presentShareSheet(with option: RequestResponseExportOption) {
        shareSheetPayload = ShareSheetPayload(requests: [request], exportOption: option)
    }
    
    private func copyToClipboard(text: String) {
        UIPasteboard.general.string = text
        alertMessage = "Copied to clipboard"
        showAlert = true
    }
}

private struct ShareSheetPayload: Identifiable {
    let id = UUID()
    let requests: [RequestModel]
    let exportOption: RequestResponseExportOption
}

struct RequestDetailView_Previews: PreviewProvider {
    static var previews: some View {
        // Create a fake request for preview
        let fakeRequest = RequestModel(
            id: UUID().uuidString,
            url: "https://example.com/api/v1/resources/items/12345/details?include=all&expand=full",
            host: "example.com",
            port: 443,
            scheme: "https",
            startDate: Date(),
            method: "GET",
            headers: [
                "Content-Type": "application/json",
                "Authorization": "Bearer token",
                "Accept": "application/json",
                "User-Agent": "Wormholy/1.0"
            ],
            credentials: ["user": "password"],
            cookies: "sessionid=abc123;",
            httpBody: nil,
            code: 200,
            responseHeaders: [
                "Content-Type": "application/json",
                "Cache-Control": "no-cache",
                "Server": "Apache/2.4.41 (Ubuntu)"
            ],
            dataResponse: nil,
            errorClientDescription: nil,
            duration: 1.23
        )
        
        // Create a fake request with an error for preview
        let fakeErrorRequest = RequestModel(
            id: UUID().uuidString,
            url: "https://example.com/api/v1/resources/items/12345/details?include=all&expand=full",
            host: "example.com",
            port: 443,
            scheme: "https",
            startDate: Date(),
            method: "GET",
            headers: [
                "Content-Type": "application/json",
                "Authorization": "Bearer token",
                "Accept": "application/json",
                "User-Agent": "Wormholy/1.0"
            ],
            credentials: ["user": "password"],
            cookies: "sessionid=abc123;",
            httpBody: nil,
            code: 500,
            responseHeaders: [
                "Content-Type": "application/json",
                "Cache-Control": "no-cache",
                "Server": "Apache/2.4.41 (Ubuntu)"
            ],
            dataResponse: nil,
            errorClientDescription: "Internal Server Error",
            duration: 1.23
        )
        
        return Group {
            RequestDetailView(request: fakeRequest)
            RequestDetailView(request: fakeErrorRequest)
        }
    }
}
