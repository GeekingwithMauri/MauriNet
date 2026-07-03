//
//  ResponseValidator.swift
//
//
//  Created by Mauricio Chirino on 03/07/26.
//

import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Internal helper that centralizes HTTP response validation for every flavor of request
/// (completion handler based, Combine and async/await), guaranteeing consistent error mapping
enum ResponseValidator {
    static let httpResponseCodeSuccessRange = (200..<300)

    /// Validates a raw data task response, mapping it into the library's `Result` type
    /// - Parameters:
    ///   - data: raw bytes retrieved from the remote server, if any
    ///   - response: HTTP response metadata, if any
    ///   - error: transport error surfaced by `URLSession`, if any
    /// - Returns: either the retrieved `Data` or the mapped `NetworkError`
    static func validate(data: Data?, response: URLResponse?, error: Error?) -> Result<Data, NetworkError> {
        switch validateResponse(response, error: error) {
        case .success(let httpResponse):
            guard let retrievedData = data else {
                debugPrint("Unable to parse data due to \(String(describing: error?.localizedDescription))")
                return .failure(.forbiddenResource)
            }

            if httpResponseCodeSuccessRange.contains(httpResponse.statusCode) {
                return .success(retrievedData)
            } else {
                return .failure(NetworkError.buildError(from: httpResponse.statusCode))
            }
        case .failure(let networkError):
            return .failure(networkError)
        }
    }

    /// Validates a raw download task response, mapping it into the library's `Result` type
    /// - Parameters:
    ///   - location: temporary file location where `URLSession` stored the downloaded resource, if any
    ///   - response: HTTP response metadata, if any
    ///   - error: transport error surfaced by `URLSession`, if any
    /// - Returns: either the temporary file `URL` or the mapped `NetworkError`
    static func validate(location: URL?, response: URLResponse?, error: Error?) -> Result<URL, NetworkError> {
        switch validateResponse(response, error: error) {
        case .success(let httpResponse):
            // Unlike data tasks, an HTTP error here never yields a usable file: map the status code first
            guard httpResponseCodeSuccessRange.contains(httpResponse.statusCode) else {
                return .failure(NetworkError.buildError(from: httpResponse.statusCode))
            }

            guard let retrievedLocation = location else {
                debugPrint("Unable to retrieve file due to \(String(describing: error?.localizedDescription))")
                return .failure(.forbiddenResource)
            }

            return .success(retrievedLocation)
        case .failure(let networkError):
            return .failure(networkError)
        }
    }

    private static func validateResponse(_ response: URLResponse?, error: Error?) -> Result<HTTPURLResponse, NetworkError> {
        guard let httpResponse = response as? HTTPURLResponse else {
            debugPrint("Unable to parse response due to \(String(describing: error?.localizedDescription))")
            return .failure(.malformedRequest)
        }

        return .success(httpResponse)
    }
}
