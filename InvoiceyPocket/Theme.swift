import SwiftUI
import UIKit

enum Invoicey {
    static let canvas = Color(red: 0.043, green: 0.043, blue: 0.047)
    static let raised = Color(red: 0.063, green: 0.063, blue: 0.071)
    static let card = Color(red: 0.082, green: 0.082, blue: 0.090)
    static let brand = Color(red: 0.976, green: 0.451, blue: 0.086)
    static let brandInk = Color(red: 0.110, green: 0.098, blue: 0.090)
    static let ink = Color(red: 0.961, green: 0.961, blue: 0.957)
    static let muted = Color(red: 0.631, green: 0.631, blue: 0.667)
    static let success = Color(red: 0.290, green: 0.871, blue: 0.502)
    static let warning = Color(red: 0.980, green: 0.573, blue: 0.235)
    static let quickAmounts = ["200", "500", "1000", "2000"]
}

struct InvoiceyMark: View {
    var body: some View {
        Canvas { context, size in
            let scale = min(size.width, size.height) / 512
            func capsule(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: Color) {
                let rect = CGRect(x: x * scale, y: y * scale, width: w * scale, height: h * scale)
                context.fill(Path(roundedRect: rect, cornerRadius: min(w, h) * scale / 2), with: .color(color))
            }
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Invoicey.raised))
            capsule(132, 134, 190, 46, Invoicey.ink)
            capsule(338, 134, 42, 46, Invoicey.brand)
            capsule(233, 157, 46, 198, Invoicey.ink)
            capsule(132, 332, 248, 46, Invoicey.ink)
        }
        .accessibilityLabel("Invoicey")
    }
}

struct EmptyState: View {
    let systemImage: String
    let title: String
    let detail: String

    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: systemImage)
        } description: {
            Text(detail)
        }
        .foregroundStyle(Invoicey.ink, Invoicey.muted)
    }
}

func copyText(_ value: String) {
    UIPasteboard.general.string = value
    UIImpactFeedbackGenerator(style: .light).impactOccurred()
}
