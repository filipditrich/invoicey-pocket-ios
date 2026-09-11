import SwiftUI

struct ReceiveView: View {
    @EnvironmentObject private var store: PocketStore
    @State private var amount = ""
    @State private var message = ""
    @FocusState private var amountFocused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                amountCard
                invoicesSection
            }
            .padding(16)
        }
        .background(Invoicey.canvas.ignoresSafeArea())
        .navigationTitle("Přijmout")
        .navigationBarTitleDisplayMode(.large)
        .refreshable { await store.refreshAll() }
        .scrollDismissesKeyboard(.interactively)
        .onAppear {
            if let value = store.screenshotAmount { amount = value }
            if let value = store.screenshotMessage { message = value }
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Hotovo") { amountFocused = false }
            }
        }
    }

    private var amountCard: some View {
        VStack(spacing: 16) {
            Text("Kolik přijímáte")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Invoicey.muted)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                TextField("0", text: $amount)
                    .font(.system(size: 56, weight: .bold, design: .rounded))
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.center)
                    .focused($amountFocused)
                    .accessibilityLabel("Částka v korunách")
                Text("Kč")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(Invoicey.muted)
            }
            HStack(spacing: 8) {
                ForEach(Invoicey.quickAmounts, id: \.self) { value in
                    Button(value == "1000" || value == "2000" ? formatChip(value) : value) {
                        amount = value
                    }
                    .buttonStyle(.bordered)
                    .tint(Invoicey.ink)
                    .controlSize(.small)
                }
            }
            TextField("Za co platba je (volitelné)", text: $message)
                .padding(.horizontal, 12)
                .padding(.vertical, 11)
                .background(Invoicey.raised, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            Button {
                Task {
                    await store.createRequest(
                        amount: amount.replacingOccurrences(of: ",", with: "."),
                        message: message
                    )
                }
            } label: {
                HStack {
                    if store.isBusy { ProgressView().tint(.white) }
                    Text("Vytvořit QR k platbě")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(!canCreate || store.isBusy)
        }
        .padding(20)
        .background(Invoicey.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(.white.opacity(0.06), lineWidth: 1)
        )
    }

    private var invoicesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Nezaplacené faktury")
                .font(.headline)
            if store.invoices.isEmpty {
                Text("Vystavené nezaplacené faktury s Fio nebo MONETA účtem se objeví tady.")
                    .font(.subheadline)
                    .foregroundStyle(Invoicey.muted)
                    .padding(.vertical, 8)
            } else {
                ForEach(store.invoices) { invoice in
                    Button {
                        Task { await store.collect(invoice: invoice) }
                    } label: {
                        HStack(alignment: .center, spacing: 12) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(invoice.clientName).fontWeight(.semibold).foregroundStyle(Invoicey.ink)
                                Text(dueCaption(invoice))
                                    .font(.caption)
                                    .foregroundStyle(Invoicey.muted)
                            }
                            Spacer()
                            Text(formatCZK(invoice.outstandingAmount))
                                .fontWeight(.semibold)
                                .foregroundStyle(Invoicey.ink)
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Invoicey.muted)
                        }
                        .padding(14)
                        .background(Invoicey.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(store.isBusy)
                }
            }
        }
    }

    private var canCreate: Bool { parseAmount(amount) != nil }

    private func dueCaption(_ invoice: CollectibleInvoice) -> String {
        if let due = invoice.dueDate, !due.isEmpty {
            return "Faktura \(invoice.number) · splatnost \(formatDay(due))"
        }
        return "Faktura \(invoice.number)"
    }

    private func formatChip(_ value: String) -> String {
        (Int(value) ?? 0).formatted(.number.locale(Locale(identifier: "cs_CZ")))
    }
}
