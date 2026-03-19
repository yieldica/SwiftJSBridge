import JavaScriptCore
@testable import SwiftJSBridge
import XCTest

final class SwiftJSBridgeTests: XCTestCase {
    var context: JSContext!

    override func setUp() {
        super.setUp()
        context = JSContext()!
        context.exceptionHandler = { _, exception in
            if let exception {
                print("JS Exception: \(exception)")
            }
        }
        // Access injector to trigger initialization (core.js + polyfills)
        _ = context.injector
    }

    override func tearDown() {
        context = nil
        super.tearDown()
    }

    // MARK: - T1: Basic inject — no params

    func testT1_InjectNoParams() {
        var called = false
        context.injector.inject(path: "test.hello") {
            called = true
        }
        context.evaluateScript("test.hello()")
        XCTAssertTrue(called)
    }

    // MARK: - T2: Single param

    func testT2_SingleStringParam() {
        var result: String?
        context.injector.inject(path: "test.echo") { (msg: String) in
            result = msg
        }
        context.evaluateScript("test.echo('hi')")
        XCTAssertEqual(result, "hi")
    }

    // MARK: - T3: Multi params

    func testT3_MultiParams() {
        var result: Int?
        context.injector.inject(path: "test.add") { (a: Int, b: Int) in
            result = a + b
        }
        context.evaluateScript("test.add(1, 2)")
        XCTAssertEqual(result, 3)
    }

    // MARK: - T4: Optional param

    func testT4_OptionalParam() {
        var result: String? = "sentinel"
        context.injector.inject(path: "test.opt") { (a: String, b: String?) in
            result = b
        }
        context.evaluateScript("test.opt('hi')")
        XCTAssertNil(result)
    }

    // MARK: - T5: Callback — JS→Native→JS

    func testT5_Callback() {
        context.injector.inject(path: "test.fetch") { (url: String, cb: JSCoreCallback) in
            cb.invoke("data from \(url)")
        }
        context.evaluateScript("""
        var jsResult = null;
        test.fetch("api.com", function(r) { jsResult = r; });
        """)
        let jsResult = context.evaluateScript("jsResult")!
        XCTAssertEqual(jsResult.toString(), "data from api.com")
    }

    // MARK: - T6: Callback — multi-arg callback

    func testT6_CallbackMultiArgs() {
        context.injector.inject(path: "test.multi") { (cb: JSCoreCallback) in
            cb.invoke("a", 42)
        }
        context.evaluateScript("""
        var cbArg0 = null, cbArg1 = null;
        test.multi(function(a, b) { cbArg0 = a; cbArg1 = b; });
        """)
        XCTAssertEqual(context.evaluateScript("cbArg0")!.toString(), "a")
        XCTAssertEqual(context.evaluateScript("cbArg1")!.toInt32(), 42)
    }

    // MARK: - T7: Callback — invoke(script:)

    func testT7_CallbackInvokeScript() {
        context.injector.inject(path: "test.raw") { (cb: JSCoreCallback) in
            cb.invoke(script: "{key: 'val'}")
        }
        context.evaluateScript("""
        var jsObj = null;
        test.raw(function(o) { jsObj = o; });
        """)
        XCTAssertEqual(context.evaluateScript("jsObj.key")!.toString(), "val")
    }

    // MARK: - T8: Promise — async throws → Encodable

