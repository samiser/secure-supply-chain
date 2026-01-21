#!/usr/bin/env bash
# List all fixed-output derivations (content-addressed sources) in the build closure
set -euo pipefail

TARGET="${1:-.#packages.x86_64-linux.docker}"

echo "Analyzing FODs for: $TARGET" >&2

nix derivation show -r "$TARGET" 2>/dev/null | \
  jq -r 'to_entries[] | select(.value.outputs.out.hash) | "\(.value.name)\t\(.value.outputs.out.hash)\t\(.value.env.urls // .value.env.url // "local")"'
