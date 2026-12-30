#!/usr/bin/env bash
# Compiles the iOS and Watch apps' model code (no screens) with these tests and runs them.
# Used by .github/workflows/ios-build.yml (needs macOS with Xcode).
set -euo pipefail
cd "$(dirname "$0")/../.."
OUT="$(mktemp -d)/swift-tests"
swiftc -o "$OUT" \
  MtcCounter/Models/AttendanceRecord.swift \
  MtcCounter/Models/ScriptureData.swift \
  MtcCounter/Models/Lectionary.swift \
  MtcCounter/Models/LectionaryData.swift \
  MtcCounter/Models/Backup.swift \
  MtcCounter/Models/Offertory.swift \
  MtcCounter/Models/OffertoryData.swift \
  MtcCounter/Models/ServiceDetails.swift \
  MtcCounter/Models/Language.swift \
  MtcCounter/Models/MalayalamData.swift \
  MtcCounter/Models/Statistics.swift \
  MtcCounter/Models/AppState.swift \
  "MtcCounterWatch Watch App/WatchAppState.swift" \
  tools/swift-tests/main.swift
"$OUT"
