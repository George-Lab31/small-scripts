#!/usr/bin/env bash
# Keep all connected ADB devices awake permanently (for battery-less devices)

NETWORK="192.168.40"
ADB_PORT="5555"

echo "Scanning network ${NETWORK}.0/24 for ADB devices on port ${ADB_PORT}..."
echo ""

# Array to store discovered devices
DISCOVERED_DEVICES=()

# Scan the network range
for i in {1..255}; do
  IP="${NETWORK}.${i}"

  # Quick port check using timeout and nc (netcat)
  if timeout 0.2 nc -z "$IP" "$ADB_PORT" 2>/dev/null; then
    echo "Found device at ${IP}:${ADB_PORT}"
    DISCOVERED_DEVICES+=("${IP}:${ADB_PORT}")

    # Connect to the device
    adb connect "${IP}:${ADB_PORT}" >/dev/null 2>&1
  fi
done

echo ""

# Get all connected devices (excluding header line and offline devices)
DEVICE_LIST=$(adb devices | grep -v "List" | grep "device$" | awk '{print $1}')

if [ -z "$DEVICE_LIST" ]; then
  echo "❌ No devices found or connected. Discovered ${#DISCOVERED_DEVICES[@]} device(s) but couldn't connect."
  exit 1
fi

DEVICE_COUNT=$(echo "$DEVICE_LIST" | wc -l)
echo "Successfully connected to $DEVICE_COUNT device(s)"
echo ""

for device in $DEVICE_LIST
do
  echo "Device: $device"

  # Maximum screen timeout (essentially never)
  adb -s $device shell settings put system screen_off_timeout 2147483647
  echo "  ✓ Screen timeout set to maximum"

  # Stay awake during USB debugging (Developer Options setting)
  adb -s $device shell settings put global stay_on_while_plugged_in 7
  echo "  ✓ Stay awake enabled"

  # Disable sleep timeout
  adb -s $device shell settings put secure sleep_timeout -1
  echo "  ✓ Sleep timeout disabled"

  # Keep display on via power service
  adb -s $device shell svc power stayon true
  echo "  ✓ Power stay-on enabled"

  # Optional: Set brightness to medium level (0-255)
  adb -s $device shell settings put system screen_brightness 128
  echo "  ✓ Brightness set to 128/255"

  echo ""
done

echo "✅ All $DEVICE_COUNT device(s) configured to stay awake permanently"
