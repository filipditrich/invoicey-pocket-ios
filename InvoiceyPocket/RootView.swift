import CoreImage.CIFilterBuiltins
import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: PocketStore

    var body: some View {
        Group {
            if store.isRestoring { ProgressView().controlSize(.large) }
            else if !store.isSignedIn { WelcomeView() }
            else { PocketTabs() }
        }
        .tint(Color(red: 0.18, green: 0.39, blue: 0.96))
        .alert("Něco se nepovedlo", isPresented: Binding(
            get: { store.errorMessage != nil },
            set: { if !$0 { store.errorMessage = nil } }
        )) { Button("OK", role: .cancel) {} } message: { Text(store.errorMessage ?? "") }
        .fullScreenCover(item: $store.activeCollection) { collection in
            CollectionView(initialCollection: collection)
        }
    }
}

private struct WelcomeView: View {
    @EnvironmentObject private var store: PocketStore
    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: "qrcode.viewfinder")
                .font(.system(size: 62, weight: .semibold))
                .foregroundStyle(.blue)
                .padding(24)
                .background(.blue.opacity(0.1), in: RoundedRectangle(cornerRadius: 28))
            VStack(spacing: 8) {
                Text("Invoicey Pocket").font(.largeTitle.bold())
                Text("Přijměte platbu osobně. QR, živé potvrzení a hotovo.")
                    .multilineTextAlignment(.center).foregroundStyle(.secondary)
            }
            Spacer()
            Button { Task { await store.pair() } } label: {
                HStack { Image(systemName: "person.crop.circle.badge.checkmark"); Text("Připojit účet Invoicey") }
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent).controlSize(.large).disabled(store.isPairing)
        }
        .padding(28)
    }
}

private struct PocketTabs: View {
    @EnvironmentObject private var store: PocketStore
    var body: some View {
        TabView {
            NavigationStack { ReceiveView() }
                .tabItem { Label("Přijmout", systemImage: "qrcode") }
            NavigationStack { RecentView() }
                .tabItem { Label("Historie", systemImage: "clock") }
            NavigationStack { InboxView() }
                .tabItem { Label("Oznámení", systemImage: "bell") }
                .badge(store.notifications.filter { $0.readAt == nil }.count)
        }
    }
}

private struct ReceiveView: View {
    @EnvironmentObject private var store: PocketStore
    @State private var amount = ""
    @State private var message = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(spacing: 14) {
                    TextField("0", text: $amount)
                        .font(.system(size: 48, weight: .bold, design: .rounded))
                        .keyboardType(.decimalPad).multilineTextAlignment(.center)
                    Text("Kč").font(.title3.weight(.semibold)).foregroundStyle(.secondary)
                    TextField("Za co platba je (volitelné)", text: $message)
                        .textFieldStyle(.roundedBorder)
                    Button("Vytvořit QR k platbě") {
                        Task { await store.createRequest(amount: amount.replacingOccurrences(of: ",", with: "."), message: message) }
                    }
                    .buttonStyle(.borderedProminent).controlSize(.large)
                    .frame(maxWidth: .infinity).disabled(Decimal(string: amount.replacingOccurrences(of: ",", with: ".")) == nil || store.isBusy)
                }
                .padding(20).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24))

                if !store.invoices.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Nebo nezaplacená faktura").font(.headline)
                        ForEach(store.invoices) { invoice in
                            Button { Task { await store.collect(invoice: invoice) } } label: {
                                HStack {
                                    VStack(alignment: .leading) {
                                        Text(invoice.clientName).fontWeight(.semibold)
                                        Text("Faktura \(invoice.number)").font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Text(formatCZK(invoice.outstandingAmount)).fontWeight(.semibold)
                                    Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                                }.contentShape(Rectangle())
                            }.buttonStyle(.plain).padding(.vertical, 5)
                        }
                    }
                }
            }.padding()
        }
        .navigationTitle("Přijmout peníze")
        .refreshable { await store.refreshAll() }
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Odpojit", role: .destructive) { store.signOut() } } }
    }
}

private struct CollectionView: View {
    @EnvironmentObject private var store: PocketStore
    let initialCollection: ActiveCollection
    private var collection: ActiveCollection { store.activeCollection ?? initialCollection }

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(colors: collection.settled ? [.green.opacity(0.9), .mint] : [.blue.opacity(0.92), .indigo], startPoint: .topLeading, endPoint: .bottomTrailing).ignoresSafeArea()
                VStack(spacing: 22) {
                    if collection.settled {
                        Image(systemName: "checkmark.circle.fill").font(.system(size: 96)).symbolRenderingMode(.palette).foregroundStyle(.white, .white.opacity(0.25))
                        Text("Zaplaceno").font(.system(size: 44, weight: .bold, design: .rounded)).foregroundStyle(.white)
                        Text(formatCZK(collection.amount)).font(.title2.bold()).foregroundStyle(.white.opacity(0.9))
                    } else {
                        Text(collection.title).font(.headline).foregroundStyle(.white.opacity(0.85))
                        Text(formatCZK(collection.amount)).font(.system(size: 42, weight: .bold, design: .rounded)).foregroundStyle(.white)
                        QRCodeView(payload: collection.qrPayload).frame(width: 270, height: 270).padding(18).background(.white, in: RoundedRectangle(cornerRadius: 28))
                        Text("VS \(collection.variableSymbol)").font(.headline.monospacedDigit()).foregroundStyle(.white)
                        Label("Čekám na platbu…", systemImage: "wave.3.right").foregroundStyle(.white.opacity(0.9))
                    }
                    if let url = collection.shareURL, !collection.settled {
                        ShareLink(item: url) { Label("Sdílet odkaz", systemImage: "square.and.arrow.up") }
                            .buttonStyle(.bordered).tint(.white).foregroundStyle(.white)
                    }
                }.padding()
            }
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Zavřít") { store.closeCollection() }.foregroundStyle(.white) } }
        }
        .interactiveDismissDisabled(!collection.settled)
    }
}

private struct QRCodeView: View {
    let payload: String
    private let context = CIContext()
    private let filter = CIFilter.qrCodeGenerator()
    var body: some View {
        if let image = image { Image(uiImage: image).interpolation(.none).resizable().scaledToFit() }
    }
    private var image: UIImage? {
        filter.message = Data(payload.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage, let cgImage = context.createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}

private struct RecentView: View {
    @EnvironmentObject private var store: PocketStore
    var body: some View {
        List(store.recent) { request in
            HStack {
                Image(systemName: request.status == "settled" ? "checkmark.circle.fill" : "clock.fill").foregroundStyle(request.status == "settled" ? .green : .orange)
                VStack(alignment: .leading) {
                    Text(request.message ?? "Výzva k platbě").fontWeight(.medium)
                    Text("VS \(request.variableSymbol)").font(.caption).foregroundStyle(.secondary)
                }
                Spacer(); Text(formatCZK(request.amount)).fontWeight(.semibold)
            }
        }.navigationTitle("Poslední výzvy").refreshable { await store.refreshAll() }
    }
}

private struct InboxView: View {
    @EnvironmentObject private var store: PocketStore
    var body: some View {
        List(store.notifications) { notification in
            Button { Task { await store.markRead(notification) } } label: {
                HStack(alignment: .top, spacing: 12) {
                    Circle().fill(notification.readAt == nil ? Color.blue : Color.clear).frame(width: 8, height: 8).padding(.top, 7)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(notification.title).fontWeight(notification.readAt == nil ? .semibold : .regular)
                        Text(notification.body).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
            }.buttonStyle(.plain)
        }.navigationTitle("Oznámení").refreshable { await store.refreshAll() }
    }
}
