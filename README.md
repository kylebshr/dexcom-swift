# dexcom-swift

Swift clients for CGM sharing APIs: the Dexcom Share API ([pydexcom](https://github.com/gagebenne/pydexcom) in Swift, basically) and the unofficial LibreLinkUp API for FreeStyle Libre sensors. Deploy using [dexcom-vapor](https://github.com/kylebshr/dexcom-vapor).

The package vends three libraries:

| Library | Purpose |
|---------|---------|
| `Dexcom` | Dexcom Share API client |
| `Libre` | LibreLinkUp API client |
| `CGMKit` | Shared vendor-neutral types |

`Dexcom` and `Libre` both re-export `CGMKit`, so importing either is enough.

Both clients share the same design: they return the same `GlucoseReading` type and conform to `GlucoseClient`, so everything downstream of the client is vendor-agnostic; each has a `Codable` session value (`DexcomSession` / `LibreSession`) to persist and pass back on the next launch; and an `onSessionChange` callback reports new sessions as they're created so persistence stays up to date. Sessions are recreated automatically when they're missing or rejected — but never in response to rate limiting or network failures, which re-authenticating can't fix.

## Dexcom

```swift
import Dexcom

let client = DexcomClient(
    username: "user@example.com",
    password: "password",
    existingSession: storedSession,  // from a previous onSessionChange
    accountLocation: .usa,
    onSessionChange: { storeSession($0) }
)

let readings = try await client.getGlucoseReadings()
let latest = try await client.getLatestGlucoseReading()
```

Requires a Dexcom Share account with at least one follower. New readings arrive every 5 minutes.

## Libre

```swift
import Libre

let client = LibreClient(
    email: "user@example.com",
    password: "password",
    existingSession: storedSession,  // from a previous onSessionChange
    onSessionChange: { storeSession($0) }
)

// ~12 hours of history at 15-minute granularity, plus the latest reading.
let readings = try await client.getGlucoseReadings()
let latest = try await client.getLatestGlucoseReading()
```

Readings come from LibreLinkUp's sharing feature, so the credentials are for a [LibreLinkUp](https://www.librelinkup.com) account that follows the patient — to read your own data, create a LibreLinkUp account and invite it from the Libre app. By default the account's first connection is used; if it follows multiple patients, list them with `getConnections()` and choose with `setPatientID(_:)` (the choice is persisted on `LibreSession`).

Notes on the LibreLinkUp API:

- It's unofficial and version-gated: every request sends a `version` header, and Abbott occasionally rejects old versions. Pass a newer `version` to the initializer if the default stops working.
- Regional accounts are handled automatically — logging in follows the API's regional redirect, and the resolved region is stored on the returned `LibreSession`.
- Updated terms-of-use and privacy-policy prompts are accepted automatically during login.

## CGMKit

`GlucoseReading` (value in mg/dL, trend, date), `TrendDirection`, and `GlucoseFormatter`:

```swift
reading.value.formatted(.glucose(.mgdl))   // "104"
reading.value.formatted(.glucose(.mmolL))  // "5.8"
```

Out-of-range readings (below 40 or above 400 mg/dL) format as "Low"/"Hi" by default; pass `usesOutOfRangeText: false` for numbers.

`GlucoseClient` is the vendor-neutral interface both clients conform to — write caching layers, mocks, and UI against it. `HTTPTransport` abstracts the network (with `URLSessionTransport` as the default) so requests can be stubbed in tests or routed through a proxy.
