#if DEBUG
import SwiftUI

/// `ParsecBar --snapshot <path>` renders the menu to a PNG and exits, so the
/// layout can be checked without opening the menu bar item.
enum DebugSnapshot {
	@MainActor
	static func runIfRequested() {
		let arguments = CommandLine.arguments
		guard let index = arguments.firstIndex(of: "--snapshot"), index + 1 < arguments.count else { return }
		let model = arguments.contains("--hosts") ? AppModel(previewHosts: [
			ParsecHost(peerID: "a", name: "MBP2025", players: 0, user: .init(id: 1, name: "Goo")),
			ParsecHost(peerID: "b", name: "SPENCER-WORKSTATION", players: 0, user: .init(id: 1, name: "Goo")),
			ParsecHost(peerID: "c", name: "spencer-automation-box", players: 1, user: .init(id: 2, name: "schneidenbach"))
		]) : AppModel()
		let renderer = ImageRenderer(content: MenuContent().environment(model).background(.background))
		renderer.scale = 2
		if let image = renderer.nsImage,
		   let tiff = image.tiffRepresentation,
		   let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
			try? png.write(to: URL(fileURLWithPath: arguments[index + 1]))
		}
		exit(0)
	}
}
#endif
