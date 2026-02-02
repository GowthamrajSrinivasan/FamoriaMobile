#!/bin/bash
# Full rebuild script for Famoria Mobile
# This script performs a complete clean rebuild to apply AndroidManifest changes

set -e

echo "🧹 Step 1: Cleaning build artifacts..."
flutter clean

echo "📦 Step 2: Getting dependencies..."
flutter pub get

echo "🔨 Step 3: Full rebuild and install..."
flutter run -d RZCW80WSE6L --verbose

echo "✅ Rebuild complete!"
