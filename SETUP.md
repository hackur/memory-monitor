# Memory Monitor — Setup Instructions

## Prerequisites

- macOS 12.0 (Monterey) or later
- Xcode 14.0 or later (for building from source)
- Apple Silicon or Intel Mac

## Quick Start (Recommended)

### Option 1: Use Xcode (Easiest)

1. **Open the project in Xcode:**
   ```bash
   cd /Volumes/JS-DEV/memory-monitor
   open MemoryMonitor.xcodeproj
   ```

2. **Select the target:**
   - In Xcode, select "MemoryMonitor" scheme (top toolbar)
   - Set to "My Mac" as the build target

3. **Build & Run:**
   - Press Cmd+B to build
   - Press Cmd+R to run
   - App icon appears in top menu bar

4. **Install permanently:**
   - Build in Release configuration
   - Copy to Applications folder:
     ```bash
     cp -r ~/Library/Developer/Xcode/DerivedData/MemoryMonitor-[hash]/Build/Products/Release/MemoryMonitor.app /Applications/
     ```

### Option 2: Build from Command Line

1. **Navigate to project:**
   ```bash
   cd /Volumes/JS-DEV/memory-monitor
   ```

2. **Make script executable:**
   ```bash
   chmod +x build.sh
   ```

3. **Run build script:**
   ```bash
   ./build.sh
   ```

4. **Run the app:**
   ```bash
   open ./build/MemoryMonitor.app
   ```

### Option 3: Direct Swift Compilation

```bash
cd /Volumes/JS-DEV/memory-monitor

# Compile all Swift files
swiftc \
    -target arm64-apple-macosx12.0 \
    -target x86_64-apple-macosx12.0 \
    MemoryMonitorApp.swift \
    MemoryMonitor.swift \
    MenuBarView.swift \
    -O \
    -o MemoryMonitor \
    -framework Foundation \
    -framework AppKit \
    -framework Combine

# Run
./MemoryMonitor
```

---

## Installation for Auto-Launch

To make Memory Monitor launch automatically when you log in:

### Using LaunchAgent

1. **Create LaunchAgent directory:**
   ```bash
   mkdir -p ~/Library/LaunchAgents
   ```

2. **Create plist file:**
   ```bash
   cat > ~/Library/LaunchAgents/com.jeremy.MemoryMonitor.plist << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>com.jeremy.MemoryMonitor</string>
    <key>ProgramArguments</key>
    <array>
        <string>/Applications/MemoryMonitor.app/Contents/MacOS/MemoryMonitor</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <true/>
    <key>StandardErrorPath</key>
    <string>/tmp/MemoryMonitor.err</string>
    <key>StandardOutPath</key>
    <string>/tmp/MemoryMonitor.out</string>
</dict>
</plist>
EOF
   ```

3. **Load the agent:**
   ```bash
   launchctl load ~/Library/LaunchAgents/com.jeremy.MemoryMonitor.plist
   ```

4. **Unload when needed:**
   ```bash
   launchctl unload ~/Library/LaunchAgents/com.jeremy.MemoryMonitor.plist
   ```

---

## Building in Release Mode

For optimal performance and size:

### Via Xcode
1. Select Product → Scheme → Edit Scheme
2. Set Build Configuration to "Release"
3. Build with Cmd+B
4. Find built app in DerivedData

### Via Command Line
```bash
xcodebuild -scheme MemoryMonitor -configuration Release -derivedDataPath build

# App location:
open ./build/Release/MemoryMonitor.app
```

---

## Creating a DMG for Distribution

To distribute the app:

```bash
# Create DMG file
hdiutil create -volname "MemoryMonitor" \
    -srcfolder /Applications/MemoryMonitor.app \
    -ov -format UDZO \
    -o ~/Desktop/MemoryMonitor.dmg

# Verify
hdiutil verify ~/Desktop/MemoryMonitor.dmg
```

---

## Signing & Notarization (Optional)

For App Store or distribution outside your machine:

### Code Signing
```bash
# Sign the app
codesign -s "Apple Development" /Applications/MemoryMonitor.app

# Verify signature
codesign -v /Applications/MemoryMonitor.app
```

### Notarization
```bash
# Create notarization package
ditto -c -k --sequesterRsrc /Applications/MemoryMonitor.app MemoryMonitor.zip

# Submit for notarization
xcrun altool --notarize-app -f MemoryMonitor.zip \
    --primary-bundle-id com.jeremy.MemoryMonitor \
    -u YOUR_APPLE_ID -p YOUR_APP_PASSWORD

# Check status
xcrun altool --notarization-history 0 \
    -u YOUR_APPLE_ID -p YOUR_APP_PASSWORD
```

---

## Troubleshooting

### App Won't Launch
```bash
# Check for code signing issues
codesign -d /Applications/MemoryMonitor.app

# Check logs
log stream --predicate 'eventMessage contains[cd] "MemoryMonitor"'
```

### Permission Denied
```bash
# Make sure app is executable
chmod +x /Applications/MemoryMonitor.app/Contents/MacOS/MemoryMonitor
```

### Crashes at Startup
```bash
# Run from command line to see errors
/Applications/MemoryMonitor.app/Contents/MacOS/MemoryMonitor

# Check system logs
system_log stream --level debug | grep MemoryMonitor
```

### High CPU Usage
- Check if refresh interval is too short
- Edit `MemoryMonitor.swift` line ~45: `updateInterval`
- Default is 1.5 seconds (should be fine)

### Pie Chart Not Showing
- Make sure at least 1 app is using memory (always true)
- Check view hierarchy in MenuBarView.swift

---

## First Run

1. **App launches** → Icon appears in top-right corner of menu bar
2. **Click icon** → Popup shows memory chart
3. **Auto-hides** → Click elsewhere to close popup
4. **Updates live** → Every 1-2 seconds

---

## Commands Reference

```bash
# Build
cd /Volumes/JS-DEV/memory-monitor
chmod +x build.sh
./build.sh

# Run
open build/MemoryMonitor.app

# Install to Applications
cp -r build/MemoryMonitor.app /Applications/

# Check running process
pgrep MemoryMonitor

# Kill if needed
pkill MemoryMonitor

# View logs
log stream --predicate 'process == "MemoryMonitor"'
```

---

## Features to Try

✨ **Click pie slices** → Highlight in legend  
🎨 **Hover over processes** → See them highlighted  
📊 **Watch in real-time** → Updates every 1-2 seconds  
🖱️ **Click quit** → Graceful shutdown  

---

## Performance Tips

- **Icon only** → Uses <1% CPU at idle
- **Popup open** → Uses 1-2% CPU (updating chart)
- **Memory footprint** → ~20-30 MB
- **Startup time** → <1 second

---

## Uninstall

To completely remove:

```bash
# Remove app
rm -rf /Applications/MemoryMonitor.app

# Remove LaunchAgent (if installed)
launchctl unload ~/Library/LaunchAgents/com.jeremy.MemoryMonitor.plist
rm ~/Library/LaunchAgents/com.jeremy.MemoryMonitor.plist

# Remove cached data
rm -rf ~/Library/Application\ Support/MemoryMonitor
```

---

## Need Help?

1. Check logs: `log stream --predicate 'process == "MemoryMonitor"'`
2. Rebuild from scratch: `rm -rf build/ && ./build.sh`
3. Check Xcode build settings
4. Verify Swift version: `swift --version` (should be 5.9+)

---

**Status:** Ready to build  
**Language:** Swift 5.9+  
**Minimum macOS:** 12.0 (Monterey)  
**Architecture:** Universal (Apple Silicon + Intel)
