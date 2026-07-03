//
//  URLFailingSessionMock.swift
//
//
//  Created by Mauricio Chirino on 29/11/20.
//

import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import MauriNet

/// URL session mocking implementation during testing.
/// [Source](https://masilotti.com/testing-nsurlsession-input/)
struct URLFailingSessionMock: URLSessionable {
    func dataTaskWithURL(_ request: URLRequest, completion: @escaping DataTaskResult) -> URLSessionDataTask {
        return URLSessionDataTaskMock {
            completion(nil, nil, nil)
        }
    }

    func downloadTaskWithURL(_ request: URLRequest, completion: @escaping DownloadTaskResult) -> URLSessionDownloadTask {
        return URLSessionDownloadTaskMock {
            completion(nil, nil, nil)
        }
    }

    func uploadTaskWithURL(_ request: URLRequest,
                           from payload: Data,
                           completion: @escaping DataTaskResult) -> URLSessionUploadTask {
        return URLSessionUploadTaskMock {
            completion(nil, nil, nil)
        }
    }
}

struct URLSuccessSessionMock: URLSessionable {
    func dataTaskWithURL(_ request: URLRequest, completion: @escaping DataTaskResult) -> URLSessionDataTask {
        return URLSessionDataTaskMock {
            let dummyData = "dummyData".data(using: .utf8)!
            let response = HTTPURLResponse(url: request.url!,
                                           statusCode: 200,
                                           httpVersion: nil,
                                           headerFields: nil)

            completion(dummyData, response, nil)
        }
    }

    func downloadTaskWithURL(_ request: URLRequest, completion: @escaping DownloadTaskResult) -> URLSessionDownloadTask {
        return URLSessionDownloadTaskMock {
            let response = HTTPURLResponse(url: request.url!,
                                           statusCode: 200,
                                           httpVersion: nil,
                                           headerFields: nil)

            completion(FileManager.default.temporaryDirectory, response, nil)
        }
    }

    func uploadTaskWithURL(_ request: URLRequest,
                           from payload: Data,
                           completion: @escaping DataTaskResult) -> URLSessionUploadTask {
        return URLSessionUploadTaskMock {
            let response = HTTPURLResponse(url: request.url!,
                                           statusCode: 200,
                                           httpVersion: nil,
                                           headerFields: nil)

            completion(payload, response, nil)
        }
    }
}

/// Fully configurable session mock: stubs replies per task flavor and records
/// the last request/payload that went through it for later assertion
final class ConfigurableSessionMock: URLSessionable {
    /// Data returned on data/upload task completions. Defaults to a non empty dummy
    var stubbedData: Data? = "dummyData".data(using: .utf8)

    /// HTTP status code stamped on the stubbed response. Defaults to `200`
    var stubbedStatusCode: Int = 200

    /// When `false`, completions reply with a `nil` response (as in transport failures). Defaults to `true`
    var repliesWithHTTPResponse = true

    /// Temporary file location returned on download task completions. Defaults to `nil`
    var stubbedDownloadLocation: URL?

    /// Last request that went through any of the session's tasks
    private(set) var lastRequest: URLRequest?

    /// Last payload that went through the session's upload task
    private(set) var lastUploadedPayload: Data?

    func dataTaskWithURL(_ request: URLRequest, completion: @escaping DataTaskResult) -> URLSessionDataTask {
        lastRequest = request

        return URLSessionDataTaskMock { [weak self] in
            guard let self = self else { return }
            completion(self.stubbedData, self.assembleResponse(for: request), nil)
        }
    }

    func downloadTaskWithURL(_ request: URLRequest, completion: @escaping DownloadTaskResult) -> URLSessionDownloadTask {
        lastRequest = request

        return URLSessionDownloadTaskMock { [weak self] in
            guard let self = self else { return }
            completion(self.stubbedDownloadLocation, self.assembleResponse(for: request), nil)
        }
    }

    func uploadTaskWithURL(_ request: URLRequest,
                           from payload: Data,
                           completion: @escaping DataTaskResult) -> URLSessionUploadTask {
        lastRequest = request
        lastUploadedPayload = payload

        return URLSessionUploadTaskMock { [weak self] in
            guard let self = self else { return }
            completion(self.stubbedData, self.assembleResponse(for: request), nil)
        }
    }

    private func assembleResponse(for request: URLRequest) -> URLResponse? {
        guard repliesWithHTTPResponse else {
            return nil
        }

        return HTTPURLResponse(url: request.url!,
                               statusCode: stubbedStatusCode,
                               httpVersion: nil,
                               headerFields: nil)
    }
}
