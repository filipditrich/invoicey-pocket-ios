import SwiftUI
import UIKit
import UserNotifications

struct SettingsView: View {
    @EnvironmentObject private var store: PocketStore
    @State private var confirmSignOut = false
    @State private var notificationStatus: UNAuthorizationStatus = .notDetermined

    var body: some View {
        List {
            Section("Tento iPhone") {
                labeled("Zařízení", store.device?.name ?? UIDevice.current.name)
                labeled("Stav", "Připojeno k Invoicey")
            }
            Section("Oznámení") {
                labeled("Povolení", notificationLabel)
                if notificationStatus == .denied {
                    Button("Otevřít nastavení iOS") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                }
            }
            Section("Invoicey") {
                Link(destination: URL(string: "https://invoicey.app")!) {
                    Label("Otevřít invoicey.app", systemImage: "arrow.up.right")
                }
                Link(destination: URL(string: "https://invoicey.app/privacy")!) {
                    Label("Ochrana soukromí", systemImage: "hand.raised")
                }
                labeled("Verze", Bundle.main.infoDictionary.flatMap { $0["CFBundleShortVersionString"] as? String } ?? "1.0")
            }
            Section {
                Button("Odpojit účet", role: .destructive) { confirmSignOut = true }
            } footer: {
                Text("Odpojení smaže přístupový token z iPhonu. Výzvy a faktury zůstanou ve webové Invoicey.")
            }
        }
        .scrollContentBackground(.hidden)
        .background(Invoicey.canvas.ignoresSafeArea())
        .navigationTitle("Účet")
        .task { await refreshNotificationStatus() }
        .confirmationDialog("Odpojit tento iPhone od Invoicey?", isPresented: $confirmSignOut, titleVisibility: .visible) {
            Button("Odpojit", role: .destructive) { store.signOut() }
            Button("Zrušit", role: .cancel) {}
        }
    }

    private var notificationLabel: String {
        switch notificationStatus {
        case .authorized, .provisional, .ephemeral: "Zapnutá"
        case .denied: "Vypnutá v iOS"
        default: "Zatím neschválená"
        }
    }

    private func labeled(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value).foregroundStyle(Invoicey.muted).multilineTextAlignment(.trailing)
        }
    }

    private func refreshNotificationStatus() async {
        notificationStatus = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }
}
