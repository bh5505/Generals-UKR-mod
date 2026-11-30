---
id: SAMPLE-JOB
title: Example bridge job (do not claim in production)
status: queued
from: cursor
to_role: gap-officer
lane: none
created: 2026-11-30T00:00:00-06:00
updated: 2026-11-30T00:00:00-06:00
claimed_by:
claimed_at:
result_summary:
artifacts:
---

# Brief

Replace this body when enqueueing a real job.

## Lane

none (read-only audit)

## Exclusive resources

Do NOT launch Generals.exe. Do NOT write L1/L2/L3.

## Disproven traps

See AGENTS.md section 1.

## Done when

1. Result summary filled via AcpBridge complete/fail.
2. Any written artifacts listed in frontmatter `artifacts`.
