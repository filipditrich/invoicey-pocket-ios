import XCTest
@testable import InvoiceyPocket

final class InvoiceyPocketTests: XCTestCase {
    func testPaymentCollectionDecodesServerContract() throws {
        let data = Data(#"{"requestId":"00000000-0000-4000-8000-000000000001","publicToken":"abc","title":"Workshop","currency":"CZK","accountNumber":"1/2010","iban":"CZ0001","variableSymbol":"123","requestedAmount":"500.00","paidAmount":"0.00","outstandingAmount":"500.00","settled":false,"paymentState":"unpaid","qrPayload":"SPD*1.0*ACC:CZ0001","issuerName":"Invoicey","publicUrl":"https://invoicey.app/pay/abc"}"#.utf8)
        let value = try JSONDecoder().decode(PaymentCollection.self, from: data)
        XCTAssertEqual(value.outstandingAmount, "500.00")
        XCTAssertFalse(value.settled)
    }

    func testCzechAmountFormatting() {
        XCTAssertTrue(formatCZK("1250").contains("1 250"))
    }
}
