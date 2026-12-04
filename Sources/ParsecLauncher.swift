import AppKit

enum ParsecLauncherError: LocalizedError {
	case parsecNotInstalled
	case parsecDidNotQuit
	case unreadableConfig

	var errorDescription: String? {
		switch self {
		case .parsecNotInstalled: "Parsec isn't installed. Get it from parsec.app."
		case .parsecDidNotQuit: "Parsec didn't quit, so full screen couldn't be turned on. Quit Parsec and try again."
		case .unreadableConfig: "Parsec's config.json isn't valid JSON, so ParsecBar left it alone."
		}
	}
}

/// Opens connections in the official Parsec app.
///
/// Parsec reads `client_windowed` from `~/.parsec/config.json` only at launch,
/// so changing it means quitting Parsec first. Quitting also ends sessions
/// hosted on this Mac, including a remote session you're using right now, so
/// that only happens when the caller passes `restartingParsec`.
enum ParsecLauncher {
	static let bundleID = "tv.parsec.www"

	private static let configURL = FileManager.default.homeDirectoryForCurrentUser
		.appending(path: ".parsec/config.json")
	private static let backupURL = FileManager.default.homeDirectoryForCurrentUser
		.appending(path: ".parsec/config.json.parsecbar-backup")
	private static let configNotice = "See https://parsec.app/config for documentation and example. JSON must be valid before saving or file be will be erased."

	static var isInstalled: Bool {
		NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) != nil
	}

	static var isRunning: Bool {
		!NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty
	}

	/// Whether connecting with this window mode first needs Parsec to restart.
	static func needsRestart(fullScreen: Bool) throws -> Bool {
		try windowedSetting() != !fullScreen && isRunning
	}

	/// Connects in the requested window mode. When that needs a restart and
	/// `restartingParsec` is false, connects in Parsec's current mode instead.
	@MainActor
	static func connect(to peerID: String, fullScreen: Bool, restartingParsec: Bool) async throws {
		guard isInstalled else { throw ParsecLauncherError.parsecNotInstalled }

		if try windowedSetting() != !fullScreen {
			if isRunning {
				guard restartingParsec else { return open(peerID) }
				try await quitParsec()
			}
			try setWindowed(!fullScreen)
		}
		open(peerID)
	}

	@MainActor
	private static func open(_ peerID: String) {
		guard let url = URL(string: "parsec://peer_id=\(peerID)") else { return }
		NSWorkspace.shared.open(url)
	}

	// MARK: - Parsec process

	@MainActor
	private static func quitParsec() async throws {
		let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
		guard !running.isEmpty else { return }
		running.forEach { $0.terminate() }
		for _ in 0..<80 where running.contains(where: { !$0.isTerminated }) {
			try await Task.sleep(for: .milliseconds(100))
		}
		if running.contains(where: { !$0.isTerminated }) {
			throw ParsecLauncherError.parsecDidNotQuit
		}
	}

	// MARK: - config.json
	//
	// The file is an array: a notice string, then an object of
	// `"key": { "value": … }` settings. Everything else is kept as is.

	/// Whether Parsec currently connects in a window. Parsec's default is full screen.
	private static func windowedSetting() throws -> Bool {
		guard let (_, settings) = try readConfig() else { return false }
		let value = (settings["client_windowed"] as? [String: Any])?["value"]
		switch value {
		case let flag as Bool: return flag
		case let number as NSNumber: return number.intValue != 0
		default: return false
		}
	}

	private static func setWindowed(_ windowed: Bool) throws {
		var (root, settings) = try readConfig() ?? ([configNotice, [String: Any]()], [:])
		settings["client_windowed"] = ["value": windowed]
		if let index = root.firstIndex(where: { $0 is [String: Any] }) {
			root[index] = settings
		} else {
			root.append(settings)
		}

		let fileManager = FileManager.default
		if fileManager.fileExists(atPath: configURL.path), !fileManager.fileExists(atPath: backupURL.path) {
			try fileManager.copyItem(at: configURL, to: backupURL)
		}
		try fileManager.createDirectory(at: configURL.deletingLastPathComponent(), withIntermediateDirectories: true)
		let data = try JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys])
		try data.write(to: configURL, options: .atomic)
	}

	private static func readConfig() throws -> (root: [Any], settings: [String: Any])? {
		guard let data = try? Data(contentsOf: configURL) else { return nil }
		guard let root = try? JSONSerialization.jsonObject(with: data) as? [Any] else {
			throw ParsecLauncherError.unreadableConfig
		}
		let settings = root.first(where: { $0 is [String: Any] }) as? [String: Any] ?? [:]
		return (root, settings)
	}
}
