import XCTest
@testable import InvoiceyPocket

final class InvoiceyPocketTests: XCTestCase {
    func testPaymentCollectionDecodesServerContract() throws {
        let data = Data(#"{"requestId":"00000000-0000-4000-8000-000000000001","publicToken":"abc","title":"Workshop","currency":"CZK","accountNumber":"1/2010","iban":"CZ0001","variableSymbol":"123","requestedAmount":"500.00","paidAmount":"0.00","outstandingAmount":"500.00","settled":false,"paymentState":"unpaid","qrPayload":"SPD*1.0*ACC:CZ0001","issuerName":"Invoicey","publicUrl":"https://invoicey.app/pay/abc"}"#.utf8)
        let value = try JSONDecoder().decode(PaymentCollection.self, from: data)
        XCTAssertEqual(value.outstandingAmount, "500.00")
        XCTAssertFalse(value.settled)
    }

    func testInvoiceCollectionDecodesAccountFields() throws {
        let data = Data(#"{"invoiceId":"00000000-0000-4000-8000-000000000002","number":"2026-001","clientName":"Acme","currency":"CZK","iban":"CZ6508000000192000145399","accountNumber":"2000145399/0800","variableSymbol":"2026001","requestedAmount":"1200.00","paidAmount":"0.00","outstandingAmount":"1200.00","settled":false,"paymentState":"unpaid","qrPayload":"SPD*1.0"}"#.utf8)
        let value = try JSONDecoder().decode(InvoiceCollection.self, from: data)
        XCTAssertEqual(value.iban, "CZ6508000000192000145399")
        XCTAssertEqual(spacedIBAN(value.iban), "CZ65 0800 0000 1920 0014 5399")
    }

    func testCzechAmountFormatting() {
        XCTAssertTrue(formatCZK("1250").contains("1 250"))
    }

    func testParseAmountAcceptsCzechComma() {
        XCTAssertEqual(parseAmount("1 250,50"), Decimal(string: "1250.50"))
        XCTAssertNil(parseAmount("0"))
        XCTAssertNil(parseAmount(""))
    }

    func testRequestIdFromNotificationPath() {
        XCTAssertEqual(
            requestId(fromActionPath: "/payments/requests/abc-123"),
            "abc-123"
        )
        XCTAssertNil(requestId(fromActionPath: "/invoices/abc-123"))
    }

    func testRequestStatusLabel() {
        XCTAssertEqual(requestStatusLabel("settled"), "Zaplaceno")
        XCTAssertEqual(requestStatusLabel("open"), "Čeká")
    }
}
