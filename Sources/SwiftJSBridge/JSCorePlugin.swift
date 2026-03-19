//
//  JSCorePlugin.swift
//  SwiftJSBridge
//
//  Created by Claude on 2026/3/19.
//

import Foundation
import JavaScriptCore

class AnyJSCorePlugin {
    func invoke(argString: String) {}
}

class JSCorePlugin<Arg: ArgsType>: AnyJSCorePlugin {
    private weak var context: JSContext?
    let f: (Arg) -> Void
    private let path: String

    init(context: JSContext?, path: String, f: @escaping (Arg) -> Void) {
        self.path = path
        self.context = context
        self.f = f
    }

    override func invoke(argString: String) {
        guard let data = argString.data(using: .utf8) else {
            #if DEBUG
            log(message: "🍎 [JSCorePlugin] Cannot invoke plugin(\(path)) with args: \(argString)")
            #endif
            return
        }
        do {
            let decoder = JSONDecoder()
            decoder.userInfo[.jsContext] = context
            let args = try decoder.decode(Arg.self, from: data)
            f(args)
        } catch {
            #if DEBUG
            log(message: "🍎 [JSCorePlugin] Cannot invoke plugin(\(path)) with args: \(argString), error: \(error)")
            #endif
        }
    }

    #if DEBUG
    private func log(message: String) {
        print(message)
        guard let context else { return }
        if let data = try? JSONEncoder().encode(message),
           let text = String(data: data, encoding: .utf8) {
            context.evaluateScript("console.error(\(text))")
        }
    }
    #endif
}
