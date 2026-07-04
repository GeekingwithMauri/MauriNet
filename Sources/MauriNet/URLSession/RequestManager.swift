//
//  RequestManager.swift
//
//
//  Created by Mauricio Chirino on 05/12/20.
//

import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Wrapper object that handles network session
public struct RequestManager: RequestableManager {
    private let session: any URLSessionable

    /// Initializes the network session
    /// - Parameter session: network session through which connection will be stablished with remote server. Defaults to Foundation `URLSession.shared`
    public init(session: any URLSessionable = URLSession.shared) {
        self.session = session
    }

    /// Triggers a generic request in an asynchronous matter
    ///
    /// Example of usage:
    ///
    ///      let endpointRequest = URLRequest(url: URL(validURL: "github.com"))
    ///      let sessionManager = RequestManager()
    ///      sessionManager.request(endpointRequest) { result in
    ///          switch(result) in
    ///          case success(let response):
    ///          // do whatever you wish with NetworkResult resulting type
    ///          case failure(let errorType):
    ///          // handle error appropriately
    ///      }
    ///
    /// - Parameters:
    ///   - request: URL request specifications
    ///   - completion: Resulting completion closure from request
    public func request(_ request: URLRequest, completion: @escaping NetworkResult) {
        let asyncManager = AsyncRequestManager(session: session)

        Task {
            do {
                completion(.success(try await asyncManager.request(request)))
            } catch {
                completion(.failure(ResponseValidator.mapTransportFailure(error)))
            }
        }
    }
}
