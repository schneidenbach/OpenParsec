import SwiftUI

@main
struct ParsecBarApp: App {
	@State private var model = AppModel()

	init() {
		#if DEBUG
		DebugSnapshot.runIfRequested()
		#endif
	}

	var body: some Scene {
		MenuBarExtra("ParsecBar", systemImage: "display") {
			MenuContent()
				.environment(model)
		}
		.menuBarExtraStyle(.window)
	}
}
