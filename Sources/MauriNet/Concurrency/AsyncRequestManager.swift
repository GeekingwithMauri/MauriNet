//
//  AsyncRequestManager.swift
//
//
//  Created by Mauricio Chirino on 03/07/26.
//

import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Wrapper object that handles network sessions through Swift concurrency (async/await)
public struct AsyncRequestManager: AsyncRequestable {
    private let session: URLSessionable

    /// Initializes the network session
    /// - Parameter session: network session through which connection will be stablished with remote server. Defaults to Foundation `URLSession.shared`
    public init(session: URLSessionable = URLSession.shared) {
        self.session = session
    }

    /// Triggers a generic request, suspending until the remote server replies
    ///
    /// Example of usage:
    ///
    ///      let endpointRequest = URLRequest(url: URL(validURL: "https://github.com"))
    ///      let sessionManager = AsyncRequestManager()
    ///      let retrievedData = try await sessionManager.request(endpointRequest)
    ///
    /// - Parameter request: URL request specifications
    /// - Returns: raw bytes retrieved from the remote server
    /// - Throws: `NetworkError` describing what went wrong with the request
    public func request(_ request: URLRequest) async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            session.dataTaskWithURL(request) { data, response, error in
                continuation.resume(with: ResponseValidator.validate(data: data, response: response, error: error))
            }.resume()
        }
    }

    /// Triggers a generic request, decoding the remote server's reply into the inferred `Decodable` type
    ///
    /// Example of usage:
    ///
    ///      struct Event: Decodable { ... }
    ///
    ///      let endpointRequest = URLRequest(url: URL(validURL: "https://api.github.com/events"))
    ///      let sessionManager = AsyncRequestManager()
    ///      let events: [Event] = try await sessionManager.request(endpointRequest)
    ///
    /// - Parameters:
    ///   - request: URL request specifications
    ///   - decoder: decoding strategy for the reply. Defaults to a plain `JSONDecoder` instance
    /// - Returns: decoded object from the remote server's reply
    /// - Throws: `NetworkError` describing what went wrong with the request or `DecodingError` should the reply not match the expected type
    public func request<Model: Decodable>(_ request: URLRequest,
                                          decoder: JSONDecoder = JSONDecoder()) async throws -> Model {
        let retrievedData = try await self.request(request)

        return try decoder.decode(Model.self, from: retrievedData)
    }

    /// Downloads the resource at the given request, suspending until it's fully retrieved
    ///
    /// The downloaded file is moved out of `URLSession`'s ephemeral storage into the app's temporary
    /// directory, so it remains available after this method returns. Move it to a permanent location
    /// (or consume it) at your earliest convenience since the system may eventually purge temporary files.
    ///
    /// Example of usage:
    ///
    ///      let resourceRequest = URLRequest(url: URL(validURL: "https://example.com/resource.zip"))
    ///      let sessionManager = AsyncRequestManager()
    ///      let localFile = try await sessionManager.download(resourceRequest)
    ///
    /// - Parameter request: URL request specifications
    /// - Returns: local file `URL` where the downloaded resource was stored
    /// - Throws: `NetworkError` describing what went wrong with the request
    public func download(_ request: URLRequest) async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            session.downloadTaskWithURL(request) { location, response, error in
                let validation = ResponseValidator.validate(location: location, response: response, error: error)

                switch validation {
                case .success(let temporaryLocation):
                    // The temporary file only lives until this completion returns; relocate it so callers can use it
                    do {
                        continuation.resume(returning: try persistedCopy(of: temporaryLocation))
                    } catch {
                        continuation.resume(throwing: error)
                    }
                case .failure(let networkError):
                    continuation.resume(throwing: networkError)
                }
            }.resume()
        }
    }

    /// Uploads the given payload as the request's body, suspending until the remote server replies
    ///
    /// Example of usage:
    ///
    ///      var uploadRequest = URLRequest(url: URL(validURL: "https://example.com/avatar"))
    ///      uploadRequest.httpMethod = HTTPMethod.post.value
    ///      let sessionManager = AsyncRequestManager()
    ///      let serverReply = try await sessionManager.upload(uploadRequest, from: avatarData)
    ///
    /// - Parameters:
    ///   - request: URL request specifications. Make sure its `httpMethod` is set accordingly (i.e. `POST` or `PUT`)
    ///   - payload: raw bytes to be uploaded to the remote server
    /// - Returns: raw bytes from the remote server's reply
    /// - Throws: `NetworkError` describing what went wrong with the request
    public func upload(_ request: URLRequest, from payload: Data) async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            session.uploadTaskWithURL(request, from: payload) { data, response, error in
                continuation.resume(with: ResponseValidator.validate(data: data, response: response, error: error))
            }.resume()
        }
    }

    private func persistedCopy(of temporaryLocation: URL) throws -> URL {
        let fileManager = FileManager.default
        let enduringLocation = fileManager.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension(temporaryLocation.pathExtension)

        try fileManager.moveItem(at: temporaryLocation, to: enduringLocation)

        return enduringLocation
    }
}

