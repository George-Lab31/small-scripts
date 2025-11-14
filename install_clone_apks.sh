#!/usr/bin/env bash
# Install all Instagram clone APKs to a target device
# Usage: ./install_clone_apks.sh <device_ip:port>
# Example: ./install_clone_apks.sh 192.168.40.182:6001

set -e  # Exit on error

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APK_DIR="${SCRIPT_DIR}/instagram_clone_apks"

# Check if device parameter is provided
if [ -z "$1" ]; then
    echo "❌ Error: Device IP:PORT parameter required"
    echo ""
    echo "Usage: $0 <device_ip:port>"
    echo "Example: $0 192.168.40.182:6001"
    echo ""
    exit 1
fi

DEVICE="$1"

echo "========================================="
echo "Instagram Clone APK Installer"
echo "========================================="
echo "Target device: ${DEVICE}"
echo "APK directory: ${APK_DIR}"
echo ""

# Check if APK directory exists
if [ ! -d "${APK_DIR}" ]; then
    echo "❌ Error: APK directory not found at ${APK_DIR}"
    echo "Please run extract_clone_apks.sh first to extract APKs."
    exit 1
fi

# Count available APKs
apk_count=$(ls -1 ${APK_DIR}/*.apk 2>/dev/null | wc -l)
if [ ${apk_count} -eq 0 ]; then
    echo "❌ Error: No APK files found in ${APK_DIR}"
    echo "Please run extract_clone_apks.sh first to extract APKs."
    exit 1
fi

echo "Found ${apk_count} APK files to install"
echo ""

# Connect to device
echo "Connecting to device ${DEVICE}..."
if adb connect ${DEVICE} > /dev/null 2>&1; then
    echo "✅ Connected to ${DEVICE}"
else
    echo "❌ Failed to connect to ${DEVICE}"
    echo "Please ensure:"
    echo "  1. Device is powered on and ADB is enabled"
    echo "  2. Device is accessible on the network"
    echo "  3. ADB port is correct (usually 5555 or 6001)"
    exit 1
fi
echo ""

# Verify device is accessible
echo "Verifying device accessibility..."
if ! adb -s ${DEVICE} shell echo "test" > /dev/null 2>&1; then
    echo "❌ Cannot communicate with device ${DEVICE}"
    exit 1
fi
echo "✅ Device is accessible"
echo ""

# Disable Google Play Protect verification to bypass security warnings
echo "Disabling Google Play Protect verification..."
adb -s ${DEVICE} shell settings put global package_verifier_enable 0 > /dev/null 2>&1
adb -s ${DEVICE} shell settings put global verifier_verify_adb_installs 0 > /dev/null 2>&1
echo "✅ Play Protect verification disabled"
echo ""

# Install each APK
echo "Starting APK installation..."
echo ""

count=0
success=0
failed=0
failed_packages=()

for apk_file in ${APK_DIR}/*.apk; do
    count=$((count + 1))
    package_name=$(basename ${apk_file} .apk)

    echo "[${count}/${apk_count}] Installing ${package_name}..."

    # Install APK with flags to bypass security checks
    # -r: replace existing app
    # -t: allow test packages
    # -d: allow version downgrade
    # -g: grant all runtime permissions
    if adb -s ${DEVICE} install -r -t -d -g "${apk_file}" > /dev/null 2>&1; then
        echo "  ✅ Installed successfully"
        success=$((success + 1))
    else
        echo "  ❌ Installation failed"
        failed=$((failed + 1))
        failed_packages+=("${package_name}")
    fi
    echo ""
done

# Re-enable Google Play Protect verification (optional - uncomment if desired)
# echo "Re-enabling Google Play Protect verification..."
# adb -s ${DEVICE} shell settings put global package_verifier_enable 1 > /dev/null 2>&1
# adb -s ${DEVICE} shell settings put global verifier_verify_adb_installs 1 > /dev/null 2>&1
# echo "✅ Play Protect verification re-enabled"
# echo ""

echo "========================================="
echo "Installation Complete!"
echo "========================================="
echo "Device: ${DEVICE}"
echo "Total APKs: ${apk_count}"
echo "Successfully installed: ${success}"
echo "Failed: ${failed}"

if [ ${failed} -gt 0 ]; then
    echo ""
    echo "Failed packages:"
    for pkg in "${failed_packages[@]}"; do
        echo "  - ${pkg}"
    done
    exit 1
fi

echo ""
echo "✅ All Instagram clones installed successfully!"
echo "========================================="
