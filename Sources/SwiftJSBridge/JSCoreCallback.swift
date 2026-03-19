//
//  JSCoreCallback.swift
//  SwiftJSBridge
//
//  Created by Claude on 2026/3/19.
//

import Foundation
import JavaScriptCore

// MARK: - Encodable Helper

private extension Encodable {
    func toJSONData() throws -> Data {
        return try JSONEncoder().encode(self)
    }
}

// MARK: - JSCoreCallback

public final class JSCoreCallback: Decodable, @unchecked Sendable {
    private enum CodingKeys: String, CodingKey {
        case id
    }

    let id: String
    weak var context: JSContext?

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        context = decoder.userInfo[.jsContext] as? JSContext
    }

    public func invoke(_ args: Encodable...) {
        _invoke(args: args)
    }

    public func callAsFunction(_ args: Encodable...) {
        _invoke(args: args)
    }

    private func _invoke(args: [Encodable]) {
        guard let context else { return }
        do {
            let params = try args.map { try encodeArgToString($0) }.joined(separator: ", ")
            let source: String
            if !params.isEmpty {
                source = "globalThis.__bridge__.CBDispatcher.invoke('\(id)', \(params))"
            } else {
                source = "globalThis.__bridge__.CBDispatcher.invoke('\(id)')"
            }
            if Thread.current.isMainThread {
                context.evaluateScript(source)
            } else {
                DispatchQueue.main.async { [context] in
                    context.evaluateScript(source)
                }
            }
        } catch {
            #if DEBUG
            print("🍎 [JSCoreCallback] Cannot invoke callback(\(id)) with args: \(args), error: \(error)")
            #endif
        }
    }

    func encodeArgToString(_ arg: Encodable) throws -> String {
        guard let json = try String(data: arg.toJSONData(), encoding: .utf8) else {
            throw NSError(domain: "SwiftJSBridge.Callback", code: -1, userInfo: [NSLocalizedDescriptionKey: "JSONEncodingError"])
        }
        return json
    }

    public func invoke(script args: String) {
        guard let context else { return }
        let source = "globalThis.__bridge__.CBDispatcher.invoke('\(id)', \(args))"
        if Thread.current.isMainThread {
            context.evaluateScript(source)
        } else {
            DispatchQueue.main.async { [context] in
                context.evaluateScript(source)
            }
        }
    }

    deinit {
        let source = "globalThis.__bridge__.CBDispatcher.remove('\(id)')"
        guard let context else { return }
        if Thread.current.isMainThread {
            context.evaluateScript(source)
        } else {
            DispatchQueue.main.async { [context] in
                context.evaluateScript(source)
            }
        }
    }
}

// MARK: - CodingUserInfoKey

public extension CodingUserInfoKey {
    static let jsContext = CodingUserInfoKey(rawValue: "__jsContext__.weak")!
}

// MARK: - ArgsType

protocol ArgsType: Decodable {}

struct Args0: Decodable, ArgsType {}

struct Args1<P0: Decodable>: Decodable, ArgsType {
    var arg0: P0
}

struct Args2<P0: Decodable, P1: Decodable>: Decodable, ArgsType {
    var arg0: P0
    var arg1: P1
}

struct Args3<P0: Decodable, P1: Decodable, P2: Decodable>: Decodable, ArgsType {
    var arg0: P0
    var arg1: P1
    var arg2: P2
}

struct Args4<P0: Decodable, P1: Decodable, P2: Decodable, P3: Decodable>: Decodable, ArgsType {
    var arg0: P0
    var arg1: P1
    var arg2: P2
    var arg3: P3
}

struct Args5<P0: Decodable, P1: Decodable, P2: Decodable, P3: Decodable, P4: Decodable>: Decodable, ArgsType {
    var arg0: P0
    var arg1: P1
    var arg2: P2
    var arg3: P3
    var arg4: P4
}

struct Args6<P0: Decodable, P1: Decodable, P2: Decodable, P3: Decodable, P4: Decodable, P5: Decodable>: Decodable, ArgsType {
    var arg0: P0
    var arg1: P1
    var arg2: P2
    var arg3: P3
    var arg4: P4
    var arg5: P5
}

struct Args7<P0: Decodable, P1: Decodable, P2: Decodable, P3: Decodable, P4: Decodable, P5: Decodable, P6: Decodable>: Decodable, ArgsType {
    var arg0: P0
    var arg1: P1
    var arg2: P2
    var arg3: P3
    var arg4: P4
    var arg5: P5
    var arg6: P6
}

