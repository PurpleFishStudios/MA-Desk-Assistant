---
name: "ma-desk-start"
description: "Start any MA Desk Assistant code change: load the feature map, set a done-when line, and flag one-way doors before touching code."
---

# Start an MA Desk task

1. Locate the checkout with git rev-parse --show-toplevel. Resolve all paths from that root. If unavailable, report missing checkout access. Never substitute another project.
2. Read AGENTS.md, root FEATURE_MAP.md and relevant docs under docs/. Preserve historical maps and checkpoint notes. Check git status -sb and git rev-parse HEAD. Compare the map with current source, tests and dependencies. Flag drift and preserve existing edits.
3. Before edits show Sebastian the outcome, files, measurable acceptance checks, profile switching and saved data impact, and approval boundaries. Follow AGENTS.md for one-way doors, clinical safety and privacy. Use synthetic data only.
4. Stay within the authorized task. A scheduled review stays read-only unless edits were explicitly requested. For defects follow docs/skills/ma-desk-lock-in-fix/SKILL.md. After changes follow docs/skills/ma-desk-verify/SKILL.md.
