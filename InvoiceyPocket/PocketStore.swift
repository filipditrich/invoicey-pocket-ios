import SwiftUI
import UserNotifications

@MainActor
final class PocketStore: ObservableObject {
    @Published var isRestoring = true
    @Published var isPairing = false
    @Published var isBusy = false
    @Published var isSignedIn = false
    @Published var errorMessage: String?
    @Published var activeCollection: ActiveCollection?
    @Published var recent: [PaymentRequestSummary] = []
    @Published var invoices: [CollectibleInvoice] = []
    @Published var notifications: [InboxNotification] = []
    @Published var device: DeviceProfile?
    @Published var selectedTab: PocketTab = .receive
    @Published var screenshotAmount: String?
    @Published var screenshotMessage: String?

    enum PocketTab: Hashable { case receive, recent, inbox, settings }

    private let api = PocketAPI()
    private var token: String?
    private var watchTask: Task<Void, Never>?

    func restoreSession() async {
        if applyScreenshotFixturesIfNeeded() { return }
        defer { isRestoring = false }
        guard let saved = Keychain.loadToken() else { return }
        token = saved
        do {
            let me: MeResponse = try await api.call(Operation(op: "me"), token: saved)
            device = me.device
            isSignedIn = true
            await refreshAll()
            await requestNotifications()
        } catch {
            if Self.isUnauthorized(error) {
                Keychain.deleteToken()
                token = nil
                device = nil
            } else {
                isSignedIn = true
                errorMessage = error.localizedDescription
            }
        }
    }

    func pair() async {
        isPairing = true
        defer { isPairing = false }
        do {
            let newToken = try await api.pair()
            Keychain.saveToken(newToken)
            token = newToken
            isSignedIn = true
            await loadProfile()
            await refreshAll()
            await requestNotifications()
        } catch { errorMessage = error.localizedDescription }
    }

    func signOut() {
        watchTask?.cancel()
        Keychain.deleteToken()
        token = nil
        isSignedIn = false
        device = nil
        recent = []
        invoices = []
        notifications = []
    }

