import SwiftUI

struct WelcomeView: View {
    @EnvironmentObject private var store: PocketStore

    var body: some View {
        ZStack {
            Invoicey.canvas.ignoresSafeArea()
            VStack(spacing: 28) {
                Spacer()
                InvoiceyMark()
                    .frame(width: 112, height: 112)
                    .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .stroke(.white.opacity(0.08), lineWidth: 1)
                    )
                VStack(spacing: 10) {
                    Text("Invoicey Pocket")
                        .font(.largeTitle.bold())
                    Text("Přijměte platbu osobně. QR kód, živé potvrzení z banky a hotovo.")
                        .font(.body)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(Invoicey.muted)
                        .padding(.horizontal, 12)
                }
                Spacer()
                VStack(spacing: 14) {
                    Button {
                        Task { await store.pair() }
                    } label: {
                        HStack(spacing: 10) {
                            if store.isPairing {
                                ProgressView().tint(Invoicey.brandInk)
                            } else {
                                Image(systemName: "person.crop.circle.badge.checkmark")
                            }
                            Text(store.isPairing ? "Připojuji…" : "Připojit účet Invoicey")
                        }
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(store.isPairing)
                    Text("Přihlášení probíhá na invoicey.app. Přístupový token zůstane v tomto iPhonu.")
                        .font(.footnote)
                        .foregroundStyle(Invoicey.muted)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(28)
        }
    }
}
