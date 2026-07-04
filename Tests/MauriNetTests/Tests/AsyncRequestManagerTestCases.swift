//
//  AsyncRequestManagerTestCases.swift
//
//
//  Created by Mauricio Chirino on 03/07/26.
//

import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import MauriNet

final class AsyncRequestManagerTestCases: XCTestCase {
    var asyncRequestManager: AsyncRequestManager!
    var configurableSession: ConfigurableSessionMock!
    var dummyURLRequest: URLRequest!

    override func setUp() {
        super.setUp()
        configurableSession = ConfigurableSessionMock()
        asyncRequestManager = AsyncRequestManager(session: configurableSession)
        dummyURLRequest = URLRequest(url: URL(validURL: "https://loremIpsum.com"))
    }

    override func tearDown() {
        super.tearDown()
        asyncRequestManager = nil
        configurableSession = nil
        dummyURLRequest = nil
    }

    // MARK: Vanilla request

    func testAsyncRequestSuccessfulConsumption() async throws {
        // Given
        let expectedData = try XCTUnwrap("expectedData".data(using: .utf8))
        configurableSession.stubbedData = expectedData

        // When
        let retrievedData = try await asyncRequestManager.request(dummyURLRequest)

        // Then
        XCTAssertEqual(retrievedData, expectedData)
    }

    func testAsyncRequestFailureWithoutHTTPResponse() async {
        // Given
        configurableSession.repliesWithHTTPResponse = false

        // When / Then
        await assertThrowsNetworkError(.malformedRequest) {
            _ = try await self.asyncRequestManager.request(self.dummyURLRequest)
        }
    }

    func testAsyncRequestMapsHTTPErrorCodes() async {
        // Given
        configurableSession.stubbedStatusCode = 404

        // When / Then
        await assertThrowsNetworkError(.notFound) {
            _ = try await self.asyncRequestManager.request(self.dummyURLRequest)
        }
    }

    // MARK: Transport failure mapping

    func testAsyncRequestMapsCancellation() async {
        // Given
        configurableSession.stubbedTransportError = URLError(.cancelled)

        // When / Then
        await assertThrowsNetworkError(.cancelled) {
            _ = try await self.asyncRequestManager.request(self.dummyURLRequest)
        }
    }

    func testAsyncRequestMapsSwiftConcurrencyCancellation() async {
        // Given
        configurableSession.stubbedTransportError = CancellationError()

        // When / Then
        await assertThrowsNetworkError(.cancelled) {
            _ = try await self.asyncRequestManager.request(self.dummyURLRequest)
        }
    }

    func testAsyncRequestMapsTimeouts() async {
        // Given
        configurableSession.stubbedTransportError = URLError(.timedOut)

        // When / Then
        await assertThrowsNetworkError(.timeout) {
            _ = try await self.asyncRequestManager.request(self.dummyURLRequest)
        }
    }

    func testAsyncRequestMapsUnhandledTransportFailures() async {
        // Given
        configurableSession.stubbedTransportError = URLError(.notConnectedToInternet)

        // When / Then
        await assertThrowsNetworkError(.unknown) {
            _ = try await self.asyncRequestManager.request(self.dummyURLRequest)
        }
    }

    // MARK: Decodable request

