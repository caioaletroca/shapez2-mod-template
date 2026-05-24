#!/usr/bin/env bash
# generate-stubs.sh — Generate reference assemblies from game DLLs using JetBrains Refasmer.
# These stubs contain only type/method signatures (no implementation) and are safe to distribute.
#
# Usage:
#   ./scripts/generate-stubs.sh
#   SPZ2_PATH=/path/to/game SPZ2_SHIFTER=/path/to/ShapezShifter.dll ./scripts/generate-stubs.sh
#   ./scripts/generate-stubs.sh /path/to/game /path/to/ShapezShifter.dll

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
LIB_DIR="$PROJECT_ROOT/lib"

# Find the .csproj file
CSPROJ=$(find "$PROJECT_ROOT" -maxdepth 1 -name "*.csproj" | head -1)
if [[ -z "$CSPROJ" ]]; then
    echo "ERROR: No .csproj file found in $PROJECT_ROOT"
    exit 1
fi

# Accept paths from arguments or environment variables
SPZ2_PATH="${1:-${SPZ2_PATH:-}}"
SPZ2_SHIFTER="${2:-${SPZ2_SHIFTER:-}}"

if [[ -z "$SPZ2_PATH" ]]; then
    echo "ERROR: SPZ2_PATH not set. Provide as env var or first argument."
    echo "  SPZ2_PATH = path to shapez 2_Data/Managed (contains game DLLs)"
    echo "Usage: $0 <SPZ2_PATH> <SPZ2_SHIFTER>"
    exit 1
fi

if [[ -z "$SPZ2_SHIFTER" ]]; then
    echo "ERROR: SPZ2_SHIFTER not set. Provide as env var or second argument."
    echo "  SPZ2_SHIFTER = path to ShapezShifter.dll"
    echo "Usage: $0 <SPZ2_PATH> <SPZ2_SHIFTER>"
    exit 1
fi

# Normalize paths (handle Windows backslashes)
SPZ2_PATH="${SPZ2_PATH//\\//}"
SPZ2_SHIFTER="${SPZ2_SHIFTER//\\//}"

# Verify paths exist
if [[ ! -d "$SPZ2_PATH" ]]; then
    echo "ERROR: SPZ2_PATH directory does not exist: $SPZ2_PATH"
    exit 1
fi

if [[ ! -f "$SPZ2_SHIFTER" ]]; then
    echo "ERROR: SPZ2_SHIFTER file does not exist: $SPZ2_SHIFTER"
    exit 1
fi

# Install Refasmer if not present
if ! command -v refasmer &>/dev/null; then
    echo "Installing JetBrains.Refasmer.CliTool..."
    dotnet tool install -g JetBrains.Refasmer.CliTool
    echo ""
fi

# Create lib directory
mkdir -p "$LIB_DIR"

echo "Reading references from $CSPROJ..."
echo ""

SUCCESS=0
FAILED=0
TOTAL=0

# Extract DLL filenames from HintPath entries using $(GameLibPath)\*.dll pattern
while IFS= read -r line; do
    dll_name=$(echo "$line" | sed -n 's/.*\$(GameLibPath)[\\\/]\(.*\.dll\).*/\1/p')
    if [[ -n "$dll_name" ]]; then
        TOTAL=$((TOTAL + 1))
        src="$SPZ2_PATH/$dll_name"
        dst="$LIB_DIR/$dll_name"

        if [[ ! -f "$src" ]]; then
            echo "  SKIP  $dll_name (not found at $src)"
            FAILED=$((FAILED + 1))
            continue
        fi

        if refasmer --all -v -o "$dst" "$src" 2>/dev/null; then
            echo "  OK    $dll_name"
            SUCCESS=$((SUCCESS + 1))
        else
            echo "  FAIL  $dll_name"
            FAILED=$((FAILED + 1))
        fi
    fi
done < "$CSPROJ"

# Process ShapezShifter reference
TOTAL=$((TOTAL + 1))
shifter_name=$(basename "$SPZ2_SHIFTER")
dst="$LIB_DIR/$shifter_name"

if refasmer --all -v -o "$dst" "$SPZ2_SHIFTER" 2>/dev/null; then
    echo "  OK    $shifter_name"
    SUCCESS=$((SUCCESS + 1))
else
    echo "  FAIL  $shifter_name"
    FAILED=$((FAILED + 1))
fi

echo ""
echo "=== Summary ==="
echo "Total:   $TOTAL"
echo "Success: $SUCCESS"
echo "Failed:  $FAILED"
echo "Output:  $LIB_DIR/"
echo ""

if [[ $FAILED -gt 0 ]]; then
    echo "WARNING: Some stubs failed to generate. Check the output above."
    exit 1
fi

echo "All stubs generated successfully. Commit the lib/ directory to your repo."
