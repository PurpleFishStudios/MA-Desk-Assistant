#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export TMPDIR="$tmp/"
case "${1:-}" in
    Clips) set -- MADeskAssistant/DeskClip.swift Tests/Voice/Clips.swift ;;
    HomeTurnGateChecks) set -- MADeskAssistant/{DeskAudioSession,HomeSpeech}.swift Tests/Voice/HomeTurnGateChecks.swift ;;
    TypingFace)
        sed -n '/^import Foundation/p; /^enum DeskSong:/,/^}/p; /^enum CharacterState:/,/^}/p' MADeskAssistant/ContentView.swift > "$tmp/main.swift"
        cat Tests/Voice/TypingFace.swift >> "$tmp/main.swift"
        set -- MADeskAssistant/DeskClip.swift "$tmp/main.swift" ;;
    *) echo "Unregistered voice suite $1" >&2; exit 1 ;;
esac
swiftc "$@" -o "$tmp/check"
"$tmp/check"
