#!/usr/bin/env bash
# Export source closure for offline/verifiable rebuild
# Based on https://nixcademy.com/posts/secure-supply-chain-with-nix/
set -euo pipefail

TARGET="${1:-.#packages.x86_64-linux.docker}"
OUTPUT="${2:-source-export.closure}"

echo "=== Collecting flake evaluation paths ===" >&2
# These are needed at evaluation time (nixpkgs, etc.)
readarray -t evaluationPaths < <(nix flake archive --json 2>/dev/null | jq -r '.. | .path? | select(. != null)')
echo "Found ${#evaluationPaths[@]} evaluation paths" >&2

echo "" >&2
echo "=== Building $TARGET to fetch all sources ===" >&2
nix build "$TARGET" --no-link 2>&1

echo "" >&2
echo "=== Collecting fixed-output derivations (content-addressed sources) ===" >&2

# Get FOD derivation paths (these end in .drv)
# Handle both old format (just hash-name.drv) and new format (/nix/store/hash-name.drv)
readarray -t fodDrvs < <(nix derivation show -r "$TARGET" 2>/dev/null | \
  jq -r 'to_entries[] | select(.value.outputs.out.hash) | .key' | \
  sed 's|^/nix/store/||' | \
  sed 's|^|/nix/store/|')

echo "Found ${#fodDrvs[@]} FODs" >&2

echo "" >&2
echo "=== Realizing FOD paths locally ===" >&2
# Realize the derivations - this downloads sources and produces outputs
nix-store -r "${fodDrvs[@]}" >/dev/null 2>&1

# Get the output paths from the realized derivations
readarray -t sourceOutPaths < <(nix-store -q --outputs "${fodDrvs[@]}")

echo "" >&2
echo "=== Analyzing biggest dependencies ===" >&2

# Show top 10 biggest FODs
echo "Top 10 biggest FODs:" >&2
du -sm "${sourceOutPaths[@]}" 2>/dev/null | sort -rn | head -10 | while read -r size path; do
  printf '  %4s MB  %s\n' "$size" "$(basename "$path")" >&2
done || true

echo "" >&2
echo "=== Exporting to $OUTPUT ===" >&2

# Export both evaluation paths and FOD outputs
nix-store --export "${evaluationPaths[@]}" "${sourceOutPaths[@]}" > "$OUTPUT"

SIZE=$(du -h "$OUTPUT" | cut -f1)
echo "Done! Closure size: $SIZE" >&2

echo "" >&2
echo "=== Verification ===" >&2
echo "To rebuild on an air-gapped machine:" >&2
echo "  1. Copy $OUTPUT and this flake to the target" >&2
echo "  2. nix-store --import < $OUTPUT" >&2
echo "  3. nix build $TARGET --offline" >&2
