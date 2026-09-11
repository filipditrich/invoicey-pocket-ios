import CoreImage.CIFilterBuiltins
import SwiftUI
import UIKit

struct CollectionView: View {
    @EnvironmentObject private var store: PocketStore
    let initialCollection: ActiveCollection
    private var collection: ActiveCollection { store.activeCollection ?? initialCollection }

    var body: some View {
        NavigationStack {
            ZStack {
                Invoicey.canvas.ignoresSafeArea()
                if collection.settled {
                    paidState
                } else {
                    waitingState
                }
            }
            .toolbar {
                if !ProcessInfo.processInfo.arguments.contains("-screenshots") {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Zavřít") { store.closeCollection() }
                            .foregroundStyle(Invoicey.ink)
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
        .interactiveDismissDisabled(!collection.settled)
    }

    private var waitingState: some View {
        ScrollView {
            VStack(spacing: 20) {
                VStack(spacing: 6) {
                    Text(collection.title)
                        .font(.headline)
                        .foregroundStyle(Invoicey.muted)
                    Text(formatCZK(collection.amount))
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                    if collection.paymentState == "partial" {
                        Text("Zbývá z \(formatCZK(collection.requestedAmount))")
                            .font(.subheadline)
                            .foregroundStyle(Invoicey.warning)
                    }
                    Text(collection.subtitle)
                        .font(.subheadline)
                        .foregroundStyle(Invoicey.muted)
                }
                QRCodeView(payload: collection.qrPayload)
                    .frame(width: 268, height: 268)
                    .padding(18)
                    .background(.white, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                    .accessibilityLabel("QR kód platby")
                VStack(spacing: 10) {
                    copyRow(label: "VS", value: collection.variableSymbol)
                    copyRow(label: "Účet", value: collection.accountNumber)
                    copyRow(label: "IBAN", value: spacedIBAN(collection.iban))
                }
                HStack(spacing: 8) {
                    ProgressView().tint(Invoicey.brand)
                    Text("Čekám na připsání na účet…")
                        .font(.subheadline.weight(.medium))
                }
                .foregroundStyle(Invoicey.ink)
                .padding(.top, 4)
                if let url = collection.shareURL {
                    ShareLink(item: url) {
                        Label("Sdílet odkaz", systemImage: "square.and.arrow.up")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(Invoicey.ink)
                }
            }
            .padding(24)
        }
    }

    private var paidState: some View {
        VStack(spacing: 18) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 88))
                .symbolRenderingMode(.palette)
                .foregroundStyle(Invoicey.success, Invoicey.success.opacity(0.18))
            Text("Zaplaceno")
                .font(.system(size: 40, weight: .bold, design: .rounded))
            Text(formatCZK(collection.requestedAmount))
                .font(.title2.weight(.semibold))
                .foregroundStyle(Invoicey.ink.opacity(0.9))
            Text(collection.title)
                .foregroundStyle(Invoicey.muted)
            Button("Hotovo") { store.closeCollection() }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .padding(.top, 12)
        }
        .padding(28)
    }

    private func copyRow(label: String, value: String) -> some View {
        Button {
            copyText(value)
        } label: {
            HStack {
                Text(label)
                    .foregroundStyle(Invoicey.muted)
                    .frame(width: 52, alignment: .leading)
                Text(value)
                    .font(.body.monospacedDigit().weight(.medium))
                    .foregroundStyle(Invoicey.ink)
                Spacer()
                Image(systemName: "doc.on.doc")
                    .font(.footnote)
                    .foregroundStyle(Invoicey.muted)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Invoicey.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityHint("Zkopírovat")
    }
}

struct QRCodeView: View {
    let payload: String
    private let context = CIContext()
    private let filter = CIFilter.qrCodeGenerator()

    var body: some View {
        if let image { Image(uiImage: image).interpolation(.none).resizable().scaledToFit() }
    }

    private var image: UIImage? {
        filter.message = Data(payload.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage,
              let cgImage = context.createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}
