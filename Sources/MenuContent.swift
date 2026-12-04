import SwiftUI

struct MenuContent: View {
	@Environment(AppModel.self) private var model

	var body: some View {
		VStack(alignment: .leading, spacing: 0) {
			if model.isSignedIn {
				HostList()
			} else {
				SignInForm()
			}
		}
		.frame(width: 320)
	}
}

// MARK: - Hosts

private struct HostList: View {
	@Environment(AppModel.self) private var model

	var body: some View {
		@Bindable var model = model

		HStack {
			Text("Computers")
				.font(.headline)
			Spacer()
			if model.isRefreshing {
				ProgressView()
					.controlSize(.small)
			} else {
				Button {
					Task { await model.refresh() }
				} label: {
					Image(systemName: "arrow.clockwise")
				}
				.buttonStyle(.borderless)
				.help("Refresh")
			}
		}
		.padding(.horizontal, 14)
		.padding(.top, 12)
		.padding(.bottom, 6)

		if model.hosts.isEmpty {
			Text(model.isRefreshing ? "Loading…" : "No computers. Make sure Parsec is running on a host.")
				.font(.callout)
				.foregroundStyle(.secondary)
				.padding(.horizontal, 14)
				.padding(.vertical, 10)
		} else {
			ScrollView {
				VStack(spacing: 2) {
					ForEach(model.hosts) { host in
						HostRow(host: host)
					}
				}
				.padding(.horizontal, 6)
			}
			.frame(maxHeight: 360)
			.fixedSize(horizontal: false, vertical: true)
		}

		if let error = model.errorMessage {
			ErrorText(error)
		}

		Divider()
			.padding(.top, 6)

		VStack(alignment: .leading, spacing: 6) {
			Toggle("Connect full screen", isOn: $model.fullScreen)
			Text("Windows hosts switch to your display's resolution when you connect full screen to your own computer.")
				.font(.caption)
				.foregroundStyle(.secondary)
				.fixedSize(horizontal: false, vertical: true)
			Toggle("Open at login", isOn: $model.launchAtLogin)
		}
		.toggleStyle(.checkbox)
		.padding(.horizontal, 14)
		.padding(.vertical, 10)

		Divider()

		HStack {
			Button("Sign Out") { model.signOut() }
			Spacer()
			Button("Quit ParsecBar") { NSApplication.shared.terminate(nil) }
				.keyboardShortcut("q")
		}
		.buttonStyle(.borderless)
		.padding(.horizontal, 14)
		.padding(.vertical, 10)
		.task { await model.refreshIfStale() }
	}
}

private struct HostRow: View {
	@Environment(AppModel.self) private var model
	let host: ParsecHost
	@State private var isHovered = false

	private var isConnecting: Bool { model.connectingPeerID == host.peerID }

	var body: some View {
		Button {
			Task { await model.connect(to: host) }
		} label: {
			HStack(spacing: 10) {
				Image(systemName: "desktopcomputer")
					.font(.title3)
					.foregroundStyle(.white)
					.frame(width: 32, height: 32)
					.background(Color.accentColor.gradient, in: RoundedRectangle(cornerRadius: 7, style: .continuous))

				VStack(alignment: .leading, spacing: 2) {
					Text(host.name)
						.font(.body.weight(.medium))
						.lineLimit(1)
					HStack(spacing: 5) {
						Circle()
							.fill(host.players > 0 ? Color.orange : Color.green)
							.frame(width: 6, height: 6)
						Text(host.players > 0 ? "\(host.players) connected" : "Ready")
						Text("·")
						Text(host.user.name)
							.lineLimit(1)
					}
					.font(.caption)
					.foregroundStyle(.secondary)
				}

				Spacer(minLength: 8)

				if isConnecting {
					ProgressView()
						.controlSize(.small)
				} else {
					Image(systemName: "play.fill")
						.foregroundStyle(isHovered ? Color.accentColor : Color.secondary)
				}
			}
			.padding(.horizontal, 8)
			.padding(.vertical, 6)
			.contentShape(Rectangle())
			.background(isHovered ? Color.primary.opacity(0.08) : .clear, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
		}
		.buttonStyle(.plain)
		.disabled(model.connectingPeerID != nil)
		.onHover { isHovered = $0 }
		.help("Connect to \(host.name)")
	}
}

// MARK: - Sign in

private struct SignInForm: View {
	@Environment(AppModel.self) private var model
	@State private var email = ""
	@State private var password = ""
	@State private var code = ""

	var body: some View {
		VStack(alignment: .leading, spacing: 10) {
			Text("Sign in to Parsec")
				.font(.headline)

			TextField("Email", text: $email)
				.textContentType(.username)
			SecureField("Password", text: $password)
				.textContentType(.password)
			if model.needsTwoFactorCode {
				TextField("Two-factor code", text: $code)
					.textContentType(.oneTimeCode)
			}

			if let error = model.errorMessage {
				ErrorText(error)
					.padding(.horizontal, -14)
			}

			HStack {
				Button("Quit") { NSApplication.shared.terminate(nil) }
					.buttonStyle(.borderless)
				Spacer()
				if model.isSigningIn {
					ProgressView()
						.controlSize(.small)
				}
				Button("Sign In") {
					Task { await model.signIn(email: email, password: password, twoFactorCode: code) }
				}
				.keyboardShortcut(.defaultAction)
				.disabled(email.isEmpty || password.isEmpty || model.isSigningIn)
			}

			Text("Your Parsec session is kept in your login keychain.")
				.font(.caption)
				.foregroundStyle(.secondary)
		}
		.textFieldStyle(.roundedBorder)
		.padding(14)
	}
}

private struct ErrorText: View {
	let message: String

	init(_ message: String) {
		self.message = message
	}

	var body: some View {
		Label(message, systemImage: "exclamationmark.triangle.fill")
			.font(.caption)
			.foregroundStyle(.orange)
			.fixedSize(horizontal: false, vertical: true)
			.padding(.horizontal, 14)
			.padding(.top, 6)
	}
}
