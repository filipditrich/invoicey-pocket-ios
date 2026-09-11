# Invoicey Pocket

Native iPhone companion for receiving money with Invoicey. It creates or opens a CZK collection request, presents a SPAYD QR code, watches Invoicey's server-side Fio/MONETA reconciliation, and confirms settlement with live UI, haptics, and APNs.

Generate the Xcode project with `xcodegen generate`, then open `InvoiceyPocket.xcodeproj`. The production API origin is `https://invoicey.app`; authentication uses a single-use PKCE pairing grant and stores the resulting device token in the Keychain.
