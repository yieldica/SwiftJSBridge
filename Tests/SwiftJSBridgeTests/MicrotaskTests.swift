import JavaScriptCore
@testable import SwiftJSBridge
import XCTest

final class MicrotaskTests: XCTestCase {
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

    // MARK: - MT1: Promise.resolve 同步 drain

    func testMT1_PromiseResolveSyncDrain() {
        context.evaluateScript("var mt1 = null; Promise.resolve('ok').then(function(v) { mt1 = v })")
        let result = context.evaluateScript("mt1")!
        XCTAssertEqual(result.toString(), "ok", "Promise.then should execute synchronously after evaluateScript with drain")
    }

    // MARK: - MT2: Callback invoke 后 Promise.then 执行

    func testMT2_CallbackInvokeThenPromise() {
        context.injector.inject(path: "test.cb") { (cb: JSCoreCallback) in
            cb.invoke("done")
        }
        context.evaluateScript("""
        var mt2 = null;
        test.cb(function(v) { Promise.resolve(v).then(function(r) { mt2 = r }) });
        """)
        let result = context.evaluateScript("mt2")!
        XCTAssertEqual(result.toString(), "done", "Promise.then inside callback should execute")
    }

    // MARK: - MT3: 嵌套 Promise chain

    func testMT3_NestedPromiseChain() {
        context.evaluateScript("""
        var mt3 = 0;
        Promise.resolve(1).then(function(v) { return v + 1 }).then(function(v) { return v + 1 }).then(function(v) { mt3 = v });
        """)
        let result = context.evaluateScript("mt3")!
        XCTAssertEqual(result.toInt32(), 3, "Chained Promise.then should all execute")
    }

    // MARK: - MT4: setTimeout 回调内 Promise

    func testMT4_SetTimeoutWithPromise() {
        let expectation = expectation(description: "setTimeout + Promise")

        context.evaluateScript("""
        var mt4 = null;
        setTimeout(function() { Promise.resolve('timer').then(function(v) { mt4 = v }) }, 50);
        """)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            let result = self.context.evaluateScript("mt4")!
            XCTAssertEqual(result.toString(), "timer", "Promise inside setTimeout should resolve")
            expectation.fulfill()
        }
        waitForExpectations(timeout: 2)
    }

    // MARK: - MT5: async inject Promise 模式

    func testMT5_AsyncInjectPromise() {
        let expectation = expectation(description: "async promise microtask")

        context.injector.inject(path: "test.asyncMT", plugin: { () async throws -> String in
            return "micro"
        })

        context.evaluateScript("""
        var mt5 = null;
        test.asyncMT().then(function(v) { mt5 = v });
        """)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            let result = self.context.evaluateScript("mt5")!
            XCTAssertEqual(result.toString(), "micro", "Async inject promise should resolve with microtask drain")
            expectation.fulfill()
        }
        waitForExpectations(timeout: 2)
    }

    // MARK: - MT6: queueMicrotask

    func testMT6_QueueMicrotask() {
        context.evaluateScript("""
        var mt6 = false;
        if (typeof queueMicrotask !== 'undefined') {
            queueMicrotask(function() { mt6 = true });
        } else {
            Promise.resolve().then(function() { mt6 = true });
        }
        """)
        let result = context.evaluateScript("mt6")!
        XCTAssertTrue(result.toBool(), "queueMicrotask or Promise.resolve().then should execute")
    }
}
