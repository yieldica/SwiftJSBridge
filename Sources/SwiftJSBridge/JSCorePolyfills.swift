//
//  JSCorePolyfills.swift
//  SwiftJSBridge
//
//  Created by Claude on 2026/3/19.
//

import Foundation
import JavaScriptCore
import Security

/// Per-injector timer state, avoids sharing across JSContext instances.
class TimerManager {
    private var nextID: Int32 = 0
    private var workItems: [Int32: DispatchWorkItem] = [:]
    private var timers: [Int32: Timer] = [:]

    func scheduleTimeout(callback: JSValue, delay: Double) -> Int32 {
        nextID += 1
        let currentID = nextID
        let work = DispatchWorkItem { [weak self] in
            callback.call(withArguments: [])
            self?.workItems.removeValue(forKey: currentID)
        }
        workItems[currentID] = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay / 1000.0, execute: work)
        return currentID
    }

    func cancelTimeout(id: Int32) {
        workItems[id]?.cancel()
        workItems.removeValue(forKey: id)
    }

    func scheduleInterval(callback: JSValue, interval: Double) -> Int32 {
        nextID += 1
        let currentID = nextID
        let timer = Timer.scheduledTimer(withTimeInterval: interval / 1000.0, repeats: true) { _ in
            callback.call(withArguments: [])
        }
        timers[currentID] = timer
        return currentID
    }

    func cancelInterval(id: Int32) {
        timers[id]?.invalidate()
        timers.removeValue(forKey: id)
    }

    func invalidateAll() {
        for (_, work) in workItems { work.cancel() }
        workItems.removeAll()
        for (_, timer) in timers { timer.invalidate() }
        timers.removeAll()
    }

    deinit {
        invalidateAll()
    }
}

extension JSCoreInjector {
    func installPolyfills() {
        installTimerPolyfills()
        installConsolePolyfill()
        installBase64Polyfill()
        installCryptoPolyfill()
        installTextEncoderPolyfill()
        installURLPolyfill()
    }

    private func installTimerPolyfills() {
        guard let context else { return }

        let setTimeout: @convention(block) (JSValue, Double) -> Int32 = { [weak self] callback, delay in
            self?.timerManager.scheduleTimeout(callback: callback, delay: delay) ?? 0
        }

        let clearTimeout: @convention(block) (Int32) -> Void = { [weak self] id in
            self?.timerManager.cancelTimeout(id: id)
        }

        let setInterval: @convention(block) (JSValue, Double) -> Int32 = { [weak self] callback, interval in
            self?.timerManager.scheduleInterval(callback: callback, interval: interval) ?? 0
        }

        let clearInterval: @convention(block) (Int32) -> Void = { [weak self] id in
            self?.timerManager.cancelInterval(id: id)
        }

        context.setObject(setTimeout, forKeyedSubscript: "setTimeout" as NSString)
        context.setObject(clearTimeout, forKeyedSubscript: "clearTimeout" as NSString)
        context.setObject(setInterval, forKeyedSubscript: "setInterval" as NSString)
        context.setObject(clearInterval, forKeyedSubscript: "clearInterval" as NSString)
    }

    private func installConsolePolyfill() {
        guard let context else { return }

        // Use JS wrapper to handle variadic arguments and forward to native single-arg handler
        let nativeLog: @convention(block) (JSValue) -> Void = { value in
            print("[JSCore console.log]", value)
        }
        let nativeWarn: @convention(block) (JSValue) -> Void = { value in
            print("[JSCore console.warn]", value)
        }
        let nativeError: @convention(block) (JSValue) -> Void = { value in
            print("[JSCore console.error]", value)
        }
        let nativeInfo: @convention(block) (JSValue) -> Void = { value in
            print("[JSCore console.info]", value)
        }

        context.setObject(nativeLog, forKeyedSubscript: "__console_log__" as NSString)
        context.setObject(nativeWarn, forKeyedSubscript: "__console_warn__" as NSString)
        context.setObject(nativeError, forKeyedSubscript: "__console_error__" as NSString)
        context.setObject(nativeInfo, forKeyedSubscript: "__console_info__" as NSString)

        // JS wrappers that join all arguments into a single string
        context.evaluateScript("""
        var console = {
            log: function() { __console_log__(Array.prototype.slice.call(arguments).join(' ')); },
            warn: function() { __console_warn__(Array.prototype.slice.call(arguments).join(' ')); },
            error: function() { __console_error__(Array.prototype.slice.call(arguments).join(' ')); },
            info: function() { __console_info__(Array.prototype.slice.call(arguments).join(' ')); }
        };
        """)
    }

    // MARK: - atob / btoa

    private func installBase64Polyfill() {
        guard let context else { return }

        let btoa: @convention(block) (String) -> String = { string in
            Data(string.utf8).base64EncodedString()
        }

        let atob: @convention(block) (String) -> String = { base64 in
            guard let data = Data(base64Encoded: base64),
                  let string = String(data: data, encoding: .utf8)
            else { return "" }
            return string
        }

        context.setObject(btoa, forKeyedSubscript: "btoa" as NSString)
        context.setObject(atob, forKeyedSubscript: "atob" as NSString)
    }

    // MARK: - crypto.getRandomValues

    private func installCryptoPolyfill() {
        guard let context else { return }

        let getRandomValues: @convention(block) (JSValue) -> JSValue = { typedArray in
            let length = typedArray.forProperty("length")!.toInt32()
            var bytes = [UInt8](repeating: 0, count: Int(length))
            _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
            for i in 0 ..< Int(length) {
                typedArray.setObject(bytes[i], atIndexedSubscript: i)
            }
            return typedArray
        }

        context.evaluateScript("var crypto = {};")
        context.objectForKeyedSubscript("crypto")?
            .setObject(getRandomValues, forKeyedSubscript: "getRandomValues" as NSString)
    }

