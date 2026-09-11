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
    let dueDate: String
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
}

func formatCZK(_ amount: String) -> String {
    let number = Decimal(string: amount, locale: Locale(identifier: "en_US_POSIX")) ?? 0
    return number.formatted(.currency(code: "CZK").locale(Locale(identifier: "cs_CZ")))
}
