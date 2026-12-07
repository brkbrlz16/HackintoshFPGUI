#!/bin/bash
# Copy hfp-protocol.h from a HackintoshFP checkout (default: ../HackintoshFP), with the note at
# the top saying it's a copy.
set -euo pipefail
cd "$(dirname "$0")/.."
SRC="${1:-../HackintoshFP}/src/daemon/hfp-protocol.h"
[ -f "$SRC" ] || { echo "not found: $SRC" >&2; exit 1; }
V="$(sed -n 's/^#define HFP_VERSION *"\(.*\)"/\1/p' "$SRC")"
{ sed -n '1p' "$SRC"
  printf ' *\n * COPY of HackintoshFP/src/daemon/hfp-protocol.h (%s). Keep it in step with the service:\n' "$V"
  printf ' * scripts/sync-protocol.sh copies it over from a HackintoshFP checkout.\n'
  sed '1d' "$SRC"; } > Shared/CHFP/hfp-protocol.h
echo "synced hfp-protocol.h ($V)"