    func testAsyncDecodableRequestSuccessfulConsumption() async throws {
        // Given
        configurableSession.stubbedData = try XCTUnwrap(#"{ "message": "hello world" }"#.data(using: .utf8))

        // When
        let decodedReply: DummyDecodable = try await asyncRequestManager.request(dummyURLRequest)

        // Then
        XCTAssertEqual(decodedReply, DummyDecodable(message: "hello world"))
    }

    func testAsyncDecodableRequestFailureOnCorruptedReply() async throws {
        // Given
        configurableSession.stubbedData = try XCTUnwrap("notAValidJSON".data(using: .utf8))

        // When
        do {
            let _: DummyDecodable = try await asyncRequestManager.request(dummyURLRequest)
            XCTFail("A corrupted reply shouldn't decode successfully")
        } catch {
            // Then
            XCTAssertTrue(error is DecodingError)
        }
    }

    // MARK: CRUD conveniences

    func testCreatePerformsPOSTAttachingPayload() async throws {
        // Given
        let payload = try XCTUnwrap("newResource".data(using: .utf8))

        // When
        _ = try await asyncRequestManager.create(dummyURLRequest, payload: payload)

        // Then
        XCTAssertEqual(configurableSession.lastRequest?.httpMethod, "POST")
        XCTAssertEqual(configurableSession.lastRequest?.httpBody, payload)
    }

    func testReadPerformsGET() async throws {
        // When
        _ = try await asyncRequestManager.read(dummyURLRequest)

        // Then
        XCTAssertEqual(configurableSession.lastRequest?.httpMethod, "GET")
        XCTAssertNil(configurableSession.lastRequest?.httpBody)
    }

    func testUpdatePerformsPUTByDefault() async throws {
        // Given
        let payload = try XCTUnwrap("amendedResource".data(using: .utf8))

        // When
        _ = try await asyncRequestManager.update(dummyURLRequest, payload: payload)

        // Then
        XCTAssertEqual(configurableSession.lastRequest?.httpMethod, "PUT")
        XCTAssertEqual(configurableSession.lastRequest?.httpBody, payload)
    }

    func testUpdateSupportsPATCH() async throws {
        // When
        _ = try await asyncRequestManager.update(dummyURLRequest, method: .patch)

        // Then
        XCTAssertEqual(configurableSession.lastRequest?.httpMethod, "PATCH")
    }

    func testDeletePerformsDELETE() async throws {
        // When
        try await asyncRequestManager.delete(dummyURLRequest)

        // Then
        XCTAssertEqual(configurableSession.lastRequest?.httpMethod, "DELETE")
    }

    func testCRUDConveniencesPropagateFailures() async {
        // Given
        configurableSession.stubbedStatusCode = 500

        // When / Then
        await assertThrowsNetworkError(.serverDown) {
            _ = try await self.asyncRequestManager.read(self.dummyURLRequest)
        }
    }

    // MARK: Upload

    func testUploadSuccessfulConsumption() async throws {
        // Given
        let payload = try XCTUnwrap("avatarBytes".data(using: .utf8))
        let serverReply = try XCTUnwrap("uploadAccepted".data(using: .utf8))
        configurableSession.stubbedData = serverReply

        // When
        let retrievedReply = try await asyncRequestManager.upload(dummyURLRequest, from: payload)

        // Then
        XCTAssertEqual(retrievedReply, serverReply)
        XCTAssertEqual(configurableSession.lastUploadedPayload, payload)
    }

    func testUploadFailureMapsHTTPErrorCodes() async {
        // Given
        configurableSession.stubbedStatusCode = 413

        // When / Then
        await assertThrowsNetworkError(.payloadTooLarge) {
            _ = try await self.asyncRequestManager.upload(self.dummyURLRequest, from: Data())
        }
    }

    // MARK: Download

    func testDownloadSuccessfulConsumptionPersistsFile() async throws {
        // Given
        let expectedContent = "downloadedContent"
        let temporaryDownload = try givenTemporaryFile(content: expectedContent)
        configurableSession.stubbedDownloadLocation = temporaryDownload

        // When
        let persistedFile = try await asyncRequestManager.download(dummyURLRequest)
        purgeAfterTest(persistedFile)

        // Then
        XCTAssertNotEqual(persistedFile, temporaryDownload)
        XCTAssertEqual(try String(contentsOf: persistedFile, encoding: .utf8), expectedContent)
    }

    func testDownloadPersistsIntoProvidedDirectory() async throws {
        // Given
        let temporaryDownload = try givenTemporaryFile(content: "downloadedContent")
        configurableSession.stubbedDownloadLocation = temporaryDownload
        let customDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("MauriNetCustomDownloads-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: customDirectory, withIntermediateDirectories: true)
        purgeAfterTest(customDirectory)

        // When
        let persistedFile = try await asyncRequestManager.download(dummyURLRequest, into: customDirectory)

        // Then
        XCTAssertEqual(persistedFile.deletingLastPathComponent().standardizedFileURL.path,
                       customDirectory.standardizedFileURL.path)
    }

    func testDownloadFailureWithoutHTTPResponse() async {
        // Given
        configurableSession.repliesWithHTTPResponse = false

        // When / Then
        await assertThrowsNetworkError(.malformedRequest) {
            _ = try await self.asyncRequestManager.download(self.dummyURLRequest)
        }
    }

    func testDownloadFailureMapsHTTPErrorCodes() async {
        // Given
        configurableSession.stubbedStatusCode = 401

        // When / Then
        await assertThrowsNetworkError(.unauthorized) {
            _ = try await self.asyncRequestManager.download(self.dummyURLRequest)
        }
    }
}

private extension AsyncRequestManagerTestCases {
    func givenTemporaryFile(content: String) throws -> URL {
        let temporaryFile = FileManager.default.temporaryDirectory
            .appendingPathComponent("MauriNetTestDownload-\(UUID().uuidString)")
            .appendingPathExtension("txt")
        try content.write(to: temporaryFile, atomically: true, encoding: .utf8)
        purgeAfterTest(temporaryFile)

        return temporaryFile
    }

    /// Guarantees the given file is wiped once the current test finishes, regardless of its outcome
    func purgeAfterTest(_ file: URL) {
        addTeardownBlock {
            try? FileManager.default.removeItem(at: file)
        }
    }

    func assertThrowsNetworkError(_ expectedError: NetworkError,
                                  during operation: () async throws -> Void,
                                  file: StaticString = #filePath,
                                  line: UInt = #line) async {
        do {
            try await operation()
            XCTFail("Operation should've thrown \(expectedError)", file: file, line: line)
        } catch let thrownError as NetworkError {
            XCTAssertEqual(thrownError, expectedError, file: file, line: line)
        } catch {
            XCTFail("Unexpected error type thrown: \(error)", file: file, line: line)
        }
    }
}
