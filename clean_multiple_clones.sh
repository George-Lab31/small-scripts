#!/usr/bin/env bash
# Clean or reinstall multiple Instagram clones on a target device
# Usage: ./clean_multiple_clones.sh <device_ip:port> <clone_numbers> [--reinstall|--clear-data]
# Example: ./clean_multiple_clones.sh 192.168.40.120:5555 "1,5,10-15" --clear-data

set -e  # Exit on error

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Default mode
MODE="clear-data"

# Parse arguments
if [ -z "$1" ] || [ -z "$2" ]; then
    echo "❌ Error: Missing required parameters"
    echo ""
    echo "Usage: $0 <device_ip:port> <clone_numbers> [--reinstall|--clear-data]"
    echo ""
    echo "Examples:"
    echo "  $0 192.168.40.120:5555 \"1,5,10\" --clear-data        # Clean clones 1, 5, and 10"
    echo "  $0 192.168.40.120:5555 \"1-5\" --clear-data           # Clean clones 1 through 5"
    echo "  $0 192.168.40.120:5555 \"1,3,10-15,20\" --reinstall   # Mixed range"
    echo "  $0 192.168.40.120:5555 \"all\" --clear-data           # Clean all 32 clones"
    echo ""
    echo "Modes:"
    echo "  --clear-data   Clear all app data (keeps app installed) [DEFAULT]"
    echo "  --reinstall    Uninstall and reinstall the clones (fresh install)"
    echo ""
    echo "Clone number formats:"
    echo "  Single: \"5\""
    echo "  Multiple: \"1,5,10\""
    echo "  Range: \"1-10\""
    echo "  Mixed: \"1,3,5-10,15\""
    echo "  All: \"all\" (cleans all 32 clones)"
    echo ""
    exit 1
fi

DEVICE="$1"
CLONE_SPEC="$2"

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

# Function to parse clone number specification
parse_clone_numbers() {
    local spec="$1"
    local numbers=()

    # Handle "all" keyword
    if [ "$spec" = "all" ]; then
        for i in $(seq 1 32); do
            numbers+=($i)
        done
        echo "${numbers[@]}"
        return
    fi

    # Split by comma
    IFS=',' read -ra PARTS <<< "$spec"

    for part in "${PARTS[@]}"; do
        # Remove spaces
        part=$(echo "$part" | tr -d ' ')

        # Check if it's a range (e.g., "1-10")
        if [[ "$part" =~ ^([0-9]+)-([0-9]+)$ ]]; then
            start="${BASH_REMATCH[1]}"
            end="${BASH_REMATCH[2]}"

            # Validate range
            if [ "$start" -gt "$end" ]; then
                echo "❌ Error: Invalid range $start-$end (start > end)" >&2
                exit 1
            fi
            if [ "$start" -lt 1 ] || [ "$end" -gt 32 ]; then
                echo "❌ Error: Range $start-$end out of bounds (must be 1-32)" >&2
                exit 1
            fi

            # Add all numbers in range
            for i in $(seq $start $end); do
                numbers+=($i)
            done
        # Check if it's a single number
        elif [[ "$part" =~ ^[0-9]+$ ]]; then
            if [ "$part" -lt 1 ] || [ "$part" -gt 32 ]; then
                echo "❌ Error: Clone number $part out of bounds (must be 1-32)" >&2
                exit 1
            fi
            numbers+=($part)
        else
            echo "❌ Error: Invalid clone specification: $part" >&2
            exit 1
        fi
    done

    # Remove duplicates and sort
    echo "${numbers[@]}" | tr ' ' '\n' | sort -nu | tr '\n' ' '
}

# Parse clone numbers
CLONE_NUMBERS=($(parse_clone_numbers "$CLONE_SPEC"))

if [ ${#CLONE_NUMBERS[@]} -eq 0 ]; then
    echo "❌ Error: No valid clone numbers found"
    exit 1
fi

echo "========================================="
echo "Instagram Multiple Clone Cleaner"
echo "========================================="
echo "Target device: ${DEVICE}"
echo "Clones to clean: ${CLONE_NUMBERS[@]}"
echo "Total clones: ${#CLONE_NUMBERS[@]}"
echo "Mode: ${MODE}"
echo ""

# Connect to device once (verify connectivity)
echo "Connecting to device ${DEVICE}..."
if adb connect ${DEVICE} > /dev/null 2>&1; then
    echo "✅ Connected to ${DEVICE}"
else
    echo "❌ Failed to connect to ${DEVICE}"
    exit 1
fi

if ! adb -s ${DEVICE} shell echo "test" > /dev/null 2>&1; then
    echo "❌ Cannot communicate with device ${DEVICE}"
    exit 1
fi
echo "✅ Device is accessible"
echo ""

# Ask for confirmation if cleaning many clones
if [ ${#CLONE_NUMBERS[@]} -gt 5 ]; then
    echo "⚠️  You are about to clean ${#CLONE_NUMBERS[@]} clones"
    echo ""
    read -p "Continue? (y/N): " -n 1 -r
    echo ""
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        echo "❌ Cancelled by user"
        exit 0
    fi
    echo ""
fi

# Clean each clone
success=0
failed=0
skipped=0
failed_clones=()

for clone_num in "${CLONE_NUMBERS[@]}"; do
    echo "========================================="
    echo "Processing Clone #${clone_num}"
    echo "========================================="

    # Call clean_clone.sh for each clone
    if "${SCRIPT_DIR}/clean_clone.sh" "${DEVICE}" "${clone_num}" "--${MODE}"; then
        success=$((success + 1))
    else
        # Check exit code - 0 means success, non-zero could be failure or skip
        exit_code=$?
        if [ $exit_code -eq 0 ]; then
            success=$((success + 1))
        else
            # Check if it was because clone wasn't installed
            failed=$((failed + 1))
            failed_clones+=("${clone_num}")
        fi
    fi
    echo ""
done

echo "========================================="
echo "Bulk Cleaning Complete!"
echo "========================================="
echo "Device: ${DEVICE}"
echo "Mode: ${MODE}"
echo "Total clones processed: ${#CLONE_NUMBERS[@]}"
echo "Successfully cleaned: ${success}"
echo "Failed/Not installed: ${failed}"

if [ ${failed} -gt 0 ]; then
    echo ""
    echo "Failed clones:"
    for clone_num in "${failed_clones[@]}"; do
        echo "  - Clone #${clone_num}"
    done
fi

echo ""
if [ ${success} -eq ${#CLONE_NUMBERS[@]} ]; then
    echo "✅ All clones cleaned successfully!"
else
    echo "⚠️  Some clones could not be cleaned (see above)"
fi
echo "========================================="
