# SwiftJSBridge

A JavaScriptCore bridge library for Swift, mirroring [SwiftWKBridge](https://github.com/AlfredInsight/SwiftWKBridge)'s API design but targeting `JSContext` instead of `WKWebView`.

Enables bidirectional communication between Swift and JavaScript running in a headless JavaScriptCore environment — no WebView required.

## Installation

### Swift Package Manager

```swift
dependencies: [
    .package(url: "https://github.com/yieldica/SwiftJSBridge.git", from: "1.0.0")
]
```

## Quick Start

```swift
import JavaScriptCore
import SwiftJSBridge

let context = JSContext()!

// Register a native function callable from JS
context.injector.inject(path: "app.greet") { (name: String) in
    print("Hello, \(name)!")
}

// Call it from JavaScript
context.evaluateScript("app.greet('World')")
// prints: Hello, World!
```

## Features

### Inject Native Functions (0–8 parameters)

```swift
context.injector.inject(path: "math.add") { (a: Int, b: Int) in
    print(a + b)
}

context.evaluateScript("math.add(1, 2)") // prints: 3
```

### Callbacks (JS → Native → JS)

```swift
context.injector.inject(path: "api.fetch") { (url: String, callback: JSCoreCallback) in
    let data = fetchData(from: url)
    callback.invoke(data) // sends result back to JS
}
```

```javascript
api.fetch("https://api.example.com", function(data) {
    console.log(data);
});
```

### Promises (async/await)

```swift
context.injector.inject(path: "api.getUser", plugin: { (id: String) async throws -> User in
    return try await userService.fetch(id)
})
```

```javascript
const user = await api.getUser("123");
console.log(user.name);
```

> **Note:** When the return type is `String`, use explicit `plugin:` label to avoid matching the `script:` overload.

### Variable Injection

```swift
try context.injector.inject(variable: "1.0.0", name: "app.version")
try context.injector.inject(variable: config, name: "app.config") // any Encodable
```

```javascript
console.log(app.version);     // "1.0.0"
console.log(app.config.debug); // true
```

### Subscript Syntax

```swift
context.injector["app.hello"] = { print("hello") }
context.injector["app.hello"] = nil as (() -> Void)?  // remove
```

### Callback+Execute (Call JS functions from Native)

```swift
context.injector.inject(path: "compute") { (callback: JSCoreCallback) in
    let result: Int = try callback.call(10, 20)
    print(result)
}
```

```javascript
compute(function(a, b) { return a + b; });
```

## Built-in Polyfills

JSContext only implements the ECMAScript specification. SwiftJSBridge automatically provides commonly needed Web APIs:

| API | Description |
|-----|-------------|
| `setTimeout` / `clearTimeout` | Delayed execution |
| `setInterval` / `clearInterval` | Repeated execution |
| `console.log/warn/error/info` | Logging (variadic args supported) |
| `atob` / `btoa` | Base64 encode/decode |
| `crypto.getRandomValues` | Secure random bytes |
| `TextEncoder` / `TextDecoder` | UTF-8 encode/decode |
| `URL` / `URLSearchParams` | URL parsing and query string manipulation |

## Architecture

```
SwiftJSBridge mirrors SwiftWKBridge:

SwiftWKBridge (WKWebView)        SwiftJSBridge (JSContext)
├── Injector                     ├── JSCoreInjector
├── Callback                     ├── JSCoreCallback
├── Plugin<Arg>                  ├── JSCorePlugin<Arg>
├── Injector+Promise             ├── JSCoreInjector+Promise
├── UserScriptManager            ├── (not needed)
├── CSSInjector                  ├── (not needed)
├── WKWebView+Extension          ├── JSContext+Extension
└── core.js                      └── jscore-core.js
```

### How it works

1. `jscore-core.js` sets up `globalThis.__bridge__` with value pool (VP) and callback dispatcher
2. `JSCoreInjector` generates JS function stubs and registers a native handler via `JSContext.setObject(_:forKeyedSubscript:)`
3. When JS calls a bridged function, arguments are serialized to JSON and dispatched to the native plugin
4. `JSCoreCallback` enables Native → JS communication by evaluating `__bridge__.CBDispatcher.invoke()`

## Requirements

- iOS 15.0+ / macOS 14.0+
- Swift 5.9+
- Zero external dependencies

## License

MIT
