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
    private let session: any URLSessionable

    /// Initializes the network session
    /// - Parameter session: network session through which connection will be stablished with remote server. Defaults to Foundation `URLSession.shared`
    public init(session: any URLSessionable = URLSession.shared) {
        self.session = session
    }

    /// Triggers a generic request, suspending until the remote server replies
    ///
    /// Cancelling the surrounding `Task` cancels the underlying network request as well,
    /// surfacing as a thrown `NetworkError.cancelled`.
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
        do {
            let (retrievedData, response) = try await session.retrieveData(for: request)
            try ResponseValidator.validate(response)

            return retrievedData
        } catch {
            throw ResponseValidator.mapTransportFailure(error)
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
    /// The downloaded file is moved out of `URLSession`'s ephemeral storage into the given directory
    /// (under a unique name preserving the original extension), so it remains available after this
    /// method returns. When targeting the temporary directory, move the file to a permanent location
    /// (or consume it) at your earliest convenience since the system may eventually purge it.
    ///
    /// Cancelling the surrounding `Task` cancels the underlying download as well,
    /// surfacing as a thrown `NetworkError.cancelled`.
    ///
    /// Example of usage:
    ///
    ///      let resourceRequest = URLRequest(url: URL(validURL: "https://example.com/resource.zip"))
    ///      let downloadsFolder = URL.documentsDirectory.appending(path: "Downloads")
    ///      let sessionManager = AsyncRequestManager()
    ///      let localFile = try await sessionManager.download(resourceRequest, into: downloadsFolder)
    ///
    /// - Parameters:
    ///   - request: URL request specifications
    ///   - directory: local directory where the downloaded resource will be stored. It must already exist
    /// - Returns: local file `URL` where the downloaded resource was stored
    /// - Throws: `NetworkError` describing what went wrong with the request
    public func download(_ request: URLRequest, into directory: URL) async throws -> URL {
        do {
            let (temporaryLocation, response) = try await session.downloadFile(for: request)
            try ResponseValidator.validate(response)

            // The temporary file only lives until the session reclaims it; relocate it so callers can use it
            return try persistedCopy(of: temporaryLocation, into: directory)
        } catch {
            throw ResponseValidator.mapTransportFailure(error)
        }
    }

    /// Uploads the given payload as the request's body, suspending until the remote server replies
    ///
    /// Cancelling the surrounding `Task` cancels the underlying upload as well,
    /// surfacing as a thrown `NetworkError.cancelled`.
    ///
    /// Example of usage:
    ///
    ///      var uploadRequest = URLRequest(url: URL(validURL: "https://example.com/avatar"))
    ///      uploadRequest.httpMethod = HTTPMethod.post.value
    ///
    ///      // the data to be uploaded
    ///      let avatarData: Data = try Data(contentsOf: avatarFileURL)
    ///
    ///      let sessionManager = AsyncRequestManager()
    ///      let serverReply = try await sessionManager.upload(uploadRequest, from: avatarData)
    ///
    /// - Parameters:
    ///   - request: URL request specifications. Make sure its `httpMethod` is set accordingly (i.e. `POST` or `PUT`)
    ///   - payload: raw bytes to be uploaded to the remote server
    /// - Returns: raw bytes from the remote server's reply
    /// - Throws: `NetworkError` describing what went wrong with the request
    public func upload(_ request: URLRequest, from payload: Data) async throws -> Data {
        do {
            let (serverReply, response) = try await session.upload(payload, for: request)
            try ResponseValidator.validate(response)

            return serverReply
        } catch {
            throw ResponseValidator.mapTransportFailure(error)
        }
    }

    private func persistedCopy(of temporaryLocation: URL, into directory: URL) throws -> URL {
        let enduringLocation = directory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension(temporaryLocation.pathExtension)

        try FileManager.default.moveItem(at: temporaryLocation, to: enduringLocation)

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
