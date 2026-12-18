#!/bin/bash
# Source guard for the Mac window. Native restore still needs a device check.
set -eu
cd "$(dirname "$0")/../../MADeskAssistant"
if grep -n 'desktopMinSize(' AppShellView.swift ContentView.swift; then
    echo "Home and the split view must allow the scene to shrink."
    exit 1
fi
grep -Fq '.frame(minWidth: 720, minHeight: 540)' MADeskAssistantApp.swift
grep -Fq '.windowResizability(.contentMinSize)' MADeskAssistantApp.swift
grep -Fq '.defaultSize(width: 1_000, height: 740)' MADeskAssistantApp.swift
echo "Mac window sizing source checks passed"
