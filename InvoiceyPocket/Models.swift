import Foundation

struct PaymentCollection: Codable, Identifiable, Hashable {
    var id: String { requestId }
    let requestId: String
    let publicToken: String
    let title: String
    let currency: String
    let accountNumber: String
    let iban: String
    let variableSymbol: String
    let requestedAmount: String
    let paidAmount: String
    let outstandingAmount: String
    let settled: Bool
    let paymentState: String
    let qrPayload: String
    let issuerName: String
    let publicUrl: String
}

struct InvoiceCollection: Codable, Identifiable, Hashable {
    var id: String { invoiceId }
    let invoiceId: String
    let number: String
    let clientName: String
    let currency: String
    let iban: String
    let accountNumber: String
    let variableSymbol: String
    let requestedAmount: String
    let paidAmount: String
    let outstandingAmount: String
    let settled: Bool
    let paymentState: String
    let qrPayload: String
}

struct PaymentRequestSummary: Codable, Identifiable, Hashable {
    let id: String
    let amount: String
    let paidAmount: String
    let currency: String
    let message: String?
    let variableSymbol: String
    let status: String
    let publicUrl: String
    let createdAt: String
    let settledAt: String?
}

struct CollectibleInvoice: Codable, Identifiable, Hashable {
    var id: String { invoiceId }
    let invoiceId: String
    let number: String
    let clientName: String
    let requestedAmount: String
    let paidAmount: String
    let outstandingAmount: String
    let dueDate: String?
}

struct InboxNotification: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let body: String
    let actionPath: String
    let category: String
    let readAt: String?
    let createdAt: String
}

enum ActiveCollection: Identifiable, Hashable {
    case request(PaymentCollection)
    case invoice(InvoiceCollection)

    var id: String {
        switch self { case .request(let value): value.id; case .invoice(let value): value.id }
    }
    var qrPayload: String {
        switch self { case .request(let value): value.qrPayload; case .invoice(let value): value.qrPayload }
    }
    var amount: String {
        switch self {
        case .request(let value): value.settled ? value.requestedAmount : value.outstandingAmount
        case .invoice(let value): value.settled ? value.requestedAmount : value.outstandingAmount
        }
    }
    var variableSymbol: String {
        switch self { case .request(let value): value.variableSymbol; case .invoice(let value): value.variableSymbol }
    }
    var settled: Bool {
        switch self { case .request(let value): value.settled; case .invoice(let value): value.settled }
    }
    var title: String {
        switch self {
        case .request(let value): value.title.isEmpty ? "Výzva k platbě" : value.title
        case .invoice(let value): "Faktura \(value.number)"
        }
    }
    var shareURL: URL? {
        guard case .request(let value) = self else { return nil }
        return URL(string: value.publicUrl)
    }
    var iban: String {
        switch self { case .request(let value): value.iban; case .invoice(let value): value.iban }
    }
    var accountNumber: String {
        switch self { case .request(let value): value.accountNumber; case .invoice(let value): value.accountNumber }
    }
    var requestedAmount: String {
        switch self { case .request(let value): value.requestedAmount; case .invoice(let value): value.requestedAmount }
    }
    var paymentState: String {
        switch self { case .request(let value): value.paymentState; case .invoice(let value): value.paymentState }
    }
    var subtitle: String {
        switch self {
        case .request(let value): value.issuerName
        case .invoice(let value): value.clientName
        }
    }
}

struct DeviceProfile: Decodable, Hashable {
    let id: String
    let userId: String?
    let workspaceId: String?
    let name: String?
}

func parseAmount(_ amount: String) -> Decimal? {
    let normalized = amount
        .replacingOccurrences(of: " ", with: "")
        .replacingOccurrences(of: ",", with: ".")
        .trimmingCharacters(in: .whitespacesAndNewlines)
    guard let value = Decimal(string: normalized, locale: Locale(identifier: "en_US_POSIX")), value > 0 else {
        return nil
    }
    return value
}

func formatCZK(_ amount: String) -> String {
    let number = Decimal(string: amount, locale: Locale(identifier: "en_US_POSIX")) ?? 0
    return number.formatted(.currency(code: "CZK").locale(Locale(identifier: "cs_CZ")))
}

func spacedIBAN(_ iban: String) -> String {
    let compact = iban.replacingOccurrences(of: " ", with: "")
    var parts: [String] = []
    var index = compact.startIndex
    while index < compact.endIndex {
        let end = compact.index(index, offsetBy: 4, limitedBy: compact.endIndex) ?? compact.endIndex
        parts.append(String(compact[index..<end]))
        index = end
    }
    return parts.joined(separator: " ")
}

func requestStatusLabel(_ status: String) -> String {
    switch status {
    case "settled": "Zaplaceno"
    case "partial": "Částečně"
    case "cancelled", "canceled": "Zrušeno"
    default: "Čeká"
    }
}

func formatDay(_ value: String) -> String {
    let iso = ISO8601DateFormatter()
    iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    let isoBasic = ISO8601DateFormatter()
    let day = DateFormatter()
    day.locale = Locale(identifier: "cs_CZ")
    day.dateStyle = .medium
    day.timeStyle = .none
    if let date = iso.date(from: value) ?? isoBasic.date(from: value) {
        return day.string(from: date)
    }
    if value.count >= 10 {
        let prefix = String(value.prefix(10))
        let parser = DateFormatter()
        parser.locale = Locale(identifier: "en_US_POSIX")
        parser.dateFormat = "yyyy-MM-dd"
        if let date = parser.date(from: prefix) {
            return day.string(from: date)
        }
    }
    return value
}

func requestId(fromActionPath path: String) -> String? {
    let parts = path.split(separator: "/").map(String.init)
    guard parts.count >= 2, parts[parts.count - 2] == "requests" else { return nil }
    let id = parts[parts.count - 1]
    return id.isEmpty ? nil : id
}
