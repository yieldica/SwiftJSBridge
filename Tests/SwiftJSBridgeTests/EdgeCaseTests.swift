import JavaScriptCore
@testable import SwiftJSBridge
import XCTest

final class EdgeCaseTests: XCTestCase {
    var context: JSContext!

    override func setUp() {
        super.setUp()
        context = JSContext()!
        context.exceptionHandler = { _, exception in
            if let exception {
                print("JS Exception: \(exception)")
            }
        }
        _ = context.injector
    }

    override func tearDown() {
        context = nil
        super.tearDown()
    }

    // MARK: - String Edge Cases

    func testSpecialCharactersInString() {
        var result: String?
        context.injector.inject(path: "test.special") { (s: String) in
            result = s
        }
        context.evaluateScript(#"test.special("hello \"world\" \n\ttab")"#)
        XCTAssertNotNil(result)
        XCTAssertTrue(result!.contains("world"))
    }

    func testUnicodeString() {
        var result: String?
        context.injector.inject(path: "test.unicode") { (s: String) in
            result = s
        }
        context.evaluateScript("test.unicode('你好世界 🌍 émojis')")
        XCTAssertEqual(result, "你好世界 🌍 émojis")
    }

    func testEmptyString() {
        var result: String?
        context.injector.inject(path: "test.empty") { (s: String) in
            result = s
        }
        context.evaluateScript("test.empty('')")
        XCTAssertEqual(result, "")
    }

    // MARK: - Numeric Edge Cases

    func testLargeInteger() {
        var result: Int?
        context.injector.inject(path: "test.bigint") { (n: Int) in
            result = n
        }
        context.evaluateScript("test.bigint(9007199254740991)") // Number.MAX_SAFE_INTEGER
        XCTAssertEqual(result, 9007199254740991)
    }

    func testNegativeNumber() {
        var result: Double?
        context.injector.inject(path: "test.neg") { (n: Double) in
            result = n
        }
        context.evaluateScript("test.neg(-3.14)")
        XCTAssertEqual(result!, -3.14, accuracy: 0.001)
    }

    func testBooleanParam() {
        var result: Bool?
        context.injector.inject(path: "test.flag") { (b: Bool) in
            result = b
        }
        context.evaluateScript("test.flag(true)")
        XCTAssertEqual(result, true)

        context.evaluateScript("test.flag(false)")
        XCTAssertEqual(result, false)
    }

    // MARK: - Complex Type Parameters

    func testArrayParam() {
        var result: [Int]?
        context.injector.inject(path: "test.arr") { (arr: [Int]) in
            result = arr
        }
        context.evaluateScript("test.arr([1, 2, 3])")
        XCTAssertEqual(result, [1, 2, 3])
    }

    func testNestedStruct() {
        struct Inner: Codable { var value: String }
        struct Outer: Codable { var inner: Inner; var name: String }

        var result: Outer?
        context.injector.inject(path: "test.nested") { (o: Outer) in
            result = o
        }
        context.evaluateScript("test.nested({inner: {value: 'deep'}, name: 'top'})")
        XCTAssertEqual(result?.inner.value, "deep")
        XCTAssertEqual(result?.name, "top")
    }

    func testDictionaryParam() {
        var result: [String: String]?
        context.injector.inject(path: "test.dict") { (d: [String: String]) in
            result = d
        }
        context.evaluateScript("test.dict({a: 'x', b: 'y'})")
        XCTAssertEqual(result?["a"], "x")
        XCTAssertEqual(result?["b"], "y")
    }

    // MARK: - Callback Edge Cases

    func testCallbackInvokedMultipleTimes() {
        context.injector.inject(path: "test.multi_cb") { (cb: JSCoreCallback) in
            cb.invoke(1)
            cb.invoke(2)
            cb.invoke(3)
        }
        context.evaluateScript("""
        var multiResults = [];
        test.multi_cb(function(v) { multiResults.push(v); });
        """)
        let count = context.evaluateScript("multiResults.length")!.toInt32()
        XCTAssertEqual(count, 3)
        XCTAssertEqual(context.evaluateScript("multiResults[0]")!.toInt32(), 1)
        XCTAssertEqual(context.evaluateScript("multiResults[2]")!.toInt32(), 3)
    }

    func testCallbackWithNoArgs() {
        context.injector.inject(path: "test.notify") { (cb: JSCoreCallback) in
            cb.invoke()
        }
        context.evaluateScript("""
        var notified = false;
        test.notify(function() { notified = true; });
        """)
        XCTAssertTrue(context.evaluateScript("notified")!.toBool())
    }

    func testCallbackWithEncodableStruct() {
        struct User: Codable {
            var name: String
            var age: Int
        }

        context.injector.inject(path: "test.user") { (cb: JSCoreCallback) in
            cb.invoke(User(name: "Alice", age: 30))
        }
        context.evaluateScript("""
        var userName = null, userAge = null;
        test.user(function(u) { userName = u.name; userAge = u.age; });
        """)
        XCTAssertEqual(context.evaluateScript("userName")!.toString(), "Alice")
        XCTAssertEqual(context.evaluateScript("userAge")!.toInt32(), 30)
    }

    // MARK: - Plugin Overwrite

    func testPluginOverwrite() {
        var version = 0
        context.injector.inject(path: "test.ver") {
            version = 1
        }
        context.evaluateScript("test.ver()")
        XCTAssertEqual(version, 1)

        // Overwrite with new handler
        context.injector.inject(path: "test.ver") {
            version = 2
        }
        context.evaluateScript("test.ver()")
        XCTAssertEqual(version, 2)
    }

    func testRemoveNonexistentPlugin() {
        // Should not crash
        context.injector.removePlugin(forPath: "nonexistent.path")
    }

    // MARK: - Variable Edge Cases

    func testVariableOverwrite() throws {
        try context.injector.inject(variable: "old", name: "tw.val")
        XCTAssertEqual(context.evaluateScript("tw.val")!.toString(), "old")

        try context.injector.inject(variable: "new", name: "tw.val")
        XCTAssertEqual(context.evaluateScript("tw.val")!.toString(), "new")
    }

    func testVariableWithComplexType() throws {
        struct Config: Codable {
            var debug: Bool
            var items: [String]
        }
        try context.injector.inject(variable: Config(debug: true, items: ["a", "b"]), name: "app.config")
        XCTAssertTrue(context.evaluateScript("app.config.debug")!.toBool())
        XCTAssertEqual(context.evaluateScript("app.config.items.length")!.toInt32(), 2)
        XCTAssertEqual(context.evaluateScript("app.config.items[0]")!.toString(), "a")
    }

    func testVariableSingleLevel() throws {
        try context.injector.inject(variable: 99, name: "singleVar")
        XCTAssertEqual(context.evaluateScript("singleVar")!.toInt32(), 99)
    }

    // MARK: - Multiple JSContext Isolation

    func testMultipleContextsIsolated() {
        let ctx1 = JSContext()!
        let ctx2 = JSContext()!
        _ = ctx1.injector
        _ = ctx2.injector

        var ctx1Called = false
        var ctx2Called = false

        ctx1.injector.inject(path: "test.isolated") {
            ctx1Called = true
        }
        ctx2.injector.inject(path: "test.isolated") {
            ctx2Called = true
        }

        ctx1.evaluateScript("test.isolated()")
        XCTAssertTrue(ctx1Called)
        XCTAssertFalse(ctx2Called)

        ctx2.evaluateScript("test.isolated()")
        XCTAssertTrue(ctx2Called)
    }

    // MARK: - Timer Edge Cases

    func testClearTimeoutBeforeFire() {
        let expectation = expectation(description: "timeout cleared")

        context.evaluateScript("""
        var fired = false;
        var id = setTimeout(function() { fired = true; }, 100);
        clearTimeout(id);
        """)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            let result = self.context.evaluateScript("fired")!
            XCTAssertFalse(result.toBool())
            expectation.fulfill()
        }
        waitForExpectations(timeout: 2)
    }

