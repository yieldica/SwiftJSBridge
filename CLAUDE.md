# SwiftJSBridge

JavaScriptCore 桥接库，与 SwiftWKBridge 对等，用于在 JSContext 中实现 JS↔Native 双向通信。独立开源包，零业务依赖。

## 架构

```
JSCoreInjector          — 核心注入器，管理插件、生成 JS stub、分发消息
JSCoreCallback          — JS 回调对象（Decodable），通过 evaluateScript 回调 JS
JSCorePlugin<Arg>       — 插件容器，解码 JSON 参数并调用 Swift 闭包
jscore-core.js          — JS 端 __bridge__ 对象（VP 值池、CBDispatcher 回调派发）
JSCorePolyfills         — setTimeout/setInterval/console/atob/btoa/crypto/TextEncoder/URL
JSContext+Extension     — context.injector 关联对象
```

## 关键 API

```swift
// 注入函数（0-8 参数）
context.injector.inject(path: "tw.foo", plugin: { (a: String) in ... })

// Promise（async throws）
context.injector.inject(path: "tw.bar", plugin: { () async throws -> String in ... })

// 变量注入
try context.injector.inject(variable: value, name: "tw.config")

// Callback
context.injector.inject(path: "tw.baz") { (cb: JSCoreCallback) in cb.invoke("result") }
```

## 注意事项

- `inject(path:script:)` 和 `inject(path:plugin:)` 存在尾随闭包歧义。返回 String 的 async 闭包用显式 `plugin:` 标签
- JSContext 不在主线程，Callback._invoke 在非主线程时 dispatch 到 main
- TimerManager 是每个 injector 实例独立的，deinit 自动清理
- CodingUserInfoKey: `"__jsContext__.weak"`

## 构建与测试

```bash
cd SwiftJSBridge
swift build
swift test    # 95 个测试
```

## 平台

iOS 15+ / macOS 14+，零外部依赖。
