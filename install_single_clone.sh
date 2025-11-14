#!/usr/bin/env bash
# Install a single Instagram clone APK to a target device
# Usage: ./install_single_clone.sh <device_ip:port> <clone_number>
# Example: ./install_single_clone.sh 192.168.40.120:5555 5

set -e  # Exit on error

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APK_DIR="${SCRIPT_DIR}/instagram_clone_apks"

# Check if parameters are provided
if [ -z "$1" ] || [ -z "$2" ]; then
    echo "❌ Error: Missing required parameters"
    echo ""
    echo "Usage: $0 <device_ip:port> <clone_number>"
    echo "Example: $0 192.168.40.120:5555 5"
    echo ""
    echo "Available clones: 1-32"
    echo "  Clones 1-22: androie to androiz"
    echo "  Clones 23-25: androic, androib, androia"
    echo "  Clones 26-32: androjd to androjj"
    echo ""
    exit 1
fi

DEVICE="$1"
CLONE_NUM="$2"

# Validate clone number
if ! [[ "$CLONE_NUM" =~ ^[0-9]+$ ]] || [ "$CLONE_NUM" -lt 1 ] || [ "$CLONE_NUM" -gt 32 ]; then
    echo "❌ Error: Clone number must be between 1 and 32"
    exit 1
fi

echo "========================================="
echo "Instagram Single Clone Installer"
echo "========================================="
echo "Target device: ${DEVICE}"
echo "Clone number: ${CLONE_NUM}"
echo ""

# Map clone number to package name
# Clone 1-22: androie to androiz (e-z alphabetically)
# Clone 23-25: androic, androib, androia (reverse: c, b, a)
# Clone 26-32: androjd to androjj (d-j alphabetically)
if [ "$CLONE_NUM" -le 22 ]; then
    # Clones 1-22: androie to androiz
    # Clone 1 = 'e' (ASCII 101), Clone 22 = 'z' (ASCII 122)
    SUFFIX=$(printf "\\$(printf '%03o' $((100 + CLONE_NUM)))")
    PACKAGE_NAME="com.instagram.androi${SUFFIX}"
elif [ "$CLONE_NUM" -eq 23 ]; then
    # Clone 23 = androic
    PACKAGE_NAME="com.instagram.androic"
elif [ "$CLONE_NUM" -eq 24 ]; then
    # Clone 24 = androib
    PACKAGE_NAME="com.instagram.androib"
elif [ "$CLONE_NUM" -eq 25 ]; then
    # Clone 25 = androia
    PACKAGE_NAME="com.instagram.androia"
else
    # Clones 26-32: androjd to androjj
    # Clone 26 = 'd' (ASCII 100), Clone 32 = 'j' (ASCII 106)
    # Formula: ASCII = 100 + (CLONE_NUM - 26) = 74 + CLONE_NUM
    SUFFIX=$(printf "\\$(printf '%03o' $((74 + CLONE_NUM)))")
    PACKAGE_NAME="com.instagram.androj${SUFFIX}"
fi
APK_FILE="${APK_DIR}/${PACKAGE_NAME}.apk"

echo "Package name: ${PACKAGE_NAME}"
echo "APK file: ${APK_FILE}"
echo ""

# Check if APK exists
if [ ! -f "${APK_FILE}" ]; then
    echo "❌ Error: APK file not found at ${APK_FILE}"
    echo "Please run extract_clone_apks.sh first to extract APKs."
    exit 1
fi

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

# Disable Google Play Protect verification
echo "Disabling Google Play Protect verification..."
adb -s ${DEVICE} shell settings put global package_verifier_enable 0 > /dev/null 2>&1
adb -s ${DEVICE} shell settings put global verifier_verify_adb_installs 0 > /dev/null 2>&1
echo "✅ Play Protect verification disabled"
echo ""

# Install APK
echo "Installing ${PACKAGE_NAME}..."
if adb -s ${DEVICE} install -r -t -d -g "${APK_FILE}"; then
    echo ""
    echo "========================================="
    echo "✅ Installation Successful!"
    echo "========================================="
    echo "Device: ${DEVICE}"
    echo "Clone #${CLONE_NUM}: ${PACKAGE_NAME}"
    echo ""
    echo "You can now launch the clone with:"
    echo "adb -s ${DEVICE} shell am start -n ${PACKAGE_NAME}/com.instagram.mainactivity.LauncherActivity"
    echo "========================================="
else
    echo ""
    echo "========================================="
    echo "❌ Installation Failed!"
    echo "========================================="
    echo "Clone #${CLONE_NUM}: ${PACKAGE_NAME}"
    exit 1
fi
