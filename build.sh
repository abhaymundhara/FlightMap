#!/bin/bash
set -e

echo "=== Building MapFlight macOS Application ==="

# Define paths
APP_DIR="MapFlight.app"
MACOS_DIR="$APP_DIR/Contents/MacOS"
RESOURCES_DIR="$APP_DIR/Contents/Resources"

# 1. Clean existing app bundle
if [ -d "$APP_DIR" ]; then
    echo "Cleaning existing build..."
    rm -rf "$APP_DIR"
fi

# 2. Recreate directory structure
echo "Creating application bundle directory structure..."
mkdir -p "$MACOS_DIR"
mkdir -p "$RESOURCES_DIR"

# 3. Copy Plist
echo "Copying Info.plist..."
cp Resources/Info.plist "$APP_DIR/Contents/Info.plist"

# 4. Compile Swift sources
echo "Compiling Swift files..."
swiftc \
  -sdk "$(xcrun --show-sdk-path -sdk macosx)" \
  -O \
  -o "$MACOS_DIR/MapFlight" \
  Sources/*.swift \
  -framework SwiftUI \
  -framework MapKit \
  -framework ScreenCaptureKit \
  -framework AVFoundation \
  -framework CoreMedia \
  -framework CoreGraphics \
  -framework AppKit

# 5. Apply ad-hoc codesigning (crucial for ScreenCaptureKit permissions)
echo "Signing application bundle..."
codesign -s - -f "$APP_DIR"

echo "=== Build Successful! ==="
echo "You can launch the app using: open $APP_DIR"
