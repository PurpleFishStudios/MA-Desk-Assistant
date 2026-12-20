"""Reject empty, skipped or incomplete XCUITest runs, even if xcodebuild exits zero."""
import json
import sys

required = {"testPulseConversation", "testDockNavigation", "testDraftIsolationAndRelaunch", "testEmptyCommandAndRecovery", "testFinderSearchAndFavorite"}


def cases(nodes):
    for node in nodes:
        if node["nodeType"] == "Test Case":
            yield node["name"].removesuffix("()"), node.get("result")
        yield from cases(node.get("children", []))


results = list(cases(json.load(sys.stdin)["testNodes"]))
missing = required.difference(name for name, _ in results)
for name, result in results:
    print(f"{name} {result}")
if missing or any(result != "Passed" for _, result in results):
    sys.exit(f"Incomplete UI suite. Missing {sorted(missing)}, results {results}")
