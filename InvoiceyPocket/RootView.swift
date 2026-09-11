import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: PocketStore

    var body: some View {
        Group {
            if store.isRestoring {
                ZStack {
                    Invoicey.canvas.ignoresSafeArea()
                    ProgressView().controlSize(.large).tint(Invoicey.brand)
                }
            } else if !store.isSignedIn {
                WelcomeView()
            } else {
                PocketTabs()
            }
        }
        .preferredColorScheme(.dark)
        .tint(Invoicey.brand)
        .alert("Něco se nepovedlo", isPresented: Binding(
            get: { store.errorMessage != nil },
            set: { if !$0 { store.errorMessage = nil } }
        )) { Button("OK", role: .cancel) {} } message: { Text(store.errorMessage ?? "") }
        .fullScreenCover(item: $store.activeCollection) { collection in
            CollectionView(initialCollection: collection)
        }
    }
}

private struct PocketTabs: View {
    @EnvironmentObject private var store: PocketStore

    var body: some View {
        TabView(selection: $store.selectedTab) {
            NavigationStack { ReceiveView() }
                .tabItem { Label("Přijmout", systemImage: "qrcode") }
                .tag(PocketStore.PocketTab.receive)
            NavigationStack { RecentView() }
                .tabItem { Label("Historie", systemImage: "clock") }
                .tag(PocketStore.PocketTab.recent)
            NavigationStack { InboxView() }
                .tabItem { Label("Oznámení", systemImage: "bell") }
                .badge(store.notifications.filter { $0.readAt == nil }.count)
                .tag(PocketStore.PocketTab.inbox)
            NavigationStack { SettingsView() }
                .tabItem { Label("Účet", systemImage: "person.crop.circle") }
                .tag(PocketStore.PocketTab.settings)
        }
    }
}
