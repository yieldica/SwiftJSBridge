import JavaScriptCore
@testable import SwiftJSBridge
import XCTest

final class PolyfillTests: XCTestCase {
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

    // MARK: - btoa / atob

    func testBtoa() {
        let result = context.evaluateScript("btoa('hello')")!
        XCTAssertEqual(result.toString(), "aGVsbG8=")
    }

    func testAtob() {
        let result = context.evaluateScript("atob('aGVsbG8=')")!
        XCTAssertEqual(result.toString(), "hello")
    }

    func testBtoaAtobRoundtrip() {
        let result = context.evaluateScript("atob(btoa('Hello World! 你好'))")!
        XCTAssertEqual(result.toString(), "Hello World! 你好")
    }

    func testBtoaEmptyString() {
        let result = context.evaluateScript("btoa('')")!
        XCTAssertEqual(result.toString(), "")
    }

    func testAtobEmptyString() {
        let result = context.evaluateScript("atob('')")!
        XCTAssertEqual(result.toString(), "")
    }

    // MARK: - crypto.getRandomValues

    func testCryptoGetRandomValues() {
        let result = context.evaluateScript("""
        var arr = new Uint8Array(16);
        crypto.getRandomValues(arr);
        var allZero = true;
        for (var i = 0; i < arr.length; i++) {
            if (arr[i] !== 0) { allZero = false; break; }
        }
        allZero;
        """)!
        // Extremely unlikely that 16 random bytes are all zero
        XCTAssertFalse(result.toBool())
    }

    func testCryptoGetRandomValuesLength() {
        let length = context.evaluateScript("""
        var arr = new Uint8Array(32);
        crypto.getRandomValues(arr);
        arr.length;
        """)!
        XCTAssertEqual(length.toInt32(), 32)
    }

    func testCryptoGetRandomValuesReturnsSameArray() {
        let same = context.evaluateScript("""
        var arr = new Uint8Array(4);
        var result = crypto.getRandomValues(arr);
        result === arr;
        """)!
        XCTAssertTrue(same.toBool())
    }

    // MARK: - TextEncoder

    func testTextEncoderEncode() {
        let length = context.evaluateScript("""
        var encoder = new TextEncoder();
        var encoded = encoder.encode('hello');
        encoded.length;
        """)!
        XCTAssertEqual(length.toInt32(), 5)
    }

    func testTextEncoderEncodeValues() {
        // 'h' = 104, 'e' = 101, 'l' = 108, 'l' = 108, 'o' = 111
        let h = context.evaluateScript("new TextEncoder().encode('hello')[0]")!
        XCTAssertEqual(h.toInt32(), 104)
    }

    func testTextEncoderUnicode() {
        // '你' in UTF-8 is 3 bytes: 0xE4, 0xBD, 0xA0
        let length = context.evaluateScript("""
        new TextEncoder().encode('你').length;
        """)!
        XCTAssertEqual(length.toInt32(), 3)
    }

    func testTextEncoderEncoding() {
        let encoding = context.evaluateScript("new TextEncoder().encoding")!
        XCTAssertEqual(encoding.toString(), "utf-8")
    }

    // MARK: - TextDecoder

    func testTextDecoderDecode() {
        let result = context.evaluateScript("""
        var encoder = new TextEncoder();
        var decoder = new TextDecoder();
        decoder.decode(encoder.encode('hello world'));
        """)!
        XCTAssertEqual(result.toString(), "hello world")
    }

    func testTextDecoderUnicode() {
        let result = context.evaluateScript("""
        var decoder = new TextDecoder();
        decoder.decode(new TextEncoder().encode('你好世界'));
        """)!
        XCTAssertEqual(result.toString(), "你好世界")
    }

    func testTextEncoderDecoderRoundtrip() {
        let result = context.evaluateScript("""
        var original = 'Swift ❤️ JavaScript 2026';
        var enc = new TextEncoder();
        var dec = new TextDecoder();
        dec.decode(enc.encode(original));
        """)!
        XCTAssertEqual(result.toString(), "Swift ❤️ JavaScript 2026")
    }

    // MARK: - URL

    func testURLParsing() {
        context.evaluateScript("var u = new URL('https://example.com:8080/path/to?q=1&b=2#frag');")

        XCTAssertEqual(context.evaluateScript("u.protocol")!.toString(), "https:")
        XCTAssertEqual(context.evaluateScript("u.hostname")!.toString(), "example.com")
        XCTAssertEqual(context.evaluateScript("u.port")!.toString(), "8080")
        XCTAssertEqual(context.evaluateScript("u.pathname")!.toString(), "/path/to")
        XCTAssertEqual(context.evaluateScript("u.search")!.toString(), "?q=1&b=2")
        XCTAssertEqual(context.evaluateScript("u.hash")!.toString(), "#frag")
        XCTAssertEqual(context.evaluateScript("u.origin")!.toString(), "https://example.com:8080")
    }