    func testNestedSetTimeout() {
        let expectation = expectation(description: "nested timeout")

        context.evaluateScript("""
        var nestedResult = 0;
        setTimeout(function() {
            nestedResult = 1;
            setTimeout(function() {
                nestedResult = 2;
            }, 50);
        }, 50);
        """)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            let result = self.context.evaluateScript("nestedResult")!.toInt32()
            XCTAssertEqual(result, 2)
            expectation.fulfill()
        }
        waitForExpectations(timeout: 2)
    }

    // MARK: - Promise Edge Cases

    func testPromiseWithComplexReturn() {
        let expectation = expectation(description: "complex promise")

        struct Result: Codable {
            var items: [String]
            var count: Int
        }

        context.injector.inject(path: "test.complex", plugin: { () async throws -> Result in
            return Result(items: ["a", "b"], count: 2)
        })

        context.evaluateScript("""
        var complexResult = null;
        test.complex().then(function(v) { complexResult = v; });
        """)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            let count = self.context.evaluateScript("complexResult.count")!.toInt32()
            let firstItem = self.context.evaluateScript("complexResult.items[0]")!.toString()
            XCTAssertEqual(count, 2)
            XCTAssertEqual(firstItem, "a")
            expectation.fulfill()
        }
        waitForExpectations(timeout: 2)
    }

    func testMultipleConcurrentPromises() {
        let expectation = expectation(description: "concurrent promises")

        context.injector.inject(path: "test.slow1", plugin: { () async throws -> String in
            try await Task.sleep(nanoseconds: 100_000_000) // 100ms
            return "result1"
        })
        context.injector.inject(path: "test.slow2", plugin: { () async throws -> String in
            try await Task.sleep(nanoseconds: 50_000_000) // 50ms
            return "result2"
        })

        context.evaluateScript("""
        var r1 = null, r2 = null;
        test.slow1().then(function(v) { r1 = v; });
        test.slow2().then(function(v) { r2 = v; });
        """)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            XCTAssertEqual(self.context.evaluateScript("r1")!.toString(), "result1")
            XCTAssertEqual(self.context.evaluateScript("r2")!.toString(), "result2")
            expectation.fulfill()
        }
        waitForExpectations(timeout: 2)
    }

    func testPromiseWithTwoParams() {
        let expectation = expectation(description: "2-param promise")

        context.injector.inject(path: "test.concat", plugin: { (a: String, b: String) async throws -> String in
            return a + b
        })

        context.evaluateScript("""
        var concatResult = null;
        test.concat("hello", " world").then(function(v) { concatResult = v; });
        """)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            XCTAssertEqual(self.context.evaluateScript("concatResult")!.toString(), "hello world")
            expectation.fulfill()
        }
        waitForExpectations(timeout: 2)
    }

    // MARK: - Script Promise (explicit `script:` label)

    func testScriptPromise() {
        let expectation = expectation(description: "script promise")

        context.injector.inject(path: "test.scriptP", script: { () async throws -> String in
            return "'dynamic_value'"
        })

        context.evaluateScript("""
        var scriptResult = null;
        test.scriptP().then(function(v) { scriptResult = v; });
        """)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            XCTAssertEqual(self.context.evaluateScript("scriptResult")!.toString(), "dynamic_value")
            expectation.fulfill()
        }
        waitForExpectations(timeout: 2)
    }

    // MARK: - 3-param inject

    func testThreeParams() {
        var result: String?
        context.injector.inject(path: "test.three") { (a: String, b: Int, c: Bool) in
            result = "\(a)-\(b)-\(c)"
        }
        context.evaluateScript("test.three('x', 42, true)")
        XCTAssertEqual(result, "x-42-true")
    }

    // MARK: - 4-param inject

    func testFourParams() {
        var result: Int?
        context.injector.inject(path: "test.four") { (a: Int, b: Int, c: Int, d: Int) in
            result = a + b + c + d
        }
        context.evaluateScript("test.four(1, 2, 3, 4)")
        XCTAssertEqual(result, 10)
    }

    // MARK: - Deep nested path

    func testDeeplyNestedPath() {
        var called = false
        context.injector.inject(path: "a.b.c.d.e.f") {
            called = true
        }
        context.evaluateScript("a.b.c.d.e.f()")
        XCTAssertTrue(called)
    }

    // MARK: - JS exception in native handler doesn't crash

    func testInvalidJSCallDoesntCrash() {
        // Call a function with wrong argument type - the plugin should fail to decode
        // but NOT crash
        var called = false
        context.injector.inject(path: "test.strict") { (n: Int) in
            called = true
        }
        // Pass an object where Int is expected — decode should fail gracefully
        context.evaluateScript("test.strict({not: 'a number'})")
        XCTAssertFalse(called) // Should not be called due to decode failure
    }

    // MARK: - Callback+Execute with optional return

    func testCallbackExecuteOptionalReturn() {
        var result: String?

        context.injector.inject(path: "test.optExec") { (cb: JSCoreCallback) in
            do {
                let val: String? = try cb.call()
                result = val
            } catch {
                XCTFail("call() threw: \(error)")
            }
        }
        context.evaluateScript("test.optExec(function() { return null; })")
        XCTAssertNil(result)
    }

    // MARK: - Bridge object exists

    func testBridgeObjectExists() {
        let bridge = context.evaluateScript("typeof globalThis.__bridge__")!
        XCTAssertEqual(bridge.toString(), "object")

        let vp = context.evaluateScript("typeof globalThis.__bridge__.VP")!
        XCTAssertEqual(vp.toString(), "object")

        let cb = context.evaluateScript("typeof globalThis.__bridge__.CBDispatcher")!
        XCTAssertEqual(cb.toString(), "object")

        let invoke = context.evaluateScript("typeof globalThis.__bridge__.invoke")!
        XCTAssertEqual(invoke.toString(), "function")
    }

    // MARK: - Timer Manager Per-Instance

    func testTimerManagerIsolation() {
        let ctx1 = JSContext()!
        let ctx2 = JSContext()!
        let injector1 = ctx1.injector
        let injector2 = ctx2.injector
        // Different timer managers
        XCTAssertFalse(injector1.timerManager === injector2.timerManager)
    }

    // MARK: - Console Multi-Arg

    func testConsoleMultipleArgs() {
        // Should not crash and should join args
        context.evaluateScript("console.log('a', 'b', 'c')")
        context.evaluateScript("console.error(1, 2, 3)")
        context.evaluateScript("console.warn('x', {y: 1})")
        // No crash = pass
    }

    // MARK: - Callback+Execute with JS exception doesn't crash

    func testCallbackExecuteJSException() {
        context.injector.inject(path: "test.crashExec") { (cb: JSCoreCallback) in
            do {
                let _: String = try cb.call()
                XCTFail("Should have thrown")
            } catch {
                // Expected — JS function throws or returns nil
            }
        }
        // JS function that returns undefined
        context.evaluateScript("test.crashExec(function() { })")
    }

    // MARK: - Callback after invoke with special chars in string

    func testCallbackWithSpecialCharsInValue() {
        context.injector.inject(path: "test.specialCb") { (cb: JSCoreCallback) in
            cb.invoke("hello \"world\" \n newline")
        }
        context.evaluateScript("""
        var specialResult = null;
        test.specialCb(function(r) { specialResult = r; });
        """)
        let result = context.evaluateScript("specialResult")!.toString()!
        XCTAssertTrue(result.contains("world"))
        XCTAssertTrue(result.contains("newline"))
    }

    // MARK: - Promise with Int return (non-String Encodable)

    func testPromiseIntReturn() {
        let expectation = expectation(description: "int promise")

        context.injector.inject(path: "test.intP", plugin: { () async throws -> Int in
            return 42
        })

        context.evaluateScript("""
        var intResult = null;
        test.intP().then(function(v) { intResult = v; });
        """)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            XCTAssertEqual(self.context.evaluateScript("intResult")!.toInt32(), 42)
            expectation.fulfill()
        }
        waitForExpectations(timeout: 2)
    }

    // MARK: - Promise with Bool return

    func testPromiseBoolReturn() {
        let expectation = expectation(description: "bool promise")

        context.injector.inject(path: "test.boolP", plugin: { () async throws -> Bool in
            return true
        })

        context.evaluateScript("""
        var boolResult = null;
        test.boolP().then(function(v) { boolResult = v; });
        """)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            XCTAssertTrue(self.context.evaluateScript("boolResult")!.toBool())
            expectation.fulfill()
        }
        waitForExpectations(timeout: 2)
    }

    // MARK: - Promise with Array return

    func testPromiseArrayReturn() {
        let expectation = expectation(description: "array promise")

        context.injector.inject(path: "test.arrP", plugin: { () async throws -> [String] in
            return ["a", "b", "c"]
        })

        context.evaluateScript("""
        var arrResult = null;
        test.arrP().then(function(v) { arrResult = v; });
        """)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            XCTAssertEqual(self.context.evaluateScript("arrResult.length")!.toInt32(), 3)
            XCTAssertEqual(self.context.evaluateScript("arrResult[0]")!.toString(), "a")
            expectation.fulfill()
        }
        waitForExpectations(timeout: 2)
    }
}
