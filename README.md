# dexcom-swift

Swift clients for CGM sharing APIs: the Dexcom Share API ([pydexcom](https://github.com/gagebenne/pydexcom) in Swift, basically) and the unofficial LibreLinkUp API for FreeStyle Libre sensors. Deploy using [dexcom-vapor](https://github.com/kylebshr/dexcom-vapor).

The package vends three libraries:

| Library | Purpose |
|---------|---------|
| `Dexcom` | Dexcom Share API client |
| `Libre` | LibreLinkUp API client |
| `CGMKit` | Shared vendor-neutral types (`GlucoseReading`, `TrendDirection`, `GlucoseFormatter`) |

`Dexcom` and `Libre` both re-export `CGMKit`, so importing either is enough. Both clients return the same `GlucoseReading` type, so everything downstream of the client is vendor-agnostic.

## Dexcom

```swift
import Dexcom

let client = DexcomClient(
    username: "user@example.com",
    password: "password",
    accountLocation: .usa
)

// Cache these to skip authentication on future launches, then pass them to
// init(username:password:existingAccountID:existingSessionID:accountLocation:).
let (accountID, sessionID) = try await client.createSession()

let readings = try await client.getGlucoseReadings()
let latest = try await client.getLatestGlucoseReading()
```

Requires a Dexcom Share account with at least one follower.

## Libre

```swift
import Libre

let client = LibreClient(
    email: "user@example.com",
    password: "password"
)

// Persist this (it's Codable) to skip logging in on future launches, then
// pass it back via init(email:password:existingAuthentication:...).
// Tokens are long-lived, typically months.
let authentication = try await client.createSession()

// ~12 hours of history at 15-minute granularity, plus the latest reading.
let readings = try await client.getGlucoseReadings()
let latest = try await client.getLatestGlucoseReading()
```

Readings come from LibreLinkUp's sharing feature, so the credentials are for a [LibreLinkUp](https://www.librelinkup.com) account that follows the patient — to read your own data, create a LibreLinkUp account and invite it from the Libre app. If the account follows multiple patients, list them with `getConnections()` and pass the chosen `patientID` to the client.

Notes on the LibreLinkUp API:

- It's unofficial and version-gated: every request sends a `version` header, and Abbott occasionally rejects old versions. Pass a newer `version` to `LibreClient(email:password:version:)` if the default stops working.
- Regional accounts are handled automatically — logging in follows the API's regional redirect, and the resolved region is stored on the returned `LibreAuthentication`.
- Updated terms-of-use and privacy-policy prompts are accepted automatically during login.

## Formatting

```swift
import CGMKit  // or Dexcom, or Libre

reading.value.formatted(.glucose(.mgdl))   // "104"
reading.value.formatted(.glucose(.mmolL))  // "5.8"
```

Out-of-range readings (below 40 or above 400 mg/dL) format as "Low"/"Hi" by default; pass `usesOutOfRangeText: false` for numbers.
