---
title: MCP Tools for this project
note: Verify exact install commands and config location in your current Antigravity docs — they change often.
---
# MCP Tools (all free)
| Tool | Why | Priority |
|---|---|---|
| **Dart & Flutter MCP server** (`dart mcp-server`, ships with recent Dart SDKs) | Lets the agent analyze code, run tests, fix errors, look up pub.dev packages, inspect running app | **Essential** |
| **Context7** (docs lookup) | Pulls current docs for Flutter, Drift, Riverpod so the agent doesn't use outdated APIs | High |
| **GitHub MCP** | Commits/PRs/issues from the agent (free GitHub account + token) | Medium |
| **Filesystem MCP** | Controlled file access if the IDE doesn't provide it | Low |
| **SQLite MCP** | Query the dev `.db` pulled from the phone to debug data | Medium (debug only) |
| **Sequential-thinking MCP** | Better planning for big tasks | Optional |
**Do not** connect MCPs that need paid keys, and never point any MCP at real customer data outside your machine.
## Agent permission policy
Allow: read/write in project, `flutter`/`dart`/`git`/`adb` commands, `scripts/*.sh`. Ask first: schema edits, package additions, deleting files, git push, anything touching `android/key.properties`.
## Example config (adapt to Antigravity's MCP settings UI/JSON)
See `mcp_config.example.json`.
