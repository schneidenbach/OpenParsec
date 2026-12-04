import Foundation
import Observation
import ServiceManagement

@MainActor
@Observable
final class AppModel {
	private(set) var sessionID: String? = SessionKeychain.load()
	private(set) var hosts: [ParsecHost] = []
	private(set) var lastRefreshed: Date?
	private(set) var isRefreshing = false
	private(set) var isSigningIn = false
	private(set) var needsTwoFactorCode = false
	private(set) var connectingPeerID: String?
	/// A host waiting on the user to allow restarting Parsec.
	private(set) var hostAwaitingRestart: ParsecHost?
	var errorMessage: String?

	/// Connect full screen. Off leaves Parsec in a window.
	var fullScreen: Bool = UserDefaults.standard.object(forKey: "fullScreen") as? Bool ?? true {
		didSet { UserDefaults.standard.set(fullScreen, forKey: "fullScreen") }
	}

	var launchAtLogin: Bool {
		get { SMAppService.mainApp.status == .enabled }
		set {
			do {
				if newValue {
					try SMAppService.mainApp.register()
				} else {
					try SMAppService.mainApp.unregister()
				}
			} catch {
				errorMessage = "Couldn't change Open at Login: \(error.localizedDescription)"
			}
		}
	}

	var isSignedIn: Bool { sessionID != nil }

	init() { }

	#if DEBUG
	/// A signed-in model with a fixed host list, for snapshots.
	init(previewHosts: [ParsecHost]) {
		sessionID = "preview"
		hosts = previewHosts
		lastRefreshed = Date()
	}
	#endif

	func signIn(email: String, password: String, twoFactorCode: String) async {
		isSigningIn = true
		errorMessage = nil
		defer { isSigningIn = false }
		do {
			let session = try await ParsecAPI.signIn(email: email, password: password, twoFactorCode: twoFactorCode)
			SessionKeychain.save(session)
			sessionID = session
			needsTwoFactorCode = false
			await refresh()
		} catch ParsecAPIError.twoFactorRequired {
			needsTwoFactorCode = true
			if !twoFactorCode.isEmpty {
				errorMessage = "That code didn't work. Try the current one."
			}
		} catch {
			errorMessage = error.localizedDescription
		}
	}

	func signOut() {
		SessionKeychain.delete()
		sessionID = nil
		hosts = []
		lastRefreshed = nil
		needsTwoFactorCode = false
	}

	func refresh() async {
		guard let sessionID, !isRefreshing else { return }
		isRefreshing = true
		defer { isRefreshing = false }
		do {
			hosts = try await ParsecAPI.hosts(sessionID: sessionID)
			lastRefreshed = Date()
			errorMessage = nil
		} catch ParsecAPIError.sessionExpired {
			signOut()
			errorMessage = ParsecAPIError.sessionExpired.localizedDescription
		} catch {
			errorMessage = error.localizedDescription
		}
	}

	/// Refreshes when the list is missing or more than 30 seconds old.
	func refreshIfStale() async {
		if let lastRefreshed, Date().timeIntervalSince(lastRefreshed) < 30 { return }
		await refresh()
	}

	/// Connects, first asking before any Parsec restart: that ends sessions
	/// hosted on this Mac, possibly the one the user is working through.
	func connect(to host: ParsecHost) async {
		errorMessage = nil
		do {
			if try ParsecLauncher.needsRestart(fullScreen: fullScreen) {
				hostAwaitingRestart = host
				return
			}
		} catch {
			errorMessage = error.localizedDescription
			return
		}
		await launch(host, restartingParsec: false)
	}

	/// Answers the restart question: restart and connect in the chosen mode,
	/// or connect in Parsec's current mode.
	func resolveRestart(restartingParsec: Bool) async {
		guard let host = hostAwaitingRestart else { return }
		hostAwaitingRestart = nil
		await launch(host, restartingParsec: restartingParsec)
	}

	func cancelRestart() {
		hostAwaitingRestart = nil
	}

	private func launch(_ host: ParsecHost, restartingParsec: Bool) async {
		connectingPeerID = host.peerID
		defer { connectingPeerID = nil }
		do {
			try await ParsecLauncher.connect(to: host.peerID, fullScreen: fullScreen, restartingParsec: restartingParsec)
		} catch {
			errorMessage = error.localizedDescription
		}
	}
}
