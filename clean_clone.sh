#!/usr/bin/env bash
# Clean or reinstall a single Instagram clone on a target device
# Usage: ./clean_clone.sh <device_ip:port> <clone_number> [--reinstall|--clear-data]
# Example: ./clean_clone.sh 192.168.40.120:5555 5 --clear-data

set -e  # Exit on error

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APK_DIR="${SCRIPT_DIR}/instagram_clone_apks"

# Default mode
MODE="clear-data"

# Parse arguments
if [ -z "$1" ] || [ -z "$2" ]; then
    echo "❌ Error: Missing required parameters"
    echo ""
    echo "Usage: $0 <device_ip:port> <clone_number> [--reinstall|--clear-data]"
    echo ""
    echo "Examples:"
    echo "  $0 192.168.40.120:5555 5 --clear-data    # Clear data only (faster)"
    echo "  $0 192.168.40.120:5555 5 --reinstall     # Full reinstall"
    echo ""
    echo "Modes:"
    echo "  --clear-data   Clear all app data (keeps app installed) [DEFAULT]"
    echo "  --reinstall    Uninstall and reinstall the clone (fresh install)"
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

# Parse mode flag
if [ -n "$3" ]; then
    case "$3" in
        --reinstall)
            MODE="reinstall"
            ;;
        --clear-data)
            MODE="clear-data"
            ;;
        *)
            echo "❌ Error: Invalid mode '$3'"
            echo "Valid modes: --reinstall, --clear-data"
            exit 1
            ;;
    esac
fi

# Validate clone number
if ! [[ "$CLONE_NUM" =~ ^[0-9]+$ ]] || [ "$CLONE_NUM" -lt 1 ] || [ "$CLONE_NUM" -gt 32 ]; then
    echo "❌ Error: Clone number must be between 1 and 32"
    exit 1
fi

echo "========================================="
echo "Instagram Clone Cleaner"
echo "========================================="
echo "Target device: ${DEVICE}"
echo "Clone number: ${CLONE_NUM}"
echo "Mode: ${MODE}"
echo ""

# Map clone number to package name (same logic as install_single_clone.sh)
if [ "$CLONE_NUM" -le 22 ]; then
    # Clones 1-22: androie to androiz
    SUFFIX=$(printf "\\$(printf '%03o' $((100 + CLONE_NUM)))")
    PACKAGE_NAME="com.instagram.androi${SUFFIX}"
elif [ "$CLONE_NUM" -eq 23 ]; then
    PACKAGE_NAME="com.instagram.androic"
elif [ "$CLONE_NUM" -eq 24 ]; then
    PACKAGE_NAME="com.instagram.androib"
elif [ "$CLONE_NUM" -eq 25 ]; then
    PACKAGE_NAME="com.instagram.androia"
else
    # Clones 26-32: androjd to androjj
    SUFFIX=$(printf "\\$(printf '%03o' $((74 + CLONE_NUM)))")
    PACKAGE_NAME="com.instagram.androj${SUFFIX}"
fi

APK_FILE="${APK_DIR}/${PACKAGE_NAME}.apk"

echo "Package name: ${PACKAGE_NAME}"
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

# Check if clone is installed
echo "Checking if clone is installed..."
if ! adb -s ${DEVICE} shell pm list packages | grep -q "^package:${PACKAGE_NAME}$"; then
    echo "❌ Clone ${CLONE_NUM} (${PACKAGE_NAME}) is not installed on device"
    echo ""
    echo "Install it first with:"
    echo "  ./install_single_clone.sh ${DEVICE} ${CLONE_NUM}"
    exit 1
fi
echo "✅ Clone is installed"
echo ""

# Execute based on mode
if [ "$MODE" = "clear-data" ]; then
    # Clear app data only (faster)
    echo "Clearing all data for ${PACKAGE_NAME}..."

    # Force stop the app first
    echo "  Stopping app..."
    adb -s ${DEVICE} shell am force-stop ${PACKAGE_NAME} 2>/dev/null || true

    # Clear app data
    echo "  Clearing data..."
    if adb -s ${DEVICE} shell pm clear ${PACKAGE_NAME} > /dev/null 2>&1; then
        echo "  ✅ Data cleared successfully"
    else
        echo "  ❌ Failed to clear data"
        exit 1
    fi

    echo ""
    echo "========================================="
    echo "✅ Clone Cleaned Successfully!"
    echo "========================================="
    echo "Device: ${DEVICE}"
    echo "Clone #${CLONE_NUM}: ${PACKAGE_NAME}"
    echo "Mode: Clear data only"
    echo ""
    echo "The clone is now fresh and ready for a new account."
    echo "The app remains installed - no reinstallation needed."
    echo "========================================="

elif [ "$MODE" = "reinstall" ]; then
    # Full reinstall (uninstall + reinstall)
    echo "Uninstalling ${PACKAGE_NAME}..."

    # Force stop the app first
    echo "  Stopping app..."
    adb -s ${DEVICE} shell am force-stop ${PACKAGE_NAME} 2>/dev/null || true

    # Uninstall
    echo "  Uninstalling..."
    if adb -s ${DEVICE} uninstall ${PACKAGE_NAME} > /dev/null 2>&1; then
        echo "  ✅ Uninstalled successfully"
    else
        echo "  ❌ Failed to uninstall"
        exit 1
    fi
    echo ""

    # Check if APK exists for reinstallation
    if [ ! -f "${APK_FILE}" ]; then
        echo "⚠️  APK file not found at ${APK_FILE}"
        echo ""
        echo "Clone uninstalled but cannot reinstall."
        echo "To reinstall manually, run:"
        echo "  ./extract_clone_apks.sh  # Extract APKs first"
        echo "  ./install_single_clone.sh ${DEVICE} ${CLONE_NUM}"
        exit 0
    fi

    # Reinstall
    echo "Reinstalling ${PACKAGE_NAME}..."

    # Disable Google Play Protect verification
    echo "  Disabling Play Protect..."
    adb -s ${DEVICE} shell settings put global package_verifier_enable 0 > /dev/null 2>&1
    adb -s ${DEVICE} shell settings put global verifier_verify_adb_installs 0 > /dev/null 2>&1

    # Install APK
    echo "  Installing APK..."
    if adb -s ${DEVICE} install -r -t -d -g "${APK_FILE}" > /dev/null 2>&1; then
        echo "  ✅ Reinstalled successfully"
    else
        echo "  ❌ Failed to reinstall"
        exit 1
    fi

    echo ""
    echo "========================================="
    echo "✅ Clone Reinstalled Successfully!"
    echo "========================================="
    echo "Device: ${DEVICE}"
    echo "Clone #${CLONE_NUM}: ${PACKAGE_NAME}"
    echo "Mode: Full reinstall"
    echo ""
    echo "The clone is now fresh and ready for a new account."
    echo "========================================="
fi
