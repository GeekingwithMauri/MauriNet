//
//  HTTPMethodTestCases.swift
//
//
//  Created by Mauricio Chirino on 03/07/26.
//

import XCTest
@testable import MauriNet

final class HTTPMethodTestCases: XCTestCase {
    func testUppercasedRepresentations() {
        XCTAssertEqual(HTTPMethod.get.value, "GET")
        XCTAssertEqual(HTTPMethod.post.value, "POST")
        XCTAssertEqual(HTTPMethod.put.value, "PUT")
        XCTAssertEqual(HTTPMethod.patch.value, "PATCH")
        XCTAssertEqual(HTTPMethod.delete.value, "DELETE")
    }
}
