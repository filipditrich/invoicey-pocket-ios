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

    private let api = PocketAPI()
    private var token: String?
    private var watchTask: Task<Void, Never>?

    func restoreSession() async {
        defer { isRestoring = false }
        guard let saved = Keychain.loadToken() else { return }
        token = saved
        do {
            let _: MeResponse = try await api.call(Operation(op: "me"), token: saved)
            isSignedIn = true
            await refreshAll()
            await requestNotifications()
        } catch {
            Keychain.deleteToken()
            token = nil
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
            await refreshAll()
            await requestNotifications()
        } catch { errorMessage = error.localizedDescription }
    }

    func signOut() {
        watchTask?.cancel()
        Keychain.deleteToken()
        token = nil
        isSignedIn = false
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
}

private struct Device: Decodable { let id: String }
private struct MeResponse: Decodable { let device: Device }
private struct PaymentCollectionResponse: Decodable { let collection: PaymentCollection? }
private struct InvoiceCollectionResponse: Decodable { let collection: InvoiceCollection }
private struct RequestsResponse: Decodable { let requests: [PaymentRequestSummary] }
private struct InvoicesResponse: Decodable { let invoices: [CollectibleInvoice] }
private struct NotificationsResponse: Decodable { let notifications: [InboxNotification] }
private struct RegisteredResponse: Decodable { let registered: Bool }
private struct UpdatedResponse: Decodable { let updated: Bool }
private struct PaymentWatchResponse: Decodable { let collection: PaymentCollection }
private struct InvoiceWatchResponse: Decodable { let collection: InvoiceCollection }
