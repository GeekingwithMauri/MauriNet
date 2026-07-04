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

    /// Validates the HTTP metadata attached to a network reply
    /// - Parameter response: response metadata coming from the network session
    /// - Throws: `NetworkError.malformedRequest` for non-HTTP replies or the mapped
    /// `NetworkError` when the reply's status code falls outside the success range
    static func validate(_ response: URLResponse) throws {
        guard let httpResponse = response as? HTTPURLResponse else {
            debugPrint("Unable to parse non-HTTP response: \(response)")
            throw NetworkError.malformedRequest
        }

        guard httpResponseCodeSuccessRange.contains(httpResponse.statusCode) else {
            throw NetworkError.buildError(from: httpResponse.statusCode)
        }
    }

    /// Maps transport-layer failures into the library's `NetworkError` domain
    /// - Parameter error: error thrown by the underlying network session
    /// - Returns: matching `NetworkError`. Already-mapped errors pass through untouched;
    /// cancellations and timeouts keep their specific case and anything else falls back to `.unknown`
    static func mapTransportFailure(_ error: Error) -> NetworkError {
        switch error {
        case let alreadyMapped as NetworkError:
            return alreadyMapped
        case is CancellationError:
            return .cancelled
        case let urlError as URLError where urlError.code == .cancelled:
            return .cancelled
        case let urlError as URLError where urlError.code == .timedOut:
            return .timeout
        default:
            debugPrint("Unhandled transport failure: \(error.localizedDescription)")
            return .unknown
        }
    }
}
