# Advisor calls (game 005)

| Date | Event | Verdict | Outcome |
|---|---|---|---|
| 2026-12-17 | Phase 3 tech plan review (high) | APPROVE WITH CHANGES. 13 must-fixes: coalesced saves (no saveNow per pad), pad arming after leaving its disc and REBIRTH by confirm only, append-only vein/pad ids with load clamps, synchronous leave/death with the in-smelt rock returned, rebirth runtime reset via Hooks, best-lane sampling of 120+ balls per lane with a cache, measuring every board state in step 1, fall-off respawn at y<150, a needsDrop pad prereq, a safety net that counts in-flight balls, a Plunge stage for long cruises (002 feel), extra test hooks, coalesced State. Risks: economy vs measured means, the fork needs a golden test, solo-server save rollback (add a savedAt guard). | Sent to the gameplay-engineer to fold into the contract and start 4A step 1 as a hard gate. serverSize=1 already confirmed via Open Cloud (Producer). |
