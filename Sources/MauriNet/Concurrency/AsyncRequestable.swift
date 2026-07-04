//
//  AsyncRequestable.swift
//
//
//  Created by Mauricio Chirino on 03/07/26.
//

import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Network manager type for Swift concurrency (async/await)
public protocol AsyncRequestable: Sendable {
    /// Triggers a generic request, suspending until the remote server replies
    /// - Parameter request: URL request specifications
    /// - Returns: raw bytes retrieved from the remote server
    /// - Throws: `NetworkError` describing what went wrong with the request
    func request(_ request: URLRequest) async throws -> Data

    /// Downloads the resource at the given request, suspending until it's fully retrieved
    /// - Parameters:
    ///   - request: URL request specifications
    ///   - directory: local directory where the downloaded resource will be stored
    /// - Returns: local file `URL` where the downloaded resource was stored
    /// - Throws: `NetworkError` describing what went wrong with the request
    func download(_ request: URLRequest, into directory: URL) async throws -> URL

    /// Uploads the given payload as the request's body, suspending until the remote server replies
    /// - Parameters:
    ///   - request: URL request specifications. Make sure its `httpMethod` is set accordingly (i.e. `POST` or `PUT`)
    ///   - payload: raw bytes to be uploaded to the remote server
    /// - Returns: raw bytes from the remote server's reply
    /// - Throws: `NetworkError` describing what went wrong with the request
    func upload(_ request: URLRequest, from payload: Data) async throws -> Data
}

public extension AsyncRequestable {
    /// Downloads the resource at the given request into the app's temporary directory
    ///
    /// Convenience over `download(_:into:)`. Move the file to a permanent location (or consume it)
    /// at your earliest convenience since the system may eventually purge temporary files.
    /// - Parameter request: URL request specifications
    /// - Returns: local file `URL` where the downloaded resource was stored
    /// - Throws: `NetworkError` describing what went wrong with the request
    func download(_ request: URLRequest) async throws -> URL {
        try await download(request, into: FileManager.default.temporaryDirectory)
    }
}
