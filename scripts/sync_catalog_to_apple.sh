#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEST="$ROOT/apple/DemirFitCore/Sources/DemirFitCore/Resources"
mkdir -p "$DEST"
cp "$ROOT/shared/data/"*.json "$DEST/"
echo "Synced shared/data/*.json -> $DEST"
