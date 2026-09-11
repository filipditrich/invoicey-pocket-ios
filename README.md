<p align="center">
  <a href="https://invoicey.app">
    <img src="https://raw.githubusercontent.com/filipditrich/inveoiceyai/main/apps/web/public/brand/invoicey-lockup-on-light.svg" width="240" height="64" alt="Invoicey"/>
  </a>
</p>

<h1 align="center">Invoicey Pocket</h1>

<p align="center">
  <strong>Receive money in person with Invoicey.</strong>
</p>

<p align="center">
  Create a CZK payment request or collect an unpaid invoice, show its SPAYD QR, and get a live confirmation when Invoicey's bank reconciliation sees the money.
</p>

<p align="center">
  <a href="https://invoicey.app"><img src="https://img.shields.io/badge/product-invoicey.app-914522?style=for-the-badge" alt="Open Invoicey"/></a>
  <a href="https://github.com/filipditrich/inveoiceyai/blob/main/docs/specs/invoicey-pocket.md"><img src="https://img.shields.io/badge/docs-Invoicey%20Pocket-2A1810?style=for-the-badge" alt="Invoicey Pocket documentation"/></a>
  <a href="https://github.com/filipditrich/inveoiceyai"><img src="https://img.shields.io/badge/sibling-inveoiceyai-C4784A?style=for-the-badge" alt="Invoicey turborepo"/></a>
  <img src="https://img.shields.io/badge/iOS-17%2B-2A1810?style=for-the-badge" alt="iOS 17+"/>
</p>

<p align="center">
  <a href="#install">Install</a> ·
  <a href="#how-it-works">How it works</a> ·
  <a href="#what-you-get">What you get</a> ·
  <a href="#pair-this-iphone">Pair this iPhone</a> ·
  <a href="#local-development">Development</a> ·
  <a href="#license">License</a>
</p>

---

## Install

Invoicey Pocket is currently an internal iPhone build. Open `InvoiceyPocket.xcodeproj` in Xcode, choose the **InvoiceyPocket** scheme, select an iPhone or simulator, and run it.

TestFlight distribution and App Store assets live in `AppStore/`. If pairing, APNs, and the App Store Connect record already exist, ship a **private TestFlight** build (not the public App Store) with:

```bash
./scripts/apple-finish.sh
```

That stops after Internal Testing. Screenshots and listing copy in `AppStore/` are for a later public release; do not click Submit for Review.

To start from Apple Developer identifiers instead, run `./scripts/apple-release.sh`.

---

## How it works

Invoicey Pocket is a focused receive companion, not a second invoice editor. The Swift app lives here; pairing, payment requests, bank reconciliation, public payment links, and notification delivery live in the sibling [`filipditrich/inveoiceyai`](https://github.com/filipditrich/inveoiceyai) repository.

```mermaid
flowchart LR
    Phone["Invoicey Pocket"] -->|"paired device token"| API["invoicey.app/api/pocket"]
    API --> Request["payment request or invoice"]
    Request --> QR["SPAYD QR + public link"]
    Bank["Fio / MONETA"] --> Ledger["Invoicey reconciliation"]
    Ledger -->|"settled"| API
    API -->|"watch + APNs"| Phone
```

Pocket polls Invoicey's shared watch endpoint while a collection screen is open. It never talks to a bank directly and never claims payment from a client-side signal alone.

---

## What you get

| Capability | Detail |
| ---------- | ------ |
| **Quick receive** | Enter a CZK amount and optional note, then present a full-screen SPAYD QR. |
| **Collect an invoice** | Choose an eligible issued, unpaid invoice connected to an active Fio or MONETA receiving account. |
| **Live confirmation** | The collection turns paid only after server-side ledger settlement; the phone adds a success haptic. |
| **Shareable request** | Standalone requests expose Invoicey's public payment link through the native share sheet. |
| **Recent requests** | Review recent collection requests and their current state. |
| **Notification inbox** | Durable in-app history with unread state, backed by the shared Invoicey notification engine. |
| **Push notifications** | APNs registration is built in; settlement notifications arrive when production APNs credentials are configured. |
| **Secure pairing** | RFC 7636 PKCE, a one-use five-minute grant, and a device token stored in Keychain. |

Phase one is intentionally receive-only: no payment initiation, payer identity claim, bank credentials, Bluetooth, NFC, or nearby discovery.

---

## Pair this iPhone

1. Run Invoicey Pocket and tap **Připojit účet Invoicey**.
2. Sign in at [invoicey.app](https://invoicey.app) if needed.
3. Choose the workspace and approve **Connect this iPhone**.
4. Return to Pocket and create a request or choose an unpaid invoice.

Pairing always begins in the iPhone app. The callback is `invoicey-pocket://oauth`; the raw device token stays in the iOS Keychain and is never stored by the server.

---

## Documentation

| Doc | What it covers |
| --- | -------------- |
| [Invoicey Pocket specification](https://github.com/filipditrich/inveoiceyai/blob/main/docs/specs/invoicey-pocket.md) | Product loop, API, pairing, settlement, and phase-one boundaries |
| [Notification engine](https://github.com/filipditrich/inveoiceyai/blob/main/docs/specs/notifications.md) | Durable event outbox, APNs delivery, retries, and inbox history |
| [Native companion ADR](https://github.com/filipditrich/inveoiceyai/blob/main/docs/decisions/0053-invoicey-pocket-native-receive-companion.md) | Why Pocket is a native receive-only companion |
| [Invoicey](https://github.com/filipditrich/inveoiceyai) | Web product, Pocket API, bank ingestion, and reconciliation |

---

## Stack

SwiftUI · Swift 5 · iOS 17 · AuthenticationServices · CryptoKit · Keychain · APNs · Core Image QR. Bundle identifier `me.ditrich.invoicey.pocket`.

<details>
<summary>Repository map</summary>

```text
InvoiceyPocket/          SwiftUI app, pairing, API client, state, and UI
InvoiceyPocketTests/     Contract decoding and Czech formatting tests
project.yml              XcodeGen project definition
InvoiceyPocket.xcodeproj Generated Xcode project
```

</details>

## Local development

The app points to `https://invoicey.app` by default. Generate the project after editing `project.yml`, then build or test with Xcode.

```bash
brew install xcodegen
git clone https://github.com/filipditrich/invoicey-pocket-ios.git
cd invoicey-pocket-ios
xcodegen generate
open InvoiceyPocket.xcodeproj

xcodebuild \
  -project InvoiceyPocket.xcodeproj \
  -scheme InvoiceyPocket \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  test
```

Production push requires the matching App ID, signing profile, and APNs entitlement for team `72T6DX5YZU`. Server credentials belong in Invoicey's deployment environment, never in this repository.

---

## License

Source-available during private beta, same as [Invoicey](https://github.com/filipditrich/inveoiceyai). A public license lands when the product is generally available.
