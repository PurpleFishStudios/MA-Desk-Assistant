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

# A short Home command should start below the header. Only long histories
# scroll to their newest turn. Keep both controls outside the scroll view.
focused=$(sed -n '/private var focusedConversation:/,/private var dashboard:/p' ContentView.swift)
home=$(sed -n '/private var homeWorkspace:/,/private var chatWorkspace:/p' ContentView.swift)
if grep -Fq '.defaultScrollAnchor(.bottom)' <<<"$focused"; then
    echo "FAIL short Home threads are pinned to the bottom"
    exit 1
fi
grep -Fq '.defaultScrollAnchor(.top, for: .alignment)' <<<"$focused"
grep -Fq 'scrollTo("focused-bottom", anchor: .bottom)' <<<"$focused"
grep -Fq 'GeometryReader { viewport in' <<<"$home"
grep -Fq 'height: viewport.size.height' <<<"$home"
grep -Fq 'commandPanel' <<<"$home"
echo "Home viewport and conversation alignment source checks passed"
if grep -q 'commandPanel' <<<"$focused" || grep -q 'ScrollView' <<<"$home"; then
    echo "FAIL Home input must stay outside scrolling transcript"
    exit 1
fi
grep -Fq '.layoutPriority(1)' <<<"$home"

# Selectable AppKit text must not resolve its own accessibility label recursively.
for speaker in You 'MA Desk'; do
    grep -B1 -F ".accessibilityLabel(\"$speaker:" ContentView.swift | grep -Fq '.accessibilityElement(children: .contain)' || { echo "FAIL missing $speaker message container"; exit 1; }
done