    func createRequest(amount: String, message: String) async {
        guard let token else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            let response: PaymentCollectionResponse = try await api.call(
                Operation(op: "payment_requests.create", amount: amount, message: message.isEmpty ? nil : message),
                token: token
            )
            guard let collection = response.collection else { throw PocketAPIError.invalidResponse }
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            activeCollection = .request(collection)
            startWatching()
            await loadRecent()
        } catch { errorMessage = error.localizedDescription }
    }

    func collect(invoice: CollectibleInvoice) async {
        guard let token else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            let response: InvoiceCollectionResponse = try await api.call(
                Operation(op: "invoices.collect", invoiceId: invoice.id), token: token
            )
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            activeCollection = .invoice(response.collection)
            startWatching()
        } catch { errorMessage = error.localizedDescription }
    }

    func closeCollection() {
        watchTask?.cancel()
        activeCollection = nil
    }

    func refreshAll() async {
        await loadRecent()
        await loadInvoices()
        await loadNotifications()
    }

    func registerPushToken(_ deviceToken: String) async {
        guard let token else { return }
        let environment = _isDebugAssertConfiguration() ? "sandbox" : "production"
        let _: RegisteredResponse? = try? await api.call(
            Operation(op: "device.register_push", token: deviceToken, environment: environment),
            token: token
        )
    }

    func openRequest(id: String) async {
        guard let token else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            let response: PaymentCollectionResponse = try await api.call(
                Operation(op: "payment_requests.get", requestId: id), token: token
            )
            guard let collection = response.collection else { throw PocketAPIError.invalidResponse }
            activeCollection = .request(collection)
            if !collection.settled { startWatching() }
        } catch { errorMessage = error.localizedDescription }
    }

    func openNotification(_ notification: InboxNotification) async {
        await markRead(notification)
        if let id = requestId(fromActionPath: notification.actionPath) {
            await openRequest(id: id)
        }
    }

    func markRead(_ notification: InboxNotification) async {
        guard let token, notification.readAt == nil else { return }
        let _: UpdatedResponse? = try? await api.call(
            Operation(op: "notifications.read", notificationId: notification.id), token: token
        )
        await loadNotifications()
    }

    func open(url: URL) {
        guard url.scheme == "invoicey-pocket" else { return }
    }

    private func requestNotifications() async {
        let center = UNUserNotificationCenter.current()
        if (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) == true {
            UIApplication.shared.registerForRemoteNotifications()
        }
    }

    private func loadProfile() async {
        guard let token else { return }
        do {
            let me: MeResponse = try await api.call(Operation(op: "me"), token: token)
            device = me.device
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func loadRecent() async {
        guard let token else { return }
        do {
            let response: RequestsResponse = try await api.call(
                Operation(op: "payment_requests.list", limit: 30), token: token
            )
            recent = response.requests
        } catch { errorMessage = error.localizedDescription }
    }

    private func loadInvoices() async {
        guard let token else { return }
        do {
            let response: InvoicesResponse = try await api.call(
                Operation(op: "invoices.list_unpaid", limit: 30), token: token
            )
            invoices = response.invoices
        } catch { errorMessage = error.localizedDescription }
    }

    private func loadNotifications() async {
        guard let token else { return }
        do {
            let response: NotificationsResponse = try await api.call(
                Operation(op: "notifications.list", limit: 50), token: token
            )
            notifications = response.notifications
        } catch { errorMessage = error.localizedDescription }
    }

    private func startWatching() {
        watchTask?.cancel()
        watchTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(3))
                guard let self, let token = self.token, let collection = self.activeCollection else { return }
                do {
                    let updated: ActiveCollection
                    switch collection {
                    case .request(let request):
                        let response: PaymentWatchResponse = try await self.api.call(
                            Operation(op: "payment_requests.watch", requestId: request.id), token: token
                        )
                        updated = .request(response.collection)
                    case .invoice(let invoice):
                        let response: InvoiceWatchResponse = try await self.api.call(
                            Operation(op: "invoices.watch", invoiceId: invoice.id), token: token
                        )
                        updated = .invoice(response.collection)
                    }
                    let becameSettled = !collection.settled && updated.settled
                    self.activeCollection = updated
                    if becameSettled {
                        UINotificationFeedbackGenerator().notificationOccurred(.success)
                        await self.refreshAll()
                        return
                    }
                } catch {
                    self.errorMessage = error.localizedDescription
                }
            }
        }
    }

    func applyScreenshotFixturesIfNeeded() -> Bool {
        let arguments = ProcessInfo.processInfo.arguments
        guard arguments.contains("-screenshots") else { return false }
        isRestoring = false
        errorMessage = nil
        let screen = arguments
            .first { $0.hasPrefix("-screen=") }?
            .split(separator: "=").last
            .map(String.init) ?? "receive"
        applyScreenshot(screen)
        return true
    }

    private func applyScreenshot(_ screen: String) {
        let sample = ScreenshotSample.self
        device = DeviceProfile(id: "device", userId: "user", workspaceId: "workspace", name: "Filipův iPhone")
        invoices = sample.invoices
        recent = sample.recent
        notifications = sample.notifications
        screenshotAmount = "2500"
        screenshotMessage = "Workshop"
        switch screen {
        case "welcome":
            isSignedIn = false
        case "history":
            isSignedIn = true
            selectedTab = .recent
        case "inbox":
            isSignedIn = true
            selectedTab = .inbox
        case "settings":
            isSignedIn = true
            selectedTab = .settings
        case "collection":
            isSignedIn = true
            selectedTab = .receive
            activeCollection = .request(sample.unpaid)
        case "paid":
            isSignedIn = true
            selectedTab = .receive
            activeCollection = .request(sample.paid)
        default:
            isSignedIn = true
            selectedTab = .receive
        }
    }
}

