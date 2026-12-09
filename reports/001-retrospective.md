# Retrospective: Game 001 "Be the Pinball: Ghost Rex"

Status: **paused by the owner, not shipped.** The last good build is Saved v77 on slot 1, and 78 of 79 tests pass on it.
Nothing is published or Public. There's no store art. The scheduled resume task is gone, and the Producer session is idle.

## The numbers

| What | Count |
|---|---|
| Wall-clock time | Dec 7 03:19 to Dec 8 21:03 UTC (about 42 h, including about 5 usage-limit pauses) |
| Producer sessions | 2: run 1 at xhigh effort (concept to mid-production), run 2 at medium (production to redesign) |
| Cost at API prices | **about $283**: run 1 $97 + run 2 $186. The orchestration session isn't included. |
| Tokens (run 2) | 308M cache reads, 18M cache writes, 1.35M output. The Producer's context reached 538k tokens. |
| Commits for the game | 113 (37 of them WIP saves, 5 saves at a usage limit) |
| Code | 111 Luau files, **about 34,500 lines** |
| Design docs | 5,559 lines (GDD 1,957, contract 1,361, style 579, pitch 457, audio 411) |
| Concept tries | 3 (idea rating 6 → 7.5 → 8) |
| Owner approval gates | Waived by the owner for this game |
| Audio | 20 original sounds composed, uploaded and approved by moderation |
| Saved test uploads | about 77 versions on slot 1 |
| Real-server QA rounds | **7**: 43/46 → 53/56 → 59/59 → 61/64 → 68/70 → 77/78 → 78/79 |
| Test suite | 10 files, 79 tests (boot, sim physics, bot games, server, seam, hunt, round, redesign) |
| Review rounds | 2 full rounds. Round 1 had 4 domain reviews, the rubric (3.88) and a Fix list of 16 items. Round 2 had the rubric (4.13) and a build rating (**7.0**, against a ship bar of 8.5). |
| Advisor calls | 5: 2 plan checks, 2 core-loop gates, and 1 escalated bug (the ramp). All 5 changed the outcome. |
| Escalations | 1 (the Spine Ramp failed twice; fixed after the advisor's diagnosis and a high-effort re-run) |
| Owner playtests | 1, with 10 points. It triggered a full redesign. |

## The timeline
1. **Concept** (run 1, xhigh): the creative director wrote 3 candidates and the Producer picked "You are the pinball". The rater pushed 3 tries to reach 8/10, and each try **added systems**: Index, shop, mastery stars, challenges, login streak, Haunt Cycle, crown, assists, Friend Boost.
2. **Pre-production** (run 1): the GDD, story, style, audio plan and a 1,300-line contract. Audio was composed and uploaded before any gameplay existed.
3. **Production, old process** (run 1): 5 agents in parallel wrote about 26,700 lines. It hit the usage limit with **no playable game**, and the client table runtime was missing.
4. **New core-first process** (run 2, medium): the advisor's plan check found 10 missing client modules. The core loop was built and passed the M1 gate.
5. **4B content and polish, review round 1 (3.88), the fixes, review round 2 (4.13 and rated 7.0).**
6. **Owner playtest:** 10 points (lives never decreasing, no rounds, no lobby or shop, too easy, ghosts feel random, no PvP, potions too common, every bump should score, neon lane signs, an equip UI).
7. **Redesign:** the advisor's plan check, server, table, UI and lobby work, QA round 6 at 78/79, the M2 gate passed. Then the owner paused the run.

## What worked well
- **Real-server headless tests.** 7 QA rounds caught dozens of logic bugs before any human played: bumper cooldowns, kickback softlocks, gulp races and desyncs. The suite grew to 79 tests.
- **The advisor.** It was called only 5 times, and every call mattered:
  - it caught the missing client runtime (10 modules) before more code was piled on;
  - it diagnosed the ramp as an energy problem after 2 blind fixes;
  - it reviewed both redesign plans;
  - it ran both core gates.

  It was the best value per token in the whole pipeline.
- **Core-first (M1 then M2).** After the switch, a playable game existed within hours and stayed playable.
- **The playable-build rule (`lastGoodVersion`).** The owner could play the game during cooldowns, and that's how the playtest happened.
- **Resilience.** Committing and pushing after every phase meant 5 usage-limit stops lost no work.
- **The audio pipeline.** 20 original synth tracks and sound effects, all approved by Roblox moderation.
- **The decision log and owner feedback turned into [USER] lessons.** The next game starts with them.

## What went wrong

### 1. The most important feedback came last
The owner's one playtest found **fundamental** problems:
- no round structure
- no lobby or shop
- far too easy
- lives that never decreased
- a random-feeling aim

79 tests, 2 rubrics, 4 domain reviews, a rater and 2 advisor gates missed them. Headless tests check the **server logic**, not what the player **sees and feels**. The ball counter was correct on the server and never reached the HUD. Over-tuning to "fun on paper" scores doesn't replace a person playing it.

### 2. Feature bloat from the concept loop
The rater's "what would make it a 10" pushed 3 concept tries to **add** systems instead of sharpening the core. The result:
- a 1,957-line GDD and about 34,500 lines of code before anyone played
- that's roughly 5–10 times what a first Roblox game needs

Meanwhile, standard genre basics were missing: a round timer, every bump scoring, and visible lives.

### 3. No genre checklist
Pinball conventions were left to chance: every hit scores, a visible ball count, a lit "aim here" sign, a real chance to drain. None of these is a design decision. A checklist would have caught them all.

### 4. Token cost
- **The xhigh first run spent $97** and produced no playable game.
- **Every agent reads big docs.** GDD and contract alone are about 3,300 lines, read again and again.
- **The long-lived Producer session** grew to 538k tokens of context. Every turn re-reads it from cache (308M cache reads).
- **Review round 1 used 6 agents** (4 domain reviewers, the creative director and the rater).

### 5. Effort spent on hard-but-minor features
The Spine Ramp needed 2 failed fixes and an escalation, and it's a side feature.

### 6. Small tooling problems
- Roblox returned transient HTTP 500s on upload, and `publish.py` doesn't retry.
- The hourly resume task fired into a limited session and failed several times. Harmless, but noisy.

### 7. Never shipped
After about 42 hours and $283, nothing was live. The redesign was right to do, but the process put the owner's playtest after polish instead of right after the core game was playable.

## Proposals: simpler, cheaper, same or better quality

| # | Change | Why | Saves |
|---|---|---|---|
| 1 | **Owner playtest right after M1** (the core loop is playable and on Roblox). It's one short gate; everything else stays autonomous. | The biggest problems are found by playing. Finding them at M1 costs a fraction of finding them after polish. | Large: it avoids rebuilding finished work |
| 2 | **A Standard Game Kit in `lib/`**, built once and reused by every game: round timer and countdown UI, results and winner podium, lobby, shop, saved currency, inventory/equip UI, leaderboard, lives HUD. Extract it from 001's code. | The owner wants these in every game, and 001 built them from scratch twice. | Large: about 30–40% of every future build |
| 3 | **Concept rule:** rate the core loop and the hook only. Retention comes from the Kit, not new systems. Cap the pitch at 1 page and allow 2 concept tries. | It stops the bloat spiral. | Medium |
| 4 | **Genre checklist** (`studio/genres/<genre>.md`) that the designer must satisfy, e.g. pinball: every hit scores, visible balls, a real drain risk, lit targets. | It catches the "obvious" misses for free. | Small, with a big quality gain |
| 5 | **Document size caps:** GDD ≤ 400 lines, contract ≤ 400 lines, plus a 1-page "game sheet" most agents read instead. | Every agent rereads these docs. | Medium |
| 6 | **Merge small roles:** the narrative designer goes into the game designer (all text in `Content.luau`); the audio review goes into QA's checklist; the 4 domain reviewers become **1 combined review** by the creative director with checklists. 11 agents become 9, and a review round goes from 6 agents to 2 (the creative director and QA). | It keeps all the expertise as checklists. | Medium |
| 7 | **A fresh Producer session per phase**, resuming from `status.json`, instead of one session growing to 500k+ tokens. | Each turn's cost scales with the context size. | Medium |
| 8 | **The rater runs twice per game:** the idea once, and the build once before ship. | Round ratings mostly repeated the rubric. | Small |
| 9 | **Player-visible tests:** HUD values must match server state, and a bot difficulty metric (average ball life within a target band). | These would have caught the lives bug and the "too easy" problem. | Quality |
| 10 | **Cut side features after 2 failed fixes** (the ramp rule). | Prefer a simpler alternative. | Small |
| 11 | **Tooling:** `publish.py` retries 5xx errors with backoff, and the resume task checks the limit state before firing. | Fewer failed calls. | Small |

**My expected effect if all of these are applied:** a game ships for about **$80–120**, compared with $283 for 001's unfinished run. The owner sees a playable core in the first third of the run, and fewer redesigns are needed.

## What 001 still needs (if it's resumed)
1. QA-21: a minor desync in the launch lane.
2. The 4 must-fixes from the M2 gate.
3. One review round.
4. Ship: store art, publish, Public.
5. The report.

Estimate: $30–60.
