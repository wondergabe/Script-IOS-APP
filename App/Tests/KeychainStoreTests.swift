import XCTest
@testable import ScriptStudy

/// Runs against the simulator's real Keychain, under a test-only service name.
final class KeychainStoreTests: XCTestCase {
    var store: KeychainStore!

    override func setUpWithError() throws {
        store = KeychainStore(service: "test.\(UUID().uuidString)", account: "anthropic-api-key")
    }

    override func tearDownWithError() throws {
        try store.delete()
    }

    func testReadWithNothingSavedIsNil() throws {
        XCTAssertNil(try store.read())
    }

    func testSaveThenRead() throws {
        try store.save("sk-ant-first-value-0001")
        XCTAssertEqual(try store.read(), "sk-ant-first-value-0001")
    }

    func testSavingAgainReplaces() throws {
        try store.save("sk-ant-first-value-0001")
        try store.save("sk-ant-second-value-0002")
        XCTAssertEqual(try store.read(), "sk-ant-second-value-0002")
    }

    func testDeleteRemovesAndIsSafeToRepeat() throws {
        try store.save("sk-ant-first-value-0001")
        try store.delete()
        XCTAssertNil(try store.read())
        XCTAssertNoThrow(try store.delete())
    }

    func testStoresAreSeparateByService() throws {
        let other = KeychainStore(service: "test.\(UUID().uuidString)", account: "anthropic-api-key")
        defer { try? other.delete() }
        try store.save("sk-ant-first-value-0001")
        XCTAssertNil(try other.read())
    }
}
