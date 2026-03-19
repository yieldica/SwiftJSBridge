//
//  JSContext+Extension.swift
//  SwiftJSBridge
//
//  Created by Claude on 2026/3/19.
//

import JavaScriptCore

private enum AssociatedKeys {
    static let injector = malloc(1)!
}

public extension JSContext {
    var injector: JSCoreInjector {
        get {
            if let injector = objc_getAssociatedObject(self, AssociatedKeys.injector) as? JSCoreInjector {
                return injector
            }
            let injector = JSCoreInjector(context: self)
            objc_setAssociatedObject(self, AssociatedKeys.injector, injector, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
            return injector
        }
        set {
            objc_setAssociatedObject(self, AssociatedKeys.injector, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }
    }
}
