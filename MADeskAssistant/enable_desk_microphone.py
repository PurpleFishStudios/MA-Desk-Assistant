#!/usr/bin/env python3
"""Run locally with python3 enable_desk_microphone.py /path/to/MA-Desk-Assistant.
Changes ONLY the two existing disabled audio-input settings; keeps a backup.
Does not commit, push, change dependencies, or touch saved app data.
"""
from pathlib import Path
import argparse
import datetime

p = argparse.ArgumentParser()
p.add_argument("repository", type=Path)
args = p.parse_args()
project = args.repository / "MADeskAssistant.xcodeproj" / "project.pbxproj"
text = project.read_text()
old = "ENABLE_RESOURCE_ACCESS_AUDIO_INPUT = NO;"
new = "ENABLE_RESOURCE_ACCESS_AUDIO_INPUT = YES;"
if old not in text and text.count(new) == 2:
    print("Both audio-input settings are already enabled. No change.")
    raise SystemExit(0)
if text.count(old) != 2:
    raise SystemExit("Expected exactly two disabled audio-input settings. Project differs from reviewed version; no change made.")
backup = project.with_name("project.pbxproj.before-dictation-" + datetime.datetime.now().strftime("%Y%m%d-%H%M%S-%f"))
backup.write_text(text)
project.write_text(text.replace(old, new))
print(f"Enabled audio input in two configurations. Backup: {backup}")
