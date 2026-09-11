import SwiftUI

struct RecentView: View {
    @EnvironmentObject private var store: PocketStore

    var body: some View {
        Group {
            if store.recent.isEmpty {
                EmptyState(
                    systemImage: "clock",
                    title: "Zatím žádné výzvy",
                    detail: "Vytvořte QR na záložce Přijmout. Zaplacené i čekající výzvy se objeví tady."
                )
            } else {
                List(store.recent) { request in
                    Button {
                        Task { await store.openRequest(id: request.id) }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: request.status == "settled" ? "checkmark.circle.fill" : "clock.fill")
                                .foregroundStyle(request.status == "settled" ? Invoicey.success : Invoicey.warning)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(request.message?.isEmpty == false ? request.message! : "Výzva k platbě")
                                    .fontWeight(.medium)
                                    .foregroundStyle(Invoicey.ink)
                                Text("\(requestStatusLabel(request.status)) · VS \(request.variableSymbol) · \(formatDay(request.createdAt))")
                                    .font(.caption)
                                    .foregroundStyle(Invoicey.muted)
                            }
                            Spacer()
                            Text(formatCZK(request.amount))
                                .fontWeight(.semibold)
                                .foregroundStyle(Invoicey.ink)
                        }
                    }
                    .buttonStyle(.plain)
                }
                .scrollContentBackground(.hidden)
            }
        }
        .background(Invoicey.canvas.ignoresSafeArea())
        .navigationTitle("Historie")
        .refreshable { await store.refreshAll() }
    }
}
