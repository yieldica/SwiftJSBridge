//
//  JSCoreCallback+Execute.swift
//  SwiftJSBridge
//
//  Created by Claude on 2026/3/19.
//

import Foundation
import JavaScriptCore

public extension JSCoreCallback {
    // MARK: - Errors

    enum ExecuteError: LocalizedError {
        case contextNotAvailable
        case javaScriptReturnedNil(source: String)
        case javaScriptException(message: String, source: String)
        case unexpectedReturnType(expected: String, actual: String, valueDescription: String, source: String)
        case stringToDataFailed(stringPreview: String, source: String)
        case decodeFailed(underlying: Error, jsonPreview: String, source: String)

        public var errorDescription: String? {
            switch self {
            case .contextNotAvailable:
                return "JSCoreCallback.call failed: JSContext is not available."
            case let .javaScriptReturnedNil(source):
                return "JSCoreCallback.call failed: JavaScript returned nil/undefined/null. Source: \(source)"
            case let .javaScriptException(message, source):
                return "JSCoreCallback.call failed: JavaScript exception: \(message). Source: \(source)"
            case let .unexpectedReturnType(expected, actual, valueDescription, source):
                return """
                JSCoreCallback.call failed: unexpected JavaScript return type.
                Expected: \(expected)
                Actual: \(actual)
                Value: \(valueDescription)
                Source: \(source)
                """
            case let .stringToDataFailed(preview, source):
                return """
                JSCoreCallback.call failed: cannot convert returned String to UTF-8 data.
                String preview: \(preview)
                Source: \(source)
                """
            case let .decodeFailed(underlying, preview, source):
                return """
                JSCoreCallback.call failed: JSON decoding error: \(underlying).
                JSON preview: \(preview)
                Source: \(source)
                """
            }
        }
    }

    // MARK: - Public APIs

    func call(_ args: Encodable...) throws {
        _ = try _executeCore(args)
    }

    func call<T: Decodable>(_ args: Encodable...) throws -> T {
        let (result, source) = try _executeCore(args)

        guard !result.isUndefined, !result.isNull else {
            if let optionalType = T.self as? _OptionalProtocol.Type {
                return optionalType.init(nilLiteral: ()) as! T
            } else {
                throw ExecuteError.javaScriptReturnedNil(source: source)
            }
        }

        let json = try _requireJSONString(result: result, source: source)
        let data = try _requireUTF8Data(json: json, source: source)

        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            let preview = json.count > 500 ? String(json.prefix(500)) + "…" : json
            throw ExecuteError.decodeFailed(underlying: error, jsonPreview: preview, source: source)
        }
    }
}

// MARK: - Core + Helpers

private extension JSCoreCallback {
    func _executeCore(_ args: [Encodable]) throws -> (result: JSValue, source: String) {
        guard let context else { throw ExecuteError.contextNotAvailable }

        let params = try args.map { try encodeArgToString($0) }.joined(separator: ", ")
        // Call the JS function directly and JSON.stringify the result for Swift decoding
        let source: String
        if params.isEmpty {
            source = "JSON.stringify(globalThis.__bridge__.VP.get('\(id)').call(this))"
        } else {
            source = "JSON.stringify(globalThis.__bridge__.VP.get('\(id)').call(this, \(params)))"
        }

        if let exception = context.exception {
            context.exception = nil
        }

        guard let result = context.evaluateScript(source) else {
            if let exception = context.exception {
                let msg = exception.toString() ?? "Unknown error"
                context.exception = nil
                throw ExecuteError.javaScriptException(message: msg, source: source)
            }
            throw ExecuteError.javaScriptReturnedNil(source: source)
        }

        if let exception = context.exception {
            let msg = exception.toString() ?? "Unknown error"
            context.exception = nil
            throw ExecuteError.javaScriptException(message: msg, source: source)
        }

        return (result, source)
    }

    func _requireJSONString(result: JSValue, source: String) throws -> String {
        guard let json = result.toString(), json != "undefined" else {
            let desc = result.toString() ?? "nil"
            throw ExecuteError.unexpectedReturnType(
                expected: "String (JSON)",
                actual: String(describing: type(of: result)),
                valueDescription: desc,
                source: source
            )
        }
        return json
    }

    func _requireUTF8Data(json: String, source: String) throws -> Data {
        guard let data = json.data(using: .utf8) else {
            let preview = json.count > 300 ? String(json.prefix(300)) + "…" : json
            throw ExecuteError.stringToDataFailed(stringPreview: preview, source: source)
        }
        return data
    }
}
