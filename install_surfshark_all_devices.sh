#!/usr/bin/env bash

# Install Surfshark APK on ADB devices (TCP/IP)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APK_PATH="${SCRIPT_DIR}/surfshark/Surfshark.apk"
ADB_PORT="5555"

# Check if APK exists
if [ ! -f "$APK_PATH" ]; then
    echo "Error: APK file not found at $APK_PATH"
    exit 1
fi

# Function to expand IP range notation
expand_ip_range() {
    local ip_spec="$1"

    # Check if it contains a dash (range notation like 192.168.40.182-192)
    if [[ "$ip_spec" =~ ^([0-9]+\.[0-9]+\.[0-9]+\.)([0-9]+)-([0-9]+)$ ]]; then
        local base_ip="${BASH_REMATCH[1]}"
        local start="${BASH_REMATCH[2]}"
        local end="${BASH_REMATCH[3]}"

        for ((i=start; i<=end; i++)); do
            echo "${base_ip}${i}"
        done
    else
        # Not a range, just return the IP as-is
        echo "$ip_spec"
    fi
}

# Parse command-line arguments
DEVICE_IPS=()

if [ $# -eq 0 ]; then
    echo "Usage: $0 --device <ip_or_range> [--device <ip_or_range> ...]"
    echo ""
    echo "Examples:"
    echo "  $0 --device 192.168.40.182-192"
    echo "  $0 --device 192.168.40.111 --device 192.168.40.120"
    echo "  $0 --device 192.168.40.109-112 --device 192.168.40.131"
    echo ""
    exit 1
fi

while [[ $# -gt 0 ]]; do
    case "$1" in
        --device)
            if [ -z "$2" ]; then
                echo "Error: --device requires an IP address or range"
                exit 1
            fi
            # Expand the IP range and add to array
            while IFS= read -r ip; do
                DEVICE_IPS+=("$ip")
            done < <(expand_ip_range "$2")
            shift 2
            ;;
        *)
            echo "Unknown option: $1"
            exit 1
            ;;
    esac
done

if [ ${#DEVICE_IPS[@]} -eq 0 ]; then
    echo "Error: No devices specified"
    exit 1
fi

echo "Target devices:"
printf "  - %s\n" "${DEVICE_IPS[@]}"
echo ""

echo "Connecting to devices..."
CONNECTED_DEVICES=()

# Connect to each device
for IP in "${DEVICE_IPS[@]}"; do
    echo "Connecting to $IP:$ADB_PORT..."
    if adb connect "$IP:$ADB_PORT" > /dev/null 2>&1; then
        echo "✓ Connected to $IP:$ADB_PORT"
        CONNECTED_DEVICES+=("$IP:$ADB_PORT")
    else
        echo "✗ Failed to connect to $IP:$ADB_PORT"
    fi
done

if [ ${#CONNECTED_DEVICES[@]} -eq 0 ]; then
    echo ""
    echo "No devices connected. Exiting."
    exit 1
fi

echo ""
echo "Successfully connected to ${#CONNECTED_DEVICES[@]} device(s)"
echo ""

# Counter for success/failure
SUCCESS_COUNT=0
FAIL_COUNT=0

# Install APK on each device
for DEVICE in "${CONNECTED_DEVICES[@]}"; do
    echo "Installing Surfshark on device: $DEVICE"

    if adb -s "$DEVICE" install -r "$APK_PATH"; then
        echo "✓ Successfully installed on $DEVICE"
        ((SUCCESS_COUNT++))
    else
        echo "✗ Failed to install on $DEVICE"
        ((FAIL_COUNT++))
    fi
    echo ""
done

# Summary
echo "========================="
echo "Installation Summary:"
echo "  Successful: $SUCCESS_COUNT"
echo "  Failed: $FAIL_COUNT"
echo "  Total devices: $((SUCCESS_COUNT + FAIL_COUNT))"
echo "========================="
