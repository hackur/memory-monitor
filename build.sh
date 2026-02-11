#!/bin/bash
# Build script for Memory Monitor macOS app

set -e

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUILD_DIR="$PROJECT_DIR/build"
APP_NAME="MemoryMonitor"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"

echo "🔨 Building Memory Monitor..."
echo "Project directory: $PROJECT_DIR"
echo ""

# Clean and create build directory
rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"

# Get all Swift files (exclude Package.swift)
SWIFT_FILES=$(find "$PROJECT_DIR" -maxdepth 1 -name "*.swift" ! -name "Package.swift" | tr '\n' ' ')

if [ -z "$SWIFT_FILES" ]; then
    echo "❌ No Swift files found!"
    exit 1
fi

echo "📦 Compiling Swift sources..."
echo "Files: $SWIFT_FILES"

# Detect architecture
ARCH=$(uname -m)
echo "Architecture: $ARCH"

# Compile
swiftc \
    -target ${ARCH}-apple-macosx12.0 \
    -parse-as-library \
    -import-objc-header "$PROJECT_DIR/BridgingHeader.h" \
    -O \
    -o "$BUILD_DIR/$APP_NAME" \
    $SWIFT_FILES \
    -framework Foundation \
    -framework AppKit \
    -framework Combine

echo "✅ Compilation successful!"
echo ""

# Create .app bundle
echo "📦 Creating app bundle..."
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

# Move binary
mv "$BUILD_DIR/$APP_NAME" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"

# Copy Info.plist
cp "$PROJECT_DIR/Info.plist" "$APP_BUNDLE/Contents/"

# Create PkgInfo
echo -n "APPL????" > "$APP_BUNDLE/Contents/PkgInfo"

echo ""
echo "✅ Build successful!"
echo "📍 Output: $APP_BUNDLE"
echo ""
echo "To run:"
echo "  open $APP_BUNDLE"
