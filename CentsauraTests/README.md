# CentsauraTests

This folder is NOT part of any Xcode target yet (the project has no test
target). The tests still run — `RepCountingEngineCLITests.swift` is a
self-contained assertion harness:

```sh
swiftc -o /tmp/reptest Centsaura/RepCountingEngine.swift CentsauraTests/RepCountingEngineCLITests.swift && /tmp/reptest
```

Run it from the repo root after any change to `RepCountingEngine.swift`.
If you add a unit-test target in Xcode later, port these asserts to XCTest
and add this folder to that target.
