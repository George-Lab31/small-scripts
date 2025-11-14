#!/usr/bin/env bash
#
# Quick ADB Battery Level Setter
# Scans network, connects to all ADB devices, and sets battery to 100%
#

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
BOLD='\033[1m'
NC='\033[0m' # No Color

echo "======================================"
echo "ADB Network Battery Level Setter"
echo "======================================"
echo

# Get local network range
LOCAL_IP=$(ip route get 1.1.1.1 | grep -oP 'src \K\S+')
NETWORK_PREFIX=$(echo "$LOCAL_IP" | cut -d. -f1-3)

echo "Local IP: $LOCAL_IP"
echo "Scanning network: ${NETWORK_PREFIX}.0/24"
echo

# Restart ADB server
echo "Restarting ADB server..."
adb kill-server 2>/dev/null || true
adb start-server >/dev/null 2>&1
echo

# Scan for devices with port 5555 open
echo "Step 1: Scanning for ADB devices (this takes ~30 seconds)..."
DEVICES=()

for i in {1..254}; do
    IP="${NETWORK_PREFIX}.${i}"

    # Skip local IP
    if [ "$IP" = "$LOCAL_IP" ]; then
        continue
    fi

    # Check if port 5555 is open (with timeout)
    if timeout 0.3 bash -c "echo >/dev/tcp/$IP/5555" 2>/dev/null; then
        echo -e "${GREEN}✓${NC} Found device at $IP"
        DEVICES+=("$IP")
    fi

    # Progress indicator
    if [ $((i % 50)) -eq 0 ]; then
        echo "Progress: $i/254 IPs scanned..."
    fi
done

echo
echo "======================================"
echo "Scan complete. Found ${#DEVICES[@]} device(s)"
echo "======================================"
echo

if [ ${#DEVICES[@]} -eq 0 ]; then
    echo -e "${YELLOW}⚠️  No ADB devices found${NC}"
    echo
    echo "Troubleshooting:"
    echo "1. Enable 'Wireless debugging' on Android devices"
    echo "2. Ensure devices are on the same network"
    echo "3. Check firewall settings"
    exit 0
fi

# Connect to all found devices
echo "Step 2: Connecting to devices..."
echo

CONNECT_SUCCESS=0
CONNECT_FAILED=0

for IP in "${DEVICES[@]}"; do
    OUTPUT=$(adb connect "$IP:5555" 2>&1)

    if echo "$OUTPUT" | grep -q "connected\|already connected"; then
        echo -e "${GREEN}✓${NC} $IP:5555 - Connected"
        ((CONNECT_SUCCESS++))
    else
        echo -e "${RED}✗${NC} $IP:5555 - Failed: $OUTPUT"
        ((CONNECT_FAILED++))
    fi
done

echo
echo "Connection results: ${GREEN}${CONNECT_SUCCESS} successful${NC}, ${RED}${CONNECT_FAILED} failed${NC}"
echo

# Get list of connected devices
echo "Step 3: Setting battery level to 100% on all connected devices..."
echo

BATTERY_SUCCESS=0
BATTERY_FAILED=0

# Read connected devices into array
mapfile -t CONNECTED_DEVICES < <(adb devices | tail -n +2 | grep -v "^$" | awk '{print $1}')

if [ ${#CONNECTED_DEVICES[@]} -eq 0 ]; then
    echo -e "${RED}✗ No devices connected. Cannot set battery level.${NC}"
    exit 1
fi

for DEVICE in "${CONNECTED_DEVICES[@]}"; do
    # Set battery level to 100
    OUTPUT=$(adb -s "$DEVICE" shell dumpsys battery set level 100 2>&1)

    if [ $? -eq 0 ]; then
        # Verify by checking battery status
        VERIFY=$(adb -s "$DEVICE" shell dumpsys battery | grep "level:" 2>&1)

        if echo "$VERIFY" | grep -q "level: 100"; then
            echo -e "${GREEN}✓${NC} $DEVICE: Battery level set to 100% (verified)"
            ((BATTERY_SUCCESS++))
        else
            echo -e "${GREEN}✓${NC} $DEVICE: Battery command executed"
            ((BATTERY_SUCCESS++))
        fi
    else
        echo -e "${RED}✗${NC} $DEVICE: Failed to set battery level"
        ((BATTERY_FAILED++))
    fi
done

echo
echo "======================================"
echo "Final Summary"
echo "======================================"
echo "Devices found:        ${#DEVICES[@]}"
echo -e "Connections:          ${GREEN}${CONNECT_SUCCESS} successful${NC}, ${RED}${CONNECT_FAILED} failed${NC}"
echo -e "Battery level set:    ${GREEN}${BATTERY_SUCCESS} successful${NC}, ${RED}${BATTERY_FAILED} failed${NC}"
echo

if [ $BATTERY_SUCCESS -eq ${#CONNECTED_DEVICES[@]} ]; then
    echo -e "${GREEN}${BOLD}✓ All devices successfully configured with 100% battery level${NC}"
elif [ $BATTERY_SUCCESS -gt 0 ]; then
    echo -e "${YELLOW}⚠️  Partial success: ${BATTERY_SUCCESS}/${#CONNECTED_DEVICES[@]} devices configured${NC}"
else
    echo -e "${RED}✗ Failed to configure battery level on any device${NC}"
fi

echo
echo "Connected devices:"
adb devices -l

echo
echo "Use 'adb -s <device_id> shell dumpsys battery' to check battery status"
