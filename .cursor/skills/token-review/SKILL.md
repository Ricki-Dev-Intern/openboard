---
name: token-review
description: Review recent Grok Bot and Grok Build usage to find where tokens and time went, check whether earlier changes worked, and propose at most three improvements. Use when asked to review usage, cut token use, or run a token review.
---

# Token review

Review how I use Grok Bot and Grok Build. The main goal is fewer tokens and lower weekly usage for the same quality of work, then finishing sooner. Everything else is secondary and stays short.

## Ground rules
- Read only. Change no files, settings, skills, routines, or memory. Propose; I approve.
- Never print secrets, keys, or personal data you come across.
- Mark any number you could not read as "not measured". Never estimate silently.
- Keep this review cheap: use scripts on large files and read summaries before transcripts.
- Cover the period since the last review. If there is none, cover the last 7 days.

## 1. Gather
- **In Grok Bot:** Pull the current usage breakdown by bot, routine, and day for the period, check active routines and their schedules/triggers, and inspect only the top usage drivers (use summaries before reading transcripts).
- **In Grok Build / a repository:** Inspect `AGENTS.md`, `.cursor/skills/`, and any rules or state files loaded into sessions, plus `git log` for commits and tags in the same period. Check whether helper/subagent work is counted in the parent's total or separately so nothing is counted twice.
- **If per-session token counts aren't exposed:** Say "not measured" for raw token counts and work from usage shares by bot/routine/day, commit counts, chat/session length, repeated work, and loaded context files.

## 2. Scoreboard (put this first)
One row per project, bot, or version:
- Usage / tokens: total, input, cached input, output (or usage share where raw tokens are not measured); split into main session and helper agents; usage or tokens per finished item or per commit.
- Speed: hours from start to finish, split into working, testing, waiting on me, and idle.
- Quality: failed final checks, rework, and bugs traced to that work.
Add one total line and compare it with last time. Compare like with like: similar size of work and scope.

## 3. Where it went
Name the three largest usage/token costs and three largest time costs, each with evidence and size. Look for:
- long sessions that re-read a huge context on every call
- a coordinating session that uses more than the sessions doing the work
- loops that sleep and check instead of waiting for a command to finish
- helper agents that run very long or repeat reading already done
- files every session is told to read that keep growing (keep state files under ~15 KB with current items only)
- full test runs where a small one would prove the change, and reruns of tests that passed
- large tool outputs dumped into the conversation
- routines running on timers that could be event-driven, paused, or run less often
- MCP servers, skills, or scheduled jobs loaded or firing but rarely used
- high effort on routine work

## 4. Did the last changes work?
For each change adopted since the last review, give before and after, then say keep, resize, or drop. Withdraw any estimate that did not hold.

## 5. Proposals
At most three, ranked by expected saving. For each: the exact change, expected saving per week, how sure you are, the risk to quality, how the next review will prove it, and the one sentence I send to approve it. Never propose skipping the final test pass, security review, review of code that touches money or data, or backups. If nothing is worth changing, say so.

## 6. Finish
End with five lines or fewer: usage/tokens and speed against last time first, and what I need to do last. Then give me a short "state for next review" block to save: date, scoreboard totals, changes adopted, open proposals.
