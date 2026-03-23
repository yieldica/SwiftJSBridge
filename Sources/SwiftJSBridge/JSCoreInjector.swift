//
//  JSCoreInjector.swift
//  SwiftJSBridge
//
//  Created by Claude on 2026/3/19.
//

import Foundation
import JavaScriptCore

public class JSCoreInjector {
    private static let handlerName = "__native_bridge_handler__"

    var pluginMap = [String: AnyJSCorePlugin]()
    let timerManager = TimerManager()
    weak var context: JSContext?

    init(context: JSContext) {
        self.context = context
        setupNativeHandler()
        injectCoreScript()
        installPolyfills()
    }

    // MARK: - Setup

    private func setupNativeHandler() {
        let handler: @convention(block) (String, String) -> Void = { [weak self] identifier, args in
            guard let plugin = self?.pluginMap[identifier] else { return }
            plugin.invoke(argString: args)
        }
        context?.setObject(handler, forKeyedSubscript: Self.handlerName as NSString)
    }

    private func injectCoreScript() {
        guard let url = Bundle.module.url(forResource: "jscore-core", withExtension: "js"),
              let script = try? String(contentsOf: url) else {
            #if DEBUG
            print("🍎 [JSCoreInjector] Failed to load jscore-core.js")
            #endif
            return
        }
        context?.evaluateScript(script)
    }

    func inject(script: String, key: String) {
        context?.evaluateScript(script)
    }
}

// MARK: - Inject Methods

public extension JSCoreInjector {
    func inject(path: String, plugin: @escaping () -> Void) {
        let f: (Args0) -> Void = { _ in plugin() }
        _inject(path: path, plugin: f, argsCount: 0)
    }

    func inject<P0>(path: String, plugin: @escaping (P0) -> Void) where P0: Decodable {
        let f: (Args1<P0>) -> Void = {
            plugin(self.processCallback($0.arg0))
        }
        _inject(path: path, plugin: f, argsCount: 1)
    }

    func inject<P0, P1>(path: String, plugin: @escaping (P0, P1) -> Void) where P0: Decodable, P1: Decodable {
        let f: (Args2) -> Void = {
            plugin(self.processCallback($0.arg0),
                   self.processCallback($0.arg1))
        }
        _inject(path: path, plugin: f, argsCount: 2)
    }

    func inject<P0, P1, P2>(path: String, plugin: @escaping (P0, P1, P2) -> Void) where P0: Decodable, P1: Decodable, P2: Decodable {
        let f: (Args3) -> Void = {
            plugin(self.processCallback($0.arg0),
                   self.processCallback($0.arg1),
                   self.processCallback($0.arg2))
        }
        _inject(path: path, plugin: f, argsCount: 3)
    }

    func inject<P0, P1, P2, P3>(path: String, plugin: @escaping (P0, P1, P2, P3) -> Void) where P0: Decodable, P1: Decodable, P2: Decodable, P3: Decodable {
        let f: (Args4) -> Void = {
            plugin(self.processCallback($0.arg0),
                   self.processCallback($0.arg1),
                   self.processCallback($0.arg2),
                   self.processCallback($0.arg3))
        }
        _inject(path: path, plugin: f, argsCount: 4)
    }

    func inject<P0, P1, P2, P3, P4>(path: String, plugin: @escaping (P0, P1, P2, P3, P4) -> Void) where P0: Decodable, P1: Decodable, P2: Decodable, P3: Decodable, P4: Decodable {
        let f: (Args5) -> Void = {
            plugin(self.processCallback($0.arg0),
                   self.processCallback($0.arg1),
                   self.processCallback($0.arg2),
                   self.processCallback($0.arg3),
                   self.processCallback($0.arg4))
        }
        _inject(path: path, plugin: f, argsCount: 5)
    }

    func inject<P0, P1, P2, P3, P4, P5>(path: String, plugin: @escaping (P0, P1, P2, P3, P4, P5) -> Void) where P0: Decodable, P1: Decodable, P2: Decodable, P3: Decodable, P4: Decodable, P5: Decodable {
        let f: (Args6) -> Void = {
            plugin(self.processCallback($0.arg0),
                   self.processCallback($0.arg1),
                   self.processCallback($0.arg2),
                   self.processCallback($0.arg3),
                   self.processCallback($0.arg4),
                   self.processCallback($0.arg5))
        }
        _inject(path: path, plugin: f, argsCount: 6)
    }

    func inject<P0, P1, P2, P3, P4, P5, P6>(path: String, plugin: @escaping (P0, P1, P2, P3, P4, P5, P6) -> Void) where P0: Decodable, P1: Decodable, P2: Decodable, P3: Decodable, P4: Decodable, P5: Decodable, P6: Decodable {
        let f: (Args7) -> Void = {
            plugin(self.processCallback($0.arg0),
                   self.processCallback($0.arg1),
                   self.processCallback($0.arg2),
                   self.processCallback($0.arg3),
                   self.processCallback($0.arg4),
                   self.processCallback($0.arg5),
                   self.processCallback($0.arg6))
        }
        _inject(path: path, plugin: f, argsCount: 7)
    }

