import SwiftUI

struct InboxView: View {
    @EnvironmentObject private var store: PocketStore

    var body: some View {
        Group {
            if store.notifications.isEmpty {
                EmptyState(
                    systemImage: "bell",
                    title: "Žádná oznámení",
                    detail: "Až Invoicey potvrdí platbu z banky, objeví se tady i jako oznámení na iPhonu."
                )
            } else {
                List(store.notifications) { notification in
                    Button {
                        Task { await store.openNotification(notification) }
                    } label: {
                        HStack(alignment: .top, spacing: 12) {
                            Circle()
                                .fill(notification.readAt == nil ? Invoicey.brand : Color.clear)
                                .frame(width: 8, height: 8)
                                .padding(.top, 7)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(notification.title)
                                    .fontWeight(notification.readAt == nil ? .semibold : .regular)
                                    .foregroundStyle(Invoicey.ink)
                                Text(notification.body)
                                    .font(.subheadline)
                                    .foregroundStyle(Invoicey.muted)
                                Text(formatDay(notification.createdAt))
                                    .font(.caption)
                                    .foregroundStyle(Invoicey.muted.opacity(0.8))
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
                .scrollContentBackground(.hidden)
            }
        }
        .background(Invoicey.canvas.ignoresSafeArea())
        .navigationTitle("Oznámení")
        .refreshable { await store.refreshAll() }
    }
}
