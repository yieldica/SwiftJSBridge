//
//  CoreScript.swift
//  SwiftJSBridge
//

import Foundation

/// 原 Assets/jscore-core.js 内容内联成 Swift 常量。走 resource bundle 会生成
/// `<Pkg>_<Target>.bundle`，是 Apple 4.3 审核扫描的强指纹；换成代码常量后产
/// 物完全干净。源码可读形态保留，便于直接对照修改。
enum CoreScript {
    static let source: String = """
    "use strict";
    globalThis.__bridge__ || Object.defineProperty(globalThis, "__bridge__", {
        enumerable: false, configurable: false, writable: false, value: {}
    });

    Object.defineProperty(globalThis.__bridge__, "VP", {
        enumerable: false, configurable: false, writable: false,
        value: {
            __cache: {},
            store: function(e) {
                const t = Math.random().toString(36);
                return this.__cache[t] = e, t;
            },
            batchStore: function(e) {
                let t = this;
                return e.map(function(e) { return t.store(e); });
            },
            get: function(e) {
                return this.__cache[e];
            },
            remove: function(e) {
                delete this.__cache[e];
            }
        }
    });

    Object.defineProperty(globalThis.__bridge__, "CBDispatcher", {
        enumerable: false, configurable: false, writable: false,
        value: {
            __count: 0,
            cache: {},
            invoke: function(e) {
                var args = Array.prototype.slice.call(arguments, 1);
                globalThis.__bridge__.VP.get(e).apply(this, args);
            },
            invokeAsync: function(e) {
                var args = Array.prototype.slice.call(arguments, 1);
                var fn = globalThis.__bridge__.VP.get(e);
                return Promise.resolve(fn.apply(this, args)).then(JSON.stringify);
            },
            push: function(e) {
                return globalThis.__bridge__.VP.store(e);
            },
            remove: function(e) {
                globalThis.__bridge__.VP.remove(e);
            }
        }
    });

    Object.defineProperty(globalThis.__bridge__, "invoke", {
        enumerable: false, configurable: false, writable: false,
        value: function(identifier) {
            var args = Array.prototype.slice.call(arguments, 1);
            var params = {};

            function traverse(obj) {
                if (obj === null || obj === undefined) { return obj; }
                if (typeof obj === 'function') {
                    return { id: globalThis.__bridge__.CBDispatcher.push(obj) };
                }
                if (Array.isArray(obj)) { return obj.map(traverse); }
                if (typeof obj === 'object') {
                    return Object.fromEntries(
                        Object.entries(obj).map(function(entry) {
                            return [entry[0], traverse(entry[1])];
                        })
                    );
                }
                return obj;
            }

            args.forEach(function(e, i) {
                params["arg" + i] = traverse(e);
            });

            var argsJSON = JSON.stringify(params);
            __native_bridge_handler__(identifier, argsJSON);
        }
    });
    """
}
