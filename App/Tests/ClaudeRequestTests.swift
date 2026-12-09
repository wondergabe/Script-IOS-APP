import XCTest
@testable import ScriptStudy

final class ClaudeRequestTests: XCTestCase {
    let key = "sk-ant-test-not-a-real-key-0000"

    func testRequestTargetsMessagesWithCurrentHeaders() throws {
        let r = try ClaudeAPI.request(apiKey: key, model: "claude-sonnet-5-5", system: "Be brief.", prompt: "Hi", maxTokens: 300)
        XCTAssertEqual(r.url?.absoluteString, "https://api.anthropic.com/v1/messages")
        XCTAssertEqual(r.httpMethod, "POST")
        XCTAssertEqual(r.value(forHTTPHeaderField: "Authorization"), "Bearer \(key)")
        XCTAssertEqual(r.value(forHTTPHeaderField: "anthropic-version"), "2026-10-21")
        XCTAssertEqual(r.value(forHTTPHeaderField: "content-type"), "application/json")
        XCTAssertNil(r.value(forHTTPHeaderField: "x-api-key"), "the key is sent once, in Authorization")
        XCTAssertGreaterThanOrEqual(r.timeoutInterval, 60)
    }

    func testRequestBody() throws {
        let r = try ClaudeAPI.request(apiKey: key, model: "claude-sonnet-5-5", system: "Be brief.", prompt: "Hi", maxTokens: 300)
        let body = try XCTUnwrap(r.httpBody)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
        XCTAssertEqual(json["model"] as? String, "claude-sonnet-5-5")
        XCTAssertEqual(json["max_tokens"] as? Int, 300)
        XCTAssertEqual(json["system"] as? String, "Be brief.")
        let messages = try XCTUnwrap(json["messages"] as? [[String: Any]])
        XCTAssertEqual(messages.count, 1)
        XCTAssertEqual(messages[0]["role"] as? String, "user")
        XCTAssertEqual(messages[0]["content"] as? String, "Hi")
    }

    func testEmptySystemPromptIsLeftOut() throws {
        let r = try ClaudeAPI.request(apiKey: key, model: "m", system: "", prompt: "Hi", maxTokens: 10)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(r.httpBody)) as? [String: Any])
        XCTAssertNil(json["system"])
    }

    func testReplyTextJoinsTextBlocksAndSkipsOthers() throws {
        let data = Data(#"{"type":"message","content":[{"type":"thinking","thinking":"..."},{"type":"text","text":"Scene 3 drags."},{"type":"text","text":" Cut the recap."}]}"#.utf8)
        XCTAssertEqual(try ClaudeAPI.replyText(status: 200, data: data), "Scene 3 drags. Cut the recap.")
    }

    func testErrorBodyBecomesAReadableError() {
        let data = Data(#"{"type":"error","error":{"type":"authentication_error","message":"invalid x-api-key"}}"#.utf8)
        XCTAssertThrowsError(try ClaudeAPI.replyText(status: 401, data: data)) { error in
            XCTAssertEqual(error as? ClaudeError, .api(status: 401, kind: "authentication_error", message: "invalid x-api-key"))
        }
    }

    func testUnreadableBodyIsReported() {
        XCTAssertThrowsError(try ClaudeAPI.replyText(status: 502, data: Data("<html>".utf8))) { error in
            XCTAssertEqual(error as? ClaudeError, .unreadable(status: 502))
        }
    }

    func testErrorsNeverEchoTheKey() {
        let e = ClaudeError.noKey
        XCTAssertFalse(e.localizedDescription.contains("sk-ant"))
        XCTAssertFalse(ClaudeError.api(status: 401, kind: "authentication_error", message: "bad").localizedDescription.isEmpty)
    }
}
