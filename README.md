# ParsecBar

A menu bar app for macOS that lists your Parsec computers and connects to one in the official Parsec app, full screen.

- Sign in with your Parsec account. The session is kept in your login keychain.
- Click a computer to connect. ParsecBar opens `parsec://peer_id=…`, which Parsec handles.
- **Connect full screen** sets Parsec's `client_windowed` setting in `~/.parsec/config.json`. Parsec only reads it at launch, so when it needs to change while Parsec is running, ParsecBar asks before restarting Parsec. A restart disconnects anyone using this Mac through Parsec, including you when you're remote; you can connect in Parsec's current mode instead. The original file is kept as `config.json.parsecbar-backup`.
- **Resolution:** Windows hosts change to the client's resolution when you join your own computer (host setting `server_resolution_x/y = 0`, Parsec's default). Connecting full screen makes that your display's resolution. Parsec doesn't support changing a macOS host's resolution.

## Build

Requires Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
xcodegen generate
xcodebuild -project ParsecBar.xcodeproj -scheme ParsecBar -configuration Release -derivedDataPath build -allowProvisioningUpdates build
cp -R build/Build/Products/Release/ParsecBar.app /Applications/
```

Release builds are universal (Apple silicon and Intel). The app is signed with an Apple Development certificate, not notarized, so on another Mac the first launch is blocked: open **System Settings → Privacy & Security** and click **Open Anyway**.

Debug builds can render the menu to an image: `ParsecBar --snapshot out.png [--hosts]`.