// MARK: - CRUD conveniences

public extension AsyncRequestManager {
    /// **C**RUD convenience: triggers the given request as a `POST`, attaching the payload -if any- as its body
    ///
    /// Example of usage:
    ///
    ///      let sessionManager = AsyncRequestManager()
    ///      let newResource = URLRequest(url: URL(validURL: "https://example.com/posts"))
    ///      let serverReply = try await sessionManager.create(newResource, payload: encodedPost)
    ///
    /// - Parameters:
    ///   - request: URL request specifications. Its `httpMethod` will be overridden with `POST`
    ///   - payload: raw bytes to attach as the request's body. Defaults to `nil` (empty body)
    /// - Returns: raw bytes from the remote server's reply
    /// - Throws: `NetworkError` describing what went wrong with the request
    func create(_ request: URLRequest, payload: Data? = nil) async throws -> Data {
        try await self.request(assembled(from: request, method: .post, payload: payload))
    }

    /// C**R**UD convenience: triggers the given request as a `GET`
    ///
    /// Example of usage:
    ///
    ///      let sessionManager = AsyncRequestManager()
    ///      let existingResource = URLRequest(url: URL(validURL: "https://example.com/posts/1"))
    ///      let retrievedData = try await sessionManager.read(existingResource)
    ///
    /// - Parameter request: URL request specifications. Its `httpMethod` will be overridden with `GET`
    /// - Returns: raw bytes retrieved from the remote server
    /// - Throws: `NetworkError` describing what went wrong with the request
    func read(_ request: URLRequest) async throws -> Data {
        try await self.request(assembled(from: request, method: .get, payload: nil))
    }

    /// CR**U**D convenience: triggers the given request as either a `PUT` or a `PATCH`, attaching the payload -if any- as its body
    ///
    /// Example of usage:
    ///
    ///      let sessionManager = AsyncRequestManager()
    ///      let existingResource = URLRequest(url: URL(validURL: "https://example.com/posts/1"))
    ///      let serverReply = try await sessionManager.update(existingResource, payload: encodedPost)
    ///
    /// - Parameters:
    ///   - request: URL request specifications. Its `httpMethod` will be overridden with the given method
    ///   - payload: raw bytes to attach as the request's body. Defaults to `nil` (empty body)
    ///   - method: HTTP method for the update. Defaults to `.put`; pass `.patch` for partial updates
    /// - Returns: raw bytes from the remote server's reply
    /// - Throws: `NetworkError` describing what went wrong with the request
    func update(_ request: URLRequest, payload: Data? = nil, method: HTTPMethod = .put) async throws -> Data {
        try await self.request(assembled(from: request, method: method, payload: payload))
    }

    /// CRU**D** convenience: triggers the given request as a `DELETE`
    ///
    /// Example of usage:
    ///
    ///      let sessionManager = AsyncRequestManager()
    ///      let existingResource = URLRequest(url: URL(validURL: "https://example.com/posts/1"))
    ///      try await sessionManager.delete(existingResource)
    ///
    /// - Parameter request: URL request specifications. Its `httpMethod` will be overridden with `DELETE`
    /// - Returns: raw bytes from the remote server's reply, should it provide any
    /// - Throws: `NetworkError` describing what went wrong with the request
    @discardableResult
    func delete(_ request: URLRequest) async throws -> Data {
        try await self.request(assembled(from: request, method: .delete, payload: nil))
    }

    private func assembled(from request: URLRequest, method: HTTPMethod, payload: Data?) -> URLRequest {
        var crudRequest = request
        crudRequest.httpMethod = method.value

        if let payload = payload {
            crudRequest.httpBody = payload
        }

        return crudRequest
    }
}
