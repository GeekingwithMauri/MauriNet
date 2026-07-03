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
public typealias NetworkResult = (Result<Data, NetworkError>) -> Void

/// Wrapper for encapsulating Foundation native response values from Data task
public typealias DataTaskResult = @Sendable (Data?, URLResponse?, Error?) -> Void

/// Wrapper for encapsulating Foundation native response values from Download task
public typealias DownloadTaskResult = @Sendable (URL?, URLResponse?, Error?) -> Void

extension URLSession: URLSessionable {
    public func dataTaskWithURL(_ request: URLRequest, completion: @escaping DataTaskResult) -> URLSessionDataTask {
        dataTask(with: request, completionHandler: completion)
    }

    public func downloadTaskWithURL(_ request: URLRequest, completion: @escaping DownloadTaskResult) -> URLSessionDownloadTask {
        downloadTask(with: request, completionHandler: completion)
    }

    public func uploadTaskWithURL(_ request: URLRequest,
                                  from payload: Data,
                                  completion: @escaping DataTaskResult) -> URLSessionUploadTask {
        uploadTask(with: request, from: payload, completionHandler: completion)
    }
}

/// Network session type
public protocol URLSessionable {
    /// Creates a data task honoring the whole `URLRequest` specification (HTTP method, headers, body and timeout)
    /// - Parameters:
    ///   - request: URL request specifications
    ///   - completion: Foundation's native data task response values
    /// - Returns: the assembled session data task. Remember invoking `resume()` on it to kick off the request
    func dataTaskWithURL(_ request: URLRequest, completion: @escaping DataTaskResult) -> URLSessionDataTask

    /// Creates a download task that stores the retrieved resource in a temporary file
    /// - Parameters:
    ///   - request: URL request specifications
    ///   - completion: Foundation's native download task response values
    /// - Returns: the assembled session download task. Remember invoking `resume()` on it to kick off the request
    func downloadTaskWithURL(_ request: URLRequest, completion: @escaping DownloadTaskResult) -> URLSessionDownloadTask

    /// Creates an upload task that sends the given payload as the request's body
    /// - Parameters:
    ///   - request: URL request specifications
    ///   - payload: raw bytes to be uploaded to the remote server
    ///   - completion: Foundation's native data task response values
    /// - Returns: the assembled session upload task. Remember invoking `resume()` on it to kick off the request
    func uploadTaskWithURL(_ request: URLRequest,
                           from payload: Data,
                           completion: @escaping DataTaskResult) -> URLSessionUploadTask
}

/// Network manager type
public protocol RequestableManager {
    /// Triggers a generic request in an asynchronous matter
    /// - Parameters:
    ///   - request: URL request specifications
    ///   - completion: Resulting completion closure from request
    func request(_ request: URLRequest, completion: @escaping NetworkResult)
}
