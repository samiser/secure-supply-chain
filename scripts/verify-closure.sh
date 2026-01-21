#!/usr/bin/env bash
# Verify the closure by showing all inputs and their hashes
set -euo pipefail

TARGET="${1:-.#packages.x86_64-linux.docker}"

echo "=== Build Closure Analysis for $TARGET ==="
echo ""

echo "## Runtime closure (what ships):"
OUT=$(nix build "$TARGET" --print-out-paths --no-link 2>/dev/null)
nix path-info -rSh "$OUT" 2>/dev/null
echo ""

echo "## Build-time derivations:"
TOTAL=$(nix derivation show -r "$TARGET" 2>/dev/null | jq 'length')
echo "Total derivations: $TOTAL"
echo ""

echo "## Fixed-output derivations (content-addressed sources):"
FOD_COUNT=$(nix derivation show -r "$TARGET" 2>/dev/null | \
  jq -r '[to_entries[] | select(.value.outputs.out.hash)] | length')
echo "Total FODs: $FOD_COUNT"
nix derivation show -r "$TARGET" 2>/dev/null | \
  jq -r 'to_entries[] | select(.value.outputs.out.hash) | "  \(.value.name): \(.value.outputs.out.hash)"' | head -20
echo "  ... (use scripts/list-fods.sh for full list)"
echo ""

echo "## Source inputs (non-FOD):"
nix derivation show -r "$TARGET" 2>/dev/null | \
  jq -r 'to_entries[] | select(.value.outputs.out.hash | not) | select(.value.name | test("source|src")) | "  \(.value.name)"' | head -20