    func inject<P0, P1, P2, P3, P4, P5, P6, P7>(path: String, plugin: @escaping (P0, P1, P2, P3, P4, P5, P6, P7) -> Void) where P0: Decodable, P1: Decodable, P2: Decodable, P3: Decodable, P4: Decodable, P5: Decodable, P6: Decodable, P7: Decodable {
        let f: (Args8) -> Void = {
            plugin(self.processCallback($0.arg0),
                   self.processCallback($0.arg1),
                   self.processCallback($0.arg2),
                   self.processCallback($0.arg3),
                   self.processCallback($0.arg4),
                   self.processCallback($0.arg5),
                   self.processCallback($0.arg6),
                   self.processCallback($0.arg7))
        }
        _inject(path: path, plugin: f, argsCount: 8)
    }

    private func _inject<Arg: ArgsType>(path: String, plugin: @escaping (Arg) -> Void, argsCount: Int) {
        pluginMap[path] = JSCorePlugin(context: context, path: path, f: plugin)
        inject(script: scriptForPlugin(withPath: path, argsCount: argsCount), key: path)
    }

    func removePlugin(forPath path: String) {
        pluginMap[path] = nil
    }
}

// MARK: - Variable Injection

public extension JSCoreInjector {
    func inject<T: Encodable>(variable: T, name: String) throws {
        guard let json = try String(data: JSONEncoder().encode(variable), encoding: .utf8) else {
            throw NSError(domain: "SwiftJSBridge", code: -1, userInfo: [NSLocalizedDescriptionKey: "\(variable) cannot encode to json"])
        }
        inject(variableJSON: json, name: name)
    }

    func inject(variableJSON json: String, name: String) {
        let subNames = name.split(separator: ".").map(String.init)
        var scriptCode = ""
        var currentName = ""
        for index in subNames.indices {
            let subName = subNames[index]
            let nodeName = "\(currentName)\(subName)"
            if index == subNames.count - 1 {
                scriptCode += "globalThis.\(nodeName) = \(json)"
            } else {
                scriptCode += "if(globalThis.\(nodeName) == null){ globalThis.\(nodeName) = {} }\n"
            }
            currentName = "\(nodeName)."
        }
        context?.evaluateScript(scriptCode)
    }
}

// MARK: - JS Code Generator

extension JSCoreInjector {
    private func objectDefineJavascriptCode(path: String) -> String {
        return """
        if(\(path)==null){ \(path) = {} }
        """
    }

    private func functionDefineCode(path: String, argsCount: Int) -> String {
        if argsCount == 0 {
            return """
            if(globalThis.\(path)==null) { globalThis.\(path) = function() { globalThis.__bridge__.invoke('\(path)')} }
            """
        }

        let args = (0 ..< argsCount).map { "a\($0)" }.joined(separator: ",")
        return """
        if(globalThis.\(path)==null) { globalThis.\(path) = function(\(args)) { globalThis.__bridge__.invoke('\(path)', \(args))} }
        """
    }

    private func promiseFunctionDefineCode(path: String, argsCount: Int) -> String {
        if argsCount == 0 {
            return """
            if (globalThis.\(path) == null) {
                globalThis.\(path) = function() {
                    return new Promise((resolve, reject) => {
                        globalThis.__bridge__.invoke('\(path)', (result) => {
                            if (result.error != null) {
                                reject(result.error);
                            } else {
                                resolve(result.value);
                            }
                        })
                    })
                }
            }
            """
        }

        let args = (0 ..< argsCount).map { "a\($0)" }.joined(separator: ",")
        return """
        if (globalThis.\(path) == null) {
            globalThis.\(path) = function(\(args)) {
                return new Promise((resolve, reject) => {
                    globalThis.__bridge__.invoke('\(path)', \(args), (result) => {
                        if (result.error != null) {
                            reject(result.error);
                        } else {
                            resolve(result.value);
                        }
                    })
                })
            }
        }
        """
    }

    func scriptForPlugin(withPath path: String, argsCount: Int, isPromise: Bool = false) -> String {
        let array = path.components(separatedBy: ".")
        let count = array.count - 1
        var pathTmp = "globalThis"
        var code = ""
        var index = 0
        while index < count {
            pathTmp += ".\(array[index])"
            code += objectDefineJavascriptCode(path: pathTmp)
            index += 1
        }
        if isPromise {
            code += promiseFunctionDefineCode(path: path, argsCount: argsCount)
        } else {
            code += functionDefineCode(path: path, argsCount: argsCount)
        }
        return code
    }
}

// MARK: - Invoke JS Callback Function

extension JSCoreInjector {
    func processCallback<P: Decodable>(_ arg: P) -> P {
        return arg
    }
}

// MARK: - Cleanup

public extension JSCoreInjector {
    func cleanup() {
        timerManager.invalidateAll()
        pluginMap.removeAll()
    }
}
