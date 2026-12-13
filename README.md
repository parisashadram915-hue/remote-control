# Remote Control - iOS App + Windows Server

Control your Windows computer from your iPhone/iPad with a virtual keyboard and trackpad.

## 🎯 Features

- **Virtual Trackpad** - Mouse movement, left/right/middle click, scroll, drag
- **Full Keyboard** - Text input, special keys (F1-F12, arrows, modifiers)
- **Quick Shortcuts** - One-tap Ctrl+C, Ctrl+V, Alt+Tab, Win+R, etc.
- **Modifier Keys** - Ctrl, Alt, Shift, Win/Cmd with visual state
- **Auto Discovery** - Find servers on local network via mDNS/Bonjour
- **Authentication** - Optional token-based security
- **Cross-platform** - Flutter iOS app + Dart Windows server

## 📱 Architecture

```
┌─────────────────┐     WebSocket      ┌─────────────────┐
│   iOS App       │ ◄────────────────► │  Windows Server │
│  (Flutter)      │   Port 8080        │    (Dart)       │
└─────────────────┘                    └─────────────────┘
                                              │
                                              ▼
                                    ┌─────────────────┐
                                    │ Windows APIs    │
                                    │ (SendInput,     │
                                    │  SetCursorPos)  │
                                    └─────────────────┘
```

## 🚀 Quick Start

### 1. Windows Server (Run on your computer)

**Option A: Easy Launcher (Recommended)**
```cmd
# Double-click run_server.bat
# Or from command line:
run_server.bat
```

**Option B: Manual with Dart**
```cmd
# Install Dart/Flutter SDK first
# Then run:
dart run bin/server.dart --port 8080 --no-auth
```

The server will show your computer's IP address. Note it down!

### 2. iOS App (Build and install on your iPhone)

Since you're on Windows, you have several options:

#### Option 1: Codemagic (Free Cloud Build) ⭐ Recommended
1. Push this repo to GitHub
2. Go to [codemagic.io](https://codemagic.io) and connect your repo
3. Add `ios/ExportOptions.plist` with your Apple Team ID
4. Start a build - get IPA in ~10 minutes
5. Install via TestFlight or direct install

#### Option 2: GitHub Actions (Free for public repos)
1. Push to GitHub
2. Add secrets: `IOS_CERTIFICATE_BASE64`, `IOS_CERTIFICATE_PASSWORD`, `IOS_PROVISIONING_PROFILE_BASE64`
3. Trigger workflow - downloads IPA as artifact

#### Option 3: Local Mac (if you have access)
```bash
# On macOS:
flutter pub get
flutter build ipa --release --export-options-plist=ios/ExportOptions.plist
# IPA at build/ios/ipa/RemoteControl.ipa
```

#### Option 4: Remote Mac (MacStadium, etc.)
Rent a Mac in the cloud for building.

### 3. Connect
1. Open the app on your iPhone
2. Go to **Settings** tab
3. Enter your computer's IP address (e.g., `192.168.1.100`)
4. Tap **Save & Connect**
5. You're connected! 🎉

## 🔧 Configuration

### Server Options
```cmd
dart run bin/server.dart --help

Options:
  -p, --port       Port to listen on (default: 8080)
  -h, --host       Host to bind to (default: 0.0.0.0)
  -t, --token      Authentication token (optional)
  --no-auth        Disable authentication requirement
  -v, --verbose    Verbose logging
```

### Firewall
Allow port 8080 through Windows Firewall:
```powershell
# Run as Administrator
New-NetFirewallRule -DisplayName "Remote Control Server" -Direction Inbound -LocalPort 8080 -Protocol TCP -Action Allow
```

### Authentication
For secure connections, set a token:
```cmd
# Server
dart run bin/server.dart --token "my-secret-token-123"

# iOS App: Enter same token in Settings > Authentication
```

## 📖 Usage Guide

### Trackpad Tab
- **Single finger drag** = Mouse move
- **Tap** = Left click
- **Two-finger tap** = Right click
- **Two-finger drag** = Scroll
- **Long press + drag** = Drag & drop
- **Bottom buttons** = Explicit left/right/middle click

### Keyboard Tab
- **Text field** = Type normally, sends as text
- **Special Keys** = F1-F12, arrows, Home/End, etc.
- **Modifier Row** = Tap Ctrl/Alt/Shift/Win to hold, tap again to release
- **Quick Shortcuts** = One-tap common combinations

### Settings Tab
- **Server Connection** = IP, port, connect/disconnect
- **Authentication** = Token management
- **Auto Discovery** = Scan for servers on network
- **Preferences** = Haptics, keep screen on, auto-reconnect

## 🛠️ Development

### Project Structure
```
remote_control/
├── lib/
│   ├── main.dart                 # Flutter app entry
│   ├── shared/protocol.dart      # Shared message protocol
│   ├── client/
│   │   ├── client.dart           # Connection manager + main UI
│   │   ├── trackpad_page.dart    # Virtual trackpad
│   │   ├── keyboard_page.dart    # Virtual keyboard
│   │   ├── settings_page.dart    # Settings + discovery
│   │   └── server_discovery.dart # mDNS/Bonjour discovery
│   └── server/
│       ├── server.dart           # WebSocket server
│       └── windows_input.dart    # Windows input simulation (FFI)
├── bin/server.dart               # Server CLI entry
├── windows/                      # Flutter Windows config
├── ios/                          # iOS Xcode config
├── .github/workflows/            # CI/CD for IPA builds
└── codemagic.yaml               # Codemagic config
```

### Running Locally
```bash
# Install dependencies
flutter pub get

# Run iOS simulator (macOS only)
flutter run -d ios

# Run Windows server
dart run bin/server.dart --no-auth

# Run Windows Flutter app (for testing UI)
flutter run -d windows
```

### Adding Features
1. Add message type to `lib/shared/protocol.dart`
2. Handle in `lib/server/server.dart` (Windows side)
3. Add UI in `lib/client/` (iOS side)
4. Use `ConnectionManager.sendXxx()` methods

## 🔒 Security

- **Local Network Only** - No internet exposure by default
- **Optional Auth** - Token-based authentication
- **No Data Collection** - Everything stays on your network
- **Open Source** - Audit the code yourself

For production use:
1. Always use authentication token
2. Run on trusted networks only
3. Consider VPN for remote access
4. Keep server updated

## 🐛 Troubleshooting

### Can't connect from phone
- ✅ Both devices on same WiFi network
- ✅ Windows Firewall allows port 8080
- ✅ Server shows "Server started on 0.0.0.0:8080"
- ✅ Correct IP in app settings (not 127.0.0.1)
- ✅ Try `ws://YOUR_IP:8080/ws` in browser - should show upgrade error

### Keyboard not working
- ✅ Check Windows server console for errors
- ✅ Some apps block simulated input (games, UAC prompts)
- ✅ Try running server as Administrator

### Build fails
- ✅ Flutter version 3.22+
- ✅ Xcode 15+ for iOS builds
- ✅ Valid Apple Developer account for device installs

## 📄 License

MIT License - Feel free to use and modify.

## 🤝 Contributing

PRs welcome! Areas for improvement:
- File transfer support
- Multi-monitor support
- Wake-on-LAN
- Voice commands
- Apple Watch companion

---

**Built with Flutter + Dart • Works on Windows 10/11 • iOS 15+**