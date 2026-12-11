---
title: Wholesale Manager — Project Kit
version: 1.0
---

# Wholesale Manager — Project Kit

An offline-first, free-to-build Android app (Flutter + SQLite) for a family wholesale grocery business:
inventory, customers, billing, credit (udhaar) tracking, and alerts.

## How to use this kit with Antigravity

1. Create an empty folder `wholesale_manager/`, copy **everything in this kit** into it, open it in Antigravity.
2. Make sure `.agent/` is at the project root (rules + skill are picked up from there; if your Antigravity
   version uses a different path, point it at `.agent/skills/wholesale-app-builder/SKILL.md` manually).
3. Open `EXECUTION_PROMPTS.md`. Paste **one task prompt at a time**, in order. Never skip ahead.
4. After each task: run `scripts/check.sh`, run the app on your phone, `git commit`.

## Map

| File / Folder | Purpose |
|---|---|
| `SPEC.md` | Source of truth for what we build (and what we don't) |
| `EXECUTION_PROMPTS.md` | Phased, copy-paste prompts for the AI agent |
| `.agent/rules/project-rules.md` | Always-on rules for the agent |
| `.agent/skills/wholesale-app-builder/SKILL.md` | The agent skill: tech, rules, do's/don'ts |
| `.agent/skills/.../scripts/` | setup, check, build, keystore, CSV validation |
| `.agent/skills/.../references/` | Money rules, glossary, GST notes, Flutter conventions |
| `.agent/skills/.../assets/` | `schema.sql`, sample CSVs |
| `mcp/` | MCP tools list + example config |
| `docs/00..12` | Idea, PRD, architecture, design, blueprint, schema, HLD, LLD, sprints, dev, test, deploy, monitoring |

## Reading order
`00-idea → SPEC → 01-prd → 02..05 → 06-hld → 07-lld → 08-sprints → EXECUTION_PROMPTS`
