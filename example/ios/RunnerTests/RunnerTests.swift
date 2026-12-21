import Flutter
import XCTest

@testable import bodyfit_sdk

class RunnerTests: XCTestCase {
  func testUnknownMethodIsNotImplemented() {
    let plugin = BodyfitSdkPlugin()
    let answered = expectation(description: "The plugin answers.")
    plugin.handle(FlutterMethodCall(methodName: "unknown", arguments: nil)) { result in
      XCTAssertTrue(result as AnyObject === FlutterMethodNotImplemented as AnyObject)
      answered.fulfill()
    }
    waitForExpectations(timeout: 1)
  }
}
