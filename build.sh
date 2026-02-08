#!/bin/bash
# Build script for Memory Monitor macOS app

set -e

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUILD_DIR="$PROJECT_DIR/build"
APP_NAME="MemoryMonitor"

echo "🔨 Building Memory Monitor..."
echo "Project directory: $PROJECT_DIR"
echo ""

# Create build directory
mkdir -p "$BUILD_DIR"

# Compile Swift files
echo "📦 Compiling Swift sources..."

# Get all Swift files
SWIFT_FILES=$(find "$PROJECT_DIR" -maxdepth 1 -name "*.swift" | tr '\n' ' ')

if [ -z "$SWIFT_FILES" ]; then
    echo "❌ No Swift files found!"
    exit 1
fi

# Use swiftc to compile
swiftc \
    -target arm64-apple-macosx12.0 \
    -target x86_64-apple-macosx12.0 \
    -parse-as-library \
    -import-objc-header "$PROJECT_DIR/BridgingHeader.h" \
    -O \
    -o "$BUILD_DIR/$APP_NAME" \
    $SWIFT_FILES \
    -framework Foundation \
    -framework AppKit \
    -framework Combine

echo ""
echo "✅ Build successful!"
echo "📍 Output: $BUILD_DIR/$APP_NAME"
echo ""
echo "To run the app:"
echo "  open $BUILD_DIR/$APP_NAME"