private struct MeResponse: Decodable { let device: DeviceProfile }
private struct PaymentCollectionResponse: Decodable { let collection: PaymentCollection? }
private struct InvoiceCollectionResponse: Decodable { let collection: InvoiceCollection }
private struct RequestsResponse: Decodable { let requests: [PaymentRequestSummary] }
private struct InvoicesResponse: Decodable { let invoices: [CollectibleInvoice] }
private struct NotificationsResponse: Decodable { let notifications: [InboxNotification] }
private struct RegisteredResponse: Decodable { let registered: Bool }
private struct UpdatedResponse: Decodable { let updated: Bool }
private struct PaymentWatchResponse: Decodable { let collection: PaymentCollection }
private struct InvoiceWatchResponse: Decodable { let collection: InvoiceCollection }

extension PocketStore {
    fileprivate static func isUnauthorized(_ error: Error) -> Bool {
        if case PocketAPIError.server(let message) = error {
            return message.contains("Relace vypršela")
        }
        return false
    }
}

private enum ScreenshotSample {
    static let unpaid = PaymentCollection(
        requestId: "shot-unpaid",
        publicToken: "workshop",
        title: "Workshop",
        currency: "CZK",
        accountNumber: "2000145399/0800",
        iban: "CZ6508000000192000145399",
        variableSymbol: "2026091101",
        requestedAmount: "2500.00",
        paidAmount: "0.00",
        outstandingAmount: "2500.00",
        settled: false,
        paymentState: "unpaid",
        qrPayload: "SPD*1.0*ACC:CZ6508000000192000145399*AM:2500.00*CC:CZK*X-VS:2026091101*MSG:Workshop",
        issuerName: "Invoicey s.r.o.",
        publicUrl: "https://invoicey.app/pay/workshop"
    )

    static let paid = PaymentCollection(
        requestId: "shot-paid",
        publicToken: "workshop",
        title: "Workshop",
        currency: "CZK",
        accountNumber: "2000145399/0800",
        iban: "CZ6508000000192000145399",
        variableSymbol: "2026091101",
        requestedAmount: "2500.00",
        paidAmount: "2500.00",
        outstandingAmount: "0.00",
        settled: true,
        paymentState: "paid",
        qrPayload: "SPD*1.0*ACC:CZ6508000000192000145399*AM:2500.00*CC:CZK*X-VS:2026091101*MSG:Workshop",
        issuerName: "Invoicey s.r.o.",
        publicUrl: "https://invoicey.app/pay/workshop"
    )

    static let invoices = [
        CollectibleInvoice(
            invoiceId: "inv-1",
            number: "2026-014",
            clientName: "Studio Kometa",
            requestedAmount: "12500.00",
            paidAmount: "0.00",
            outstandingAmount: "12500.00",
            dueDate: "2026-09-20"
        )
    ]

    static let recent = [
        PaymentRequestSummary(
            id: "shot-paid",
            amount: "2500.00",
            paidAmount: "2500.00",
            currency: "CZK",
            message: "Workshop",
            variableSymbol: "2026091101",
            status: "settled",
            publicUrl: "https://invoicey.app/pay/workshop",
            createdAt: "2026-09-10T09:00:00Z",
            settledAt: "2026-09-10T09:08:00Z"
        ),
        PaymentRequestSummary(
            id: "shot-open",
            amount: "800.00",
            paidAmount: "0.00",
            currency: "CZK",
            message: "Konzultace",
            variableSymbol: "2026091002",
            status: "open",
            publicUrl: "https://invoicey.app/pay/consult",
            createdAt: "2026-09-11T08:00:00Z",
            settledAt: nil
        )
    ]

    static let notifications = [
        InboxNotification(
            id: "n1",
            title: "Platba přijata",
            body: "Přijato 2 500,00 Kč za Workshop.",
            actionPath: "/payments/requests/shot-paid",
            category: "payment_received",
            readAt: nil,
            createdAt: "2026-09-10T09:08:00Z"
        )
    ]
}
