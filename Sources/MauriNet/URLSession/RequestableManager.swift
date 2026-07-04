//
//  RequestableManager.swift
//
//
//  Created by Mauricio Chirino on 07/12/20.
//

import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Custom `Result` object for type of networking result
public typealias NetworkResult = @Sendable (Result<Data, NetworkError>) -> Void

extension URLSession: URLSessionable {
    public func retrieveData(for request: URLRequest) async throws -> (Data, URLResponse) {
        try await data(for: request)
    }

    public func downloadFile(for request: URLRequest) async throws -> (URL, URLResponse) {
        try await download(for: request)
    }

    public func upload(_ payload: Data, for request: URLRequest) async throws -> (Data, URLResponse) {
        try await upload(for: request, from: payload)
    }
}

/// Network session type
public protocol URLSessionable: Sendable {
    /// Retrieves the contents for the given request, honoring its whole specification (HTTP method, headers, body and timeout)
    /// - Parameter request: URL request specifications
    /// - Returns: raw bytes retrieved from the remote server alongside its response metadata
    func retrieveData(for request: URLRequest) async throws -> (Data, URLResponse)

    /// Downloads the resource at the given request into a temporary file
    /// - Parameter request: URL request specifications
    /// - Returns: temporary file location where the resource was stored alongside its response metadata
    func downloadFile(for request: URLRequest) async throws -> (URL, URLResponse)

    /// Uploads the given payload as the request's body
    /// - Parameters:
    ///   - payload: raw bytes to be uploaded to the remote server
    ///   - request: URL request specifications
    /// - Returns: raw bytes from the remote server's reply alongside its response metadata
    func upload(_ payload: Data, for request: URLRequest) async throws -> (Data, URLResponse)
}

/// Network manager type
public protocol RequestableManager {
    /// Triggers a generic request in an asynchronous matter
    /// - Parameters:
    ///   - request: URL request specifications
    ///   - completion: Resulting completion closure from request
    func request(_ request: URLRequest, completion: @escaping NetworkResult)
}
