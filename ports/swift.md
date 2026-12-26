# ORDA for Swift: API sketch (not implemented)

Module `Orda`. Foundation only. Look at 4D's own `ios-QMobileAPI` first; check its licence before reusing any of it.

```swift
let db = try await Connection(url: url, credentials: ["name": "Henry", "password": password], session: KeychainSession())
let st = try db.prepare("Employee", "salary > :min", columns: ["ID", "lastName", "employer.name"], order: "lastName")
for try await row in try await st.execute(["min": 20000]) {
    print(try row.get("lastName", as: String.self))
}
```

- `Connection` is an `actor`, so one session is never used by two requests that depend on order.
- Turn off `httpShouldSetCookies` in `URLSessionConfiguration`; the client manages the cookie.
- On Apple devices keep the session in the Keychain, not in a file.
- Rows are an `AsyncSequence`. A `break` cannot await, so release the entity set in a detached task.
- Percent-encode by hand: `URLComponents` leaves some characters unescaped that the vectors expect to be escaped.
- `JSONEncoder` does not produce `\u0027`; replace quotes as the vectors require.
