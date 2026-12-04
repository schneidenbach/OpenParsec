import Foundation

/// A computer the signed-in account can connect to.
struct ParsecHost: Identifiable, Hashable, Decodable {
	struct Owner: Hashable, Decodable {
		let id: Int
		let name: String
	}

	let peerID: String
	let name: String
	let players: Int
	let user: Owner

	var id: String { peerID }

	enum CodingKeys: String, CodingKey {
		case peerID = "peer_id"
		case name
		case players
		case user
	}
}

enum ParsecAPIError: LocalizedError {
	case twoFactorRequired
	case sessionExpired
	case server(String)
	case unexpectedResponse

	var errorDescription: String? {
		switch self {
		case .twoFactorRequired: "Enter your two-factor code."
		case .sessionExpired: "Your Parsec session expired. Sign in again."
		case .server(let message): message
		case .unexpectedResponse: "Parsec returned an unexpected response."
		}
	}
}

/// The parts of Parsec's web API the menu needs: sign in and list hosts.
enum ParsecAPI {
	private static let base = URL(string: "https://kessel-api.parsec.app")!
	// Parsec's API expects a Parsec client user agent.
	private static let userAgent = "parsec/150-93b Windows/11 libmatoya/4.0"

	/// Signs in and returns the session ID.
	static func signIn(email: String, password: String, twoFactorCode: String) async throws -> String {
		var request = URLRequest(url: base.appending(path: "v1/auth"))
		request.httpMethod = "POST"
		request.httpBody = try JSONSerialization.data(withJSONObject: [
			"email": email,
			"password": password,
			"tfa": twoFactorCode
		])
		let (data, status) = try await send(request)

		if status == 201 {
			struct Session: Decodable { let session_id: String }
			return try JSONDecoder().decode(Session.self, from: data).session_id
		}
		struct Failure: Decodable {
			let error: String?
			let tfa_required: Bool?
		}
		let failure = try? JSONDecoder().decode(Failure.self, from: data)
		if failure?.tfa_required == true {
			throw ParsecAPIError.twoFactorRequired
		}
		throw ParsecAPIError.server(failure?.error ?? "Sign-in failed (HTTP \(status)).")
	}

	/// Lists the account's own and shared desktop hosts.
	static func hosts(sessionID: String) async throws -> [ParsecHost] {
		var components = URLComponents(url: base.appending(path: "v2/hosts"), resolvingAgainstBaseURL: false)!
		components.queryItems = [
			URLQueryItem(name: "mode", value: "desktop"),
			URLQueryItem(name: "public", value: "false")
		]
		var request = URLRequest(url: components.url!)
		request.setValue("Bearer \(sessionID)", forHTTPHeaderField: "Authorization")
		let (data, status) = try await send(request)

		switch status {
		case 200:
			struct HostList: Decodable { let data: [ParsecHost]? }
			let hosts = try JSONDecoder().decode(HostList.self, from: data).data ?? []
			return hosts.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
		case 401, 403:
			throw ParsecAPIError.sessionExpired
		default:
			throw ParsecAPIError.server("Couldn't load computers (HTTP \(status)).")
		}
	}

	private static func send(_ request: URLRequest) async throws -> (Data, Int) {
		var request = request
		request.setValue("application/json", forHTTPHeaderField: "Content-Type")
		request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
		let (data, response) = try await URLSession.shared.data(for: request)
		guard let http = response as? HTTPURLResponse else { throw ParsecAPIError.unexpectedResponse }
		return (data, http.statusCode)
	}
}