    func testT8_PromiseEncodable() {
        let expectation = expectation(description: "promise resolves")

        context.injector.inject(path: "test.asyncGet", plugin: { () async throws -> String in
            return "hello"
        })

        context.evaluateScript("""
        var promiseResult = null;
        test.asyncGet().then(function(v) { promiseResult = v; });
        """)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            let result = self.context.evaluateScript("promiseResult")!.toString()
            XCTAssertEqual(result, "hello")
            expectation.fulfill()
        }
        waitForExpectations(timeout: 2)
    }

    // MARK: - T9: Promise — async throws → Void

    func testT9_PromiseVoid() {
        let expectation = expectation(description: "void promise resolves")
        var sideEffect = false

        context.injector.inject(path: "test.asyncVoid") { () async throws -> Void in
            sideEffect = true
        }

        context.evaluateScript("""
        var voidDone = false;
        test.asyncVoid().then(function() { voidDone = true; });
        """)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            XCTAssertTrue(sideEffect)
            XCTAssertTrue(self.context.evaluateScript("voidDone")!.toBool())
            expectation.fulfill()
        }
        waitForExpectations(timeout: 2)
    }

    // MARK: - T10: Promise — async throws error

    func testT10_PromiseError() {
        let expectation = expectation(description: "promise rejects")

        struct TestError: Error {}

        context.injector.inject(path: "test.asyncFail", plugin: { () async throws -> String in
            throw TestError()
        })

        context.evaluateScript("""
        var errorMsg = null;
        test.asyncFail().then(null, function(e) { errorMsg = JSON.stringify(e); });
        """)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            let errorMsg = self.context.evaluateScript("errorMsg")!
            XCTAssertFalse(errorMsg.isNull)
            XCTAssertFalse(errorMsg.isUndefined)
            expectation.fulfill()
        }
        waitForExpectations(timeout: 2)
    }

    // MARK: - T11: Promise — with param async

    func testT11_PromiseWithParam() {
        let expectation = expectation(description: "promise with param")

        context.injector.inject(path: "test.asyncEcho", plugin: { (s: String) async throws -> String in
            return s.uppercased()
        })

        context.evaluateScript("""
        var asyncResult = null;
        test.asyncEcho("hi").then(function(v) { asyncResult = v; });
        """)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            let result = self.context.evaluateScript("asyncResult")!.toString()
            XCTAssertEqual(result, "HI")
            expectation.fulfill()
        }
        waitForExpectations(timeout: 2)
    }

    // MARK: - T12: Variable injection

    func testT12_VariableInjection() throws {
        try context.injector.inject(variable: "test_value", name: "tw.config.name")
        let result = context.evaluateScript("tw.config.name")!
        XCTAssertEqual(result.toString(), "test_value")
    }

    // MARK: - T13: Variable injection — nested path

    func testT13_NestedVariableInjection() throws {
        try context.injector.inject(variable: 42, name: "a.b.c.d")
        let result = context.evaluateScript("a.b.c.d")!
        XCTAssertEqual(result.toInt32(), 42)
    }

    // MARK: - T14: Script injection

    func testT14_ScriptInjection() {
        context.injector.inject(script: "var foo = 123", key: "foo")
        let result = context.evaluateScript("foo")!
        XCTAssertEqual(result.toInt32(), 123)
    }

    // MARK: - T15: Plugin removal

    func testT15_PluginRemoval() {
        var callCount = 0
        context.injector.inject(path: "test.remove") {
            callCount += 1
        }
        context.evaluateScript("test.remove()")
        XCTAssertEqual(callCount, 1)

        context.injector.removePlugin(forPath: "test.remove")
        // The JS function still exists but native handler is gone
        // Re-calling should not increment
        // Note: the JS function still calls __native_bridge_handler__ but pluginMap lookup returns nil
        context.evaluateScript("test.remove()")
        XCTAssertEqual(callCount, 1)
    }

    // MARK: - T16: JSContext.injector associated object

    func testT16_AssociatedObject() {
        let ctx = JSContext()!
        let injector1 = ctx.injector
        let injector2 = ctx.injector
        XCTAssertTrue(injector1 === injector2)
    }

    // MARK: - T17: setTimeout polyfill

    func testT17_SetTimeout() {
        let expectation = expectation(description: "setTimeout fires")

        context.evaluateScript("""
        var timerFired = false;
        setTimeout(function() { timerFired = true; }, 100);
        """)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            let result = self.context.evaluateScript("timerFired")!
            XCTAssertTrue(result.toBool())
            expectation.fulfill()
        }
        waitForExpectations(timeout: 2)
    }

    // MARK: - T18: setInterval + clearInterval

    func testT18_SetInterval() {
        let expectation = expectation(description: "setInterval fires multiple times")

        context.evaluateScript("""
        var count = 0;
        var intervalId = setInterval(function() { count++; }, 50);
        setTimeout(function() { clearInterval(intervalId); }, 250);
        """)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            let count = self.context.evaluateScript("count")!.toInt32()
            XCTAssertGreaterThanOrEqual(count, 2)
            XCTAssertLessThanOrEqual(count, 6)
            expectation.fulfill()
        }
        waitForExpectations(timeout: 2)
    }

    // MARK: - T19: console polyfill doesn't crash

    func testT19_ConsolePolyfill() {
        context.evaluateScript("console.log('test')")
        context.evaluateScript("console.error('err')")
        context.evaluateScript("console.warn('warn')")
        context.evaluateScript("console.info('info')")
        // No crash = pass
    }

    // MARK: - T20: Subscript syntax

    func testT20_SubscriptSyntax() {
        var result: String?
        context.injector["test.sub"] = { result = "sub" }
        context.evaluateScript("test.sub()")
        XCTAssertEqual(result, "sub")

        // Remove via subscript
        context.injector["test.sub"] = nil as (() -> Void)?
        result = nil
        context.evaluateScript("test.sub()")
        XCTAssertNil(result) // Handler removed, should not fire
    }

    // MARK: - T21: Struct param decoding

    func testT21_StructParam() {
        struct Point: Codable {
            var x: Int
            var y: Int
        }

        var result: Point?
        context.injector.inject(path: "test.point") { (p: Point) in
            result = p
        }
        context.evaluateScript("test.point({x: 10, y: 20})")
        XCTAssertEqual(result?.x, 10)
        XCTAssertEqual(result?.y, 20)
    }

    // MARK: - T22: JSCoreCallback+Execute — call

    func testT22_CallbackExecute() {
        var result: String?

        context.injector.inject(path: "test.callExec") { (cb: JSCoreCallback) in
            do {
                let val: String = try cb.call("input")
                result = val
            } catch {
                XCTFail("call() threw: \(error)")
            }
        }
        context.evaluateScript("""
        test.callExec(function(x) { return x + "_ok"; })
        """)
        XCTAssertEqual(result, "input_ok")
    }

    // MARK: - T23: Multiple inject paths don't conflict

    func testT23_MultipleInjects() {
        var results = [String: Bool]()
        for i in 0 ..< 10 {
            let key = "test.multi\(i)"
            context.injector.inject(path: key) {
                results[key] = true
            }
        }
        for i in 0 ..< 10 {
            context.evaluateScript("test.multi\(i)()")
        }
        XCTAssertEqual(results.count, 10)
        for i in 0 ..< 10 {
            XCTAssertTrue(results["test.multi\(i)"] ?? false)
        }
    }
}