struct Args8<P0: Decodable, P1: Decodable, P2: Decodable, P3: Decodable, P4: Decodable, P5: Decodable, P6: Decodable, P7: Decodable>: Decodable, ArgsType {
    var arg0: P0
    var arg1: P1
    var arg2: P2
    var arg3: P3
    var arg4: P4
    var arg5: P5
    var arg6: P6
    var arg7: P7
}

// MARK: - Optional Protocol

protocol _OptionalProtocol: ExpressibleByNilLiteral {}
extension Optional: _OptionalProtocol {}

// MARK: - CodingKeys & Decoding

private enum ArgCodingKeys: String, CodingKey {
    case arg0, arg1, arg2, arg3, arg4, arg5, arg6, arg7
}

private extension KeyedDecodingContainer {
    func maybeOptionalDecode<T: Decodable>(_ type: T.Type, forKey key: Key) throws -> T {
        if let optional = T.self as? _OptionalProtocol.Type {
            return try decodeIfPresent(T.self, forKey: key) ?? (optional.init(nilLiteral: ()) as! T)
        } else {
            return try decode(T.self, forKey: key)
        }
    }
}

extension Args1 {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: ArgCodingKeys.self)
        arg0 = try container.maybeOptionalDecode(P0.self, forKey: .arg0)
    }
}

extension Args2 {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: ArgCodingKeys.self)
        arg0 = try container.maybeOptionalDecode(P0.self, forKey: .arg0)
        arg1 = try container.maybeOptionalDecode(P1.self, forKey: .arg1)
    }
}

extension Args3 {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: ArgCodingKeys.self)
        arg0 = try container.maybeOptionalDecode(P0.self, forKey: .arg0)
        arg1 = try container.maybeOptionalDecode(P1.self, forKey: .arg1)
        arg2 = try container.maybeOptionalDecode(P2.self, forKey: .arg2)
    }
}

extension Args4 {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: ArgCodingKeys.self)
        arg0 = try container.maybeOptionalDecode(P0.self, forKey: .arg0)
        arg1 = try container.maybeOptionalDecode(P1.self, forKey: .arg1)
        arg2 = try container.maybeOptionalDecode(P2.self, forKey: .arg2)
        arg3 = try container.maybeOptionalDecode(P3.self, forKey: .arg3)
    }
}

extension Args5 {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: ArgCodingKeys.self)
        arg0 = try container.maybeOptionalDecode(P0.self, forKey: .arg0)
        arg1 = try container.maybeOptionalDecode(P1.self, forKey: .arg1)
        arg2 = try container.maybeOptionalDecode(P2.self, forKey: .arg2)
        arg3 = try container.maybeOptionalDecode(P3.self, forKey: .arg3)
        arg4 = try container.maybeOptionalDecode(P4.self, forKey: .arg4)
    }
}

extension Args6 {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: ArgCodingKeys.self)
        arg0 = try container.maybeOptionalDecode(P0.self, forKey: .arg0)
        arg1 = try container.maybeOptionalDecode(P1.self, forKey: .arg1)
        arg2 = try container.maybeOptionalDecode(P2.self, forKey: .arg2)
        arg3 = try container.maybeOptionalDecode(P3.self, forKey: .arg3)
        arg4 = try container.maybeOptionalDecode(P4.self, forKey: .arg4)
        arg5 = try container.maybeOptionalDecode(P5.self, forKey: .arg5)
    }
}

extension Args7 {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: ArgCodingKeys.self)
        arg0 = try container.maybeOptionalDecode(P0.self, forKey: .arg0)
        arg1 = try container.maybeOptionalDecode(P1.self, forKey: .arg1)
        arg2 = try container.maybeOptionalDecode(P2.self, forKey: .arg2)
        arg3 = try container.maybeOptionalDecode(P3.self, forKey: .arg3)
        arg4 = try container.maybeOptionalDecode(P4.self, forKey: .arg4)
        arg5 = try container.maybeOptionalDecode(P5.self, forKey: .arg5)
        arg6 = try container.maybeOptionalDecode(P6.self, forKey: .arg6)
    }
}

extension Args8 {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: ArgCodingKeys.self)
        arg0 = try container.maybeOptionalDecode(P0.self, forKey: .arg0)
        arg1 = try container.maybeOptionalDecode(P1.self, forKey: .arg1)
        arg2 = try container.maybeOptionalDecode(P2.self, forKey: .arg2)
        arg3 = try container.maybeOptionalDecode(P3.self, forKey: .arg3)
        arg4 = try container.maybeOptionalDecode(P4.self, forKey: .arg4)
        arg5 = try container.maybeOptionalDecode(P5.self, forKey: .arg5)
        arg6 = try container.maybeOptionalDecode(P6.self, forKey: .arg6)
        arg7 = try container.maybeOptionalDecode(P7.self, forKey: .arg7)
    }
}
