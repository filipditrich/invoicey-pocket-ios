import AuthenticationServices
import CryptoKit
import Foundation
import UIKit

enum PocketAPIError: LocalizedError {
    case invalidResponse
    case server(String)
    var errorDescription: String? {
        switch self { case .invalidResponse: "Neplatná odpověď serveru"; case .server(let error): error }
    }
}

struct Operation: Encodable {
    let op: String
    var amount: String? = nil
    var message: String? = nil
    var requestId: String? = nil
    var invoiceId: String? = nil
    var limit: Int? = nil
    var token: String? = nil
    var environment: String? = nil
    var notificationId: String? = nil
}

final class PocketAPI: NSObject, ASWebAuthenticationPresentationContextProviding {
    static let baseURL = URL(string: "https://invoicey.app")!
    private var authenticationSession: ASWebAuthenticationSession?

    func pair() async throws -> String {
        let verifier = Self.randomVerifier()
        let challenge = Data(SHA256.hash(data: Data(verifier.utf8))).base64URLEncodedString()
        var components = URLComponents(url: Self.baseURL.appending(path: "/pocket/connect"), resolvingAgainstBaseURL: false)!
        components.queryItems = [
            URLQueryItem(name: "challenge", value: challenge),
            URLQueryItem(name: "redirect", value: "invoicey-pocket://oauth"),
            URLQueryItem(name: "device", value: UIDevice.current.name)
        ]
        let callback = try await webAuthentication(url: components.url!)
        guard let code = URLComponents(url: callback, resolvingAgainstBaseURL: false)?
            .queryItems?.first(where: { $0.name == "code" })?.value else {
            throw PocketAPIError.server("Přihlášení bylo zrušeno")
        }
        var request = URLRequest(url: Self.baseURL.appending(path: "/api/pocket/token"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(TokenRequest(code: code, verifier: verifier, redirectUri: "invoicey-pocket://oauth"))
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw try decodeError(data)
        }
        return try JSONDecoder().decode(TokenResponse.self, from: data).token
    }

    func call<Response: Decodable>(_ operation: Operation, token: String) async throws -> Response {
        var request = URLRequest(url: Self.baseURL.appending(path: "/api/pocket"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONEncoder().encode(operation)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw try decodeError(data)
        }
        return try JSONDecoder().decode(Response.self, from: data)
    }

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first ?? ASPresentationAnchor()
    }

    private func webAuthentication(url: URL) async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(url: url, callbackURLScheme: "invoicey-pocket") { url, error in
                if let url { continuation.resume(returning: url) }
                else { continuation.resume(throwing: error ?? PocketAPIError.invalidResponse) }
            }
            session.presentationContextProvider = self
            session.prefersEphemeralWebBrowserSession = false
            authenticationSession = session
            session.start()
        }
    }

    private func decodeError(_ data: Data) throws -> PocketAPIError {
        let value = try? JSONDecoder().decode(ErrorResponse.self, from: data)
        return .server(czechError(value?.error))
    }

    private func czechError(_ code: String?) -> String {
        switch code {
        case "collecting_account_unavailable":
            "Nejdřív ve webové Invoicey připojte Fio nebo MONETA účet."
        case "not_collectible":
            "Tuhle fakturu teď nelze vybrat. Musí být vystavená, nezaplacená a mít připojený účet."
        case "forbidden":
            "K téhle akci v workspace nemáte oprávnění."
        case "not_found":
            "Záznam se nenašel."
        case "unauthorized":
            "Relace vypršela. Připojte účet znovu."
        case "pocket_unavailable":
            "Invoicey Pocket je teď nedostupný. Zkuste to za chvíli."
        case nil, "":
            "Server požadavek odmítl"
        default:
            code ?? "Server požadavek odmítl"
        }
    }

    private static func randomVerifier() -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return Data(bytes).base64URLEncodedString()
    }
}

private struct TokenRequest: Encodable { let code: String; let verifier: String; let redirectUri: String }
private struct TokenResponse: Decodable { let token: String }
private struct ErrorResponse: Decodable { let error: String }

private extension Data {
    func base64URLEncodedString() -> String {
        base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    }
}