    // MARK: - TextEncoder / TextDecoder

    private func installTextEncoderPolyfill() {
        guard let context else { return }

        let nativeEncode: @convention(block) (String) -> JSValue = { [weak context] string in
            guard let context else { return JSValue(undefinedIn: JSContext()) }
            let bytes = Array(string.utf8)
            let uint8Array = context.evaluateScript("new Uint8Array(\(bytes.count))")!
            for (i, byte) in bytes.enumerated() {
                uint8Array.setObject(byte, atIndexedSubscript: i)
            }
            return uint8Array
        }

        let nativeDecode: @convention(block) (JSValue) -> String = { typedArray in
            let length = typedArray.forProperty("length")!.toInt32()
            var bytes = [UInt8]()
            for i in 0 ..< Int(length) {
                bytes.append(UInt8(typedArray.atIndex(i).toInt32()))
            }
            return String(bytes: bytes, encoding: .utf8) ?? ""
        }

        context.setObject(nativeEncode, forKeyedSubscript: "__native_text_encode__" as NSString)
        context.setObject(nativeDecode, forKeyedSubscript: "__native_text_decode__" as NSString)

        context.evaluateScript("""
        class TextEncoder {
            constructor() { this.encoding = 'utf-8'; }
            encode(string) { return __native_text_encode__(string); }
        }
        class TextDecoder {
            constructor(encoding) { this.encoding = encoding || 'utf-8'; }
            decode(buffer) { return __native_text_decode__(buffer); }
        }
        """)
    }

    // MARK: - URL / URLSearchParams

    private func installURLPolyfill() {
        guard let context else { return }

        // Pure JS polyfill — no native bridge needed
        context.evaluateScript("""
        if (typeof URLSearchParams === 'undefined') {
            class URLSearchParams {
                constructor(init) {
                    this._params = [];
                    if (typeof init === 'string') {
                        var s = init.startsWith('?') ? init.substring(1) : init;
                        if (s) {
                            var pairs = s.split('&');
                            for (var i = 0; i < pairs.length; i++) {
                                var idx = pairs[i].indexOf('=');
                                if (idx > -1) {
                                    this._params.push([
                                        decodeURIComponent(pairs[i].substring(0, idx)),
                                        decodeURIComponent(pairs[i].substring(idx + 1))
                                    ]);
                                } else {
                                    this._params.push([decodeURIComponent(pairs[i]), '']);
                                }
                            }
                        }
                    }
                }
                get(name) {
                    for (var i = 0; i < this._params.length; i++) {
                        if (this._params[i][0] === name) return this._params[i][1];
                    }
                    return null;
                }
                getAll(name) {
                    var result = [];
                    for (var i = 0; i < this._params.length; i++) {
                        if (this._params[i][0] === name) result.push(this._params[i][1]);
                    }
                    return result;
                }
                has(name) {
                    for (var i = 0; i < this._params.length; i++) {
                        if (this._params[i][0] === name) return true;
                    }
                    return false;
                }
                set(name, value) {
                    var found = false;
                    for (var i = this._params.length - 1; i >= 0; i--) {
                        if (this._params[i][0] === name) {
                            if (!found) { this._params[i][1] = String(value); found = true; }
                            else { this._params.splice(i, 1); }
                        }
                    }
                    if (!found) this._params.push([name, String(value)]);
                }
                append(name, value) { this._params.push([name, String(value)]); }
                delete(name) {
                    for (var i = this._params.length - 1; i >= 0; i--) {
                        if (this._params[i][0] === name) this._params.splice(i, 1);
                    }
                }
                toString() {
                    return this._params.map(function(p) {
                        return encodeURIComponent(p[0]) + '=' + encodeURIComponent(p[1]);
                    }).join('&');
                }
                forEach(callback) {
                    for (var i = 0; i < this._params.length; i++) {
                        callback(this._params[i][1], this._params[i][0], this);
                    }
                }
                entries() { return this._params[Symbol.iterator](); }
                keys() { return this._params.map(function(p) { return p[0]; })[Symbol.iterator](); }
                values() { return this._params.map(function(p) { return p[1]; })[Symbol.iterator](); }
            }
            globalThis.URLSearchParams = URLSearchParams;
        }
        if (typeof URL === 'undefined') {
            class URL {
                constructor(url, base) {
                    if (base) {
                        if (typeof base === 'string') {
                            if (!url.match(/^[a-zA-Z][a-zA-Z0-9+\\-.]*:\\/\\//)) {
                                var b = new URL(base);
                                if (url.startsWith('/')) { url = b.origin + url; }
                                else {
                                    var path = b.pathname.substring(0, b.pathname.lastIndexOf('/') + 1);
                                    url = b.origin + path + url;
                                }
                            }
                        } else {
                            url = new URL(url, base.href).href;
                        }
                    }
                    var match = url.match(/^([a-zA-Z][a-zA-Z0-9+\\-.]*:)\\/\\/([^/?#]*)([^?#]*)(\\?[^#]*)?(#.*)?$/);
                    if (!match) throw new TypeError("Invalid URL: " + url);
                    this.protocol = match[1];
                    this.host = match[2];
                    var hostParts = this.host.split(':');
                    this.hostname = hostParts[0];
                    this.port = hostParts[1] || '';
                    this.pathname = match[3] || '/';
                    this.search = match[4] || '';
                    this.hash = match[5] || '';
                    this.searchParams = new URLSearchParams(this.search);
                    this.origin = this.protocol + '//' + this.host;
                    this.href = this.protocol + '//' + this.host + this.pathname + this.search + this.hash;
                }
                toString() { return this.href; }
            }
            globalThis.URL = URL;
        }
        """)
    }
}