    func testURLSearchParamsFromURL() {
        context.evaluateScript("var u = new URL('https://a.com/p?key=val&foo=bar');")
        XCTAssertEqual(context.evaluateScript("u.searchParams.get('key')")!.toString(), "val")
        XCTAssertEqual(context.evaluateScript("u.searchParams.get('foo')")!.toString(), "bar")
        XCTAssertTrue(context.evaluateScript("u.searchParams.get('missing')")!.isNull)
    }

    func testURLToString() {
        let href = context.evaluateScript("new URL('https://a.com/path?q=1').toString()")!
        XCTAssertEqual(href.toString(), "https://a.com/path?q=1")
    }

    func testURLSimple() {
        context.evaluateScript("var u = new URL('https://example.com');")
        XCTAssertEqual(context.evaluateScript("u.pathname")!.toString(), "/")
        XCTAssertEqual(context.evaluateScript("u.search")!.toString(), "")
    }

    func testInvalidURLThrows() {
        context.evaluateScript("""
        var urlError = null;
        try { new URL('not-a-url'); } catch(e) { urlError = e.message; }
        """)
        let error = context.evaluateScript("urlError")!
        XCTAssertFalse(error.isNull)
        XCTAssertFalse(error.isUndefined)
    }

    // MARK: - URLSearchParams

    func testURLSearchParamsStandalone() {
        context.evaluateScript("var sp = new URLSearchParams('a=1&b=2&a=3');")
        XCTAssertEqual(context.evaluateScript("sp.get('a')")!.toString(), "1")
        XCTAssertEqual(context.evaluateScript("sp.get('b')")!.toString(), "2")
    }

    func testURLSearchParamsGetAll() {
        context.evaluateScript("var sp = new URLSearchParams('a=1&b=2&a=3');")
        let count = context.evaluateScript("sp.getAll('a').length")!
        XCTAssertEqual(count.toInt32(), 2)
    }

    func testURLSearchParamsSet() {
        context.evaluateScript("""
        var sp = new URLSearchParams('a=1');
        sp.set('a', '99');
        sp.set('c', 'new');
        """)
        XCTAssertEqual(context.evaluateScript("sp.get('a')")!.toString(), "99")
        XCTAssertEqual(context.evaluateScript("sp.get('c')")!.toString(), "new")
    }

    func testURLSearchParamsAppend() {
        context.evaluateScript("""
        var sp = new URLSearchParams('a=1');
        sp.append('a', '2');
        """)
        XCTAssertEqual(context.evaluateScript("sp.getAll('a').length")!.toInt32(), 2)
    }

    func testURLSearchParamsDelete() {
        context.evaluateScript("""
        var sp = new URLSearchParams('a=1&b=2');
        sp.delete('a');
        """)
        XCTAssertTrue(context.evaluateScript("sp.get('a')")!.isNull)
        XCTAssertFalse(context.evaluateScript("sp.has('a')")!.toBool())
        XCTAssertTrue(context.evaluateScript("sp.has('b')")!.toBool())
    }

    func testURLSearchParamsToString() {
        context.evaluateScript("""
        var sp = new URLSearchParams();
        sp.set('q', 'hello world');
        sp.set('page', '1');
        """)
        let result = context.evaluateScript("sp.toString()")!.toString()!
        XCTAssertTrue(result.contains("q=hello%20world"))
        XCTAssertTrue(result.contains("page=1"))
    }

    func testURLSearchParamsForEach() {
        let count = context.evaluateScript("""
        var sp = new URLSearchParams('a=1&b=2&c=3');
        var count = 0;
        sp.forEach(function() { count++; });
        count;
        """)!
        XCTAssertEqual(count.toInt32(), 3)
    }

    func testURLSearchParamsWithLeadingQuestionMark() {
        context.evaluateScript("var sp = new URLSearchParams('?a=1&b=2');")
        XCTAssertEqual(context.evaluateScript("sp.get('a')")!.toString(), "1")
    }

    func testURLSearchParamsEncodedValues() {
        context.evaluateScript("var sp = new URLSearchParams('name=%E4%BD%A0%E5%A5%BD');")
        XCTAssertEqual(context.evaluateScript("sp.get('name')")!.toString(), "你好")
    }
}
