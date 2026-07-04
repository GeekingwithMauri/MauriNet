//
//  SessionMock.swift
//
//
//  Created by Mauricio Chirino on 29/11/20.
//

import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import MauriNet

/// Session double whose replies never carry an HTTP response, mimicking transport-level failures
struct URLFailingSessionMock: URLSessionable {
    func retrieveData(for request: URLRequest) async throws -> (Data, URLResponse) {
        (Data(), plainResponse(for: request))
    }

    func downloadFile(for request: URLRequest) async throws -> (URL, URLResponse) {
        (FileManager.default.temporaryDirectory, plainResponse(for: request))
    }

    func upload(_ payload: Data, for request: URLRequest) async throws -> (Data, URLResponse) {
        (Data(), plainResponse(for: request))
    }

    private func plainResponse(for request: URLRequest) -> URLResponse {
        URLResponse(url: request.url!,
                    mimeType: nil,
                    expectedContentLength: 0,
                    textEncodingName: nil)
    }
}

/// Session double that always replies successfully with dummy content
struct URLSuccessSessionMock: URLSessionable {
    func retrieveData(for request: URLRequest) async throws -> (Data, URLResponse) {
        ("dummyData".data(using: .utf8)!, successResponse(for: request))
    }

    func downloadFile(for request: URLRequest) async throws -> (URL, URLResponse) {
        (FileManager.default.temporaryDirectory, successResponse(for: request))
    }

    func upload(_ payload: Data, for request: URLRequest) async throws -> (Data, URLResponse) {
        (payload, successResponse(for: request))
    }

    private func successResponse(for request: URLRequest) -> URLResponse {
        HTTPURLResponse(url: request.url!,
                        statusCode: 200,
                        httpVersion: nil,
                        headerFields: nil)!
    }
}

/// Fully configurable session mock: stubs replies per task flavor and records
/// the last request/payload that went through it for later assertion
final class ConfigurableSessionMock: URLSessionable, @unchecked Sendable {
    /// Data returned on data/upload replies. Defaults to a non empty dummy
    var stubbedData: Data = "dummyData".data(using: .utf8)!

    /// HTTP status code stamped on the stubbed response. Defaults to `200`
    var stubbedStatusCode: Int = 200

    /// When `false`, replies carry a plain (non-HTTP) response, as in transport failures. Defaults to `true`
    var repliesWithHTTPResponse = true

    /// When set, every session method throws this error instead of replying. Defaults to `nil`
    var stubbedTransportError: Error?

    /// Temporary file location returned on download replies. Defaults to the temporary directory itself
    var stubbedDownloadLocation: URL = FileManager.default.temporaryDirectory

    /// Last request that went through the session
    private(set) var lastRequest: URLRequest?

    /// Last payload that went through the session's upload
    private(set) var lastUploadedPayload: Data?

    func retrieveData(for request: URLRequest) async throws -> (Data, URLResponse) {
        lastRequest = request
        try throwIfStubbed()

        return (stubbedData, assembleResponse(for: request))
    }

    func downloadFile(for request: URLRequest) async throws -> (URL, URLResponse) {
        lastRequest = request
        try throwIfStubbed()

        return (stubbedDownloadLocation, assembleResponse(for: request))
    }

    func upload(_ payload: Data, for request: URLRequest) async throws -> (Data, URLResponse) {
        lastRequest = request
        lastUploadedPayload = payload
        try throwIfStubbed()

        return (stubbedData, assembleResponse(for: request))
    }

    private func throwIfStubbed() throws {
        if let stubbedTransportError = stubbedTransportError {
            throw stubbedTransportError
        }
    }

    private func assembleResponse(for request: URLRequest) -> URLResponse {
        guard repliesWithHTTPResponse else {
            return URLResponse(url: request.url!,
                               mimeType: nil,
                               expectedContentLength: 0,
                               textEncodingName: nil)
        }

        return HTTPURLResponse(url: request.url!,
                               statusCode: stubbedStatusCode,
                               httpVersion: nil,
                               headerFields: nil)!
    }
}
