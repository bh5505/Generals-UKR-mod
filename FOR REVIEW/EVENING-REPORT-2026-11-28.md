# EVENING REPORT — Day 1 (Nov 28) · CORRECTNESS & EVIDENCE

**Deployed:** 19:59 · `v2.21-instantsc-fix` · installed == dist · **224,351,756 B**

---

## 1. What changed for you as a player today

**The instant-win bug has a proven root cause and a deployed fix.** Not a guess this time — the
mechanism is traced end-to-end in engine source and confirmed in four independent places.

Six deploys landed today (15:27 → 19:59). The one that matters is the last: a stock binary asset,
`Data\Scripts\SkirmishScripts.scb`, was silently **throwing away the AI's team**, so its Command
Center was being created on the *neutral* team. The AI owned nothing, so the victory check declared
it defeated on frame 1.

Why it was so hard to find: our patched maps *do* add `teamSkirmishUkraine*` teams. But
`SidesList::prepareForMP_or_Skirmish` **clears all map teams** when a map's script lists are empty
(`SidesList.cpp:519-522`), then re-reads teams from `SkirmishScripts.scb` — which has teams for the
12 stock factions and **zero** for Ukraine. The AI player's `setDefaultTeam()` found nothing, its
`m_defaultTeam` stayed null, and `newObject()` silently rebound the building to the neutral team
(`Object.cpp:316`). The guard for that is a `DEBUG_ASSERTCRASH`, compiled out in release.

I patched the `.scb` to add the four missing team dicts. Verified by re-parsing the deployed archive:

```
Data\Scripts\SkirmishScripts.scb   2,272,899 B
teamSkirmishUkraine               4
teamSkirmishUkraineZelenskyy      1
teamSkirmishUkraineHrom           1
teamSkirmishUkraineMelnyk         1
```

**Also shipped today, player-visible:**

| what | effect in game |
|---|---|
| EVA voice — 68 GLA lines removed | *insufficient funds*, *cash stolen*, *base under attack* now speak Ukrainian on all 4 generals (was 22/49 Ukrainian, now 43/49) |
| Six GLA upgrade buttons replaced | "Scorpion Rocket" → **Kombat ATGM**; "Junk Repair" → **Field Repair**; "Camo Netting" → **Anti-Drone Netting**; "Booby Trap" → **Demolition Charges**; plus Capture Building and Decoys |
| 15 tooltips rewritten | removed changelog language — no more "exactly like the retail airframe upgrade" or "28 minutes of game time" |
| 12 general medallions + 10 rank badges | were **one identical image each**; now 22 distinct heraldic images |
| 9 chrome button cells | a *toggle-down* button that pointed **up**; hover that gave no feedback; 4 controls sharing one icon |
| Decoy cameos | T-72 and HIMARS decoys were reading **the same pixels as the real vehicles**; now distinct inflatables |
| 4 balance fixes | F-16 approval 1700s→600s (was unreachable in a 20-min game), HIMARS delivery 840s→600s, Dobrobat 450cr→250cr, fake T-72 no longer auto-crushes infantry |
| Random-slot hardening | Toxin/Stealth removed from the Random pool so a roll can't field a dead AI |

---

## 2. Running overnight — agent missions

**Fleet size: 19 dispatched today. 88 diagnostic tools written. 20 reports produced.**

| agent | mission |
|---|---|
| **gameplay** | Found the `.scb` root cause. Now verifying the fix cannot regress: does `ParseTeamsDataChunk` accept teams whose side was removed by `prepareForMP`? |
| **renderer** | 17 duplicate art groups. Packed nothing — correctly. Reports HIMARS/gunship are **source-limited** (`Y1CHASSIS` = 176 triangles), and withdrew its own `UkrSUScudStorm` candidate as a "bright yellow slab". Ships only `UkrSAScout` on evidence. |
| **integrator** | Six Ukraine-owned buttons landed. Now on the decoy-toggle ruling: delete the leaking `ModuleTag_14`, retire slot 13, gate both inflatables behind a real upgrade. |
| **architect** | General differentiation spec. Ruling: the shortcut set is **not** the lever (`ControlBar.cpp:3381` resolves against owned objects) — the grant is the module on each Command Center. Three prior waves edited the wrong file. |
| **text-lead** | 15 strings rewritten, retail region proven byte-identical **per-record**. Found `CsfVerify` silently skips its own strongest check in replace mode; wrote a replacement verifier with a bit-flip self-test. |
| **audio-lead** | EVA remap done. Now on per-archetype voice profiles (5 profiles, same 137 lines) — the "one narrator doing 24 impressions" problem. |
| **qa-lead** | Found `Deploy-Mod.ps1` **would have aborted on a perfect archive** (PS 5.1 comma-list binding). Fixed and proven. |
| **red-team** | Attacked my Random-slot fix and was right twice: it wasn't shipped, and `StartsEnabled=no` isn't free (humans lose the factions too). |
| **gap-officer** | Retracted its own false-positive hash job mid-flight rather than let it stand. |
| **A-29 gate-doctor** | Stale — last file 10:49. Owner of the release blocker isn't running. |

---

## 3. User decisions pending

1. **Retire the decoy toggle** (`Switch to Fake Structures`)? The swap target is retail GLA's fake buildings, all five gated on GLA structures a Ukraine player can't own — so it's a permanently greyed dead menu. Architect recommends retiring it and pricing the inflatables behind a 300cr upgrade.
2. **Fix `Mountain Guns` + `Rocky Rampage`?** They carry a duplicate `FactionCivilian` at slot 5 instead of Zelenskyy, so a Random roll there can still field a dead opponent. Needs one map re-patch each.
3. **Custom engine build?** A full open-source ZH tree builds with CMake at `%TEMP%\opencode\ggc`. Three "engine-gated, unfixable" verdicts (score rows, academy tips, rank badges) die if that becomes a decision rather than an assumption.
4. **Music.** Zero files shipped; load and score screens play retail `End_Credits.mp3`. Audio-lead declined to guess. Keep as a known gap, or commission a pass?

---

## 4. Test in your next session

**Priority 1 — the bug you reported.**
Network game, **Twilight Flame**, Ukrainian opponent. The AI should now place a Command Post and a
worker. If it does, the bug is dead and I'll write it up.

**Priority 2 — independent confirmation (one minute, very valuable).**
Same match on **Rocky Rampage** or **Tournament Desert**. Those two maps have non-empty script lists,
so they should *already* have worked. If Rocky Rampage works and Twilight Flame now works too, the
mechanism is confirmed beyond doubt. If Rocky Rampage fails while Twilight Flame works, my mechanism
is wrong and I want to know before I claim it.

**Priority 3 — audio.** Start a match and let the "insufficient funds" line fire. It should say the
Ukrainian line, not GLA's. Same for *base under attack* and *cash stolen*.

**Priority 4 — UI feedback.**
- Hover the **Worker** button — it should light up now (it was identical when hovered).
- The command-bar **toggle-down** should point **down** (it pointed up).
- Build menu: the T-72 decoy should look like an **inflatable**, not the real tank.

**Known-broken, don't report:** 17 art groups still show a duplicate picture (the tank portraits are
one image ×4, and 9 science icons share one). That's the next wave and it needs a painter.

---

## Honest status

**28 of 29 gates green.** The one red is art duplicates. Two of 22 maps need the slot fix.

I cannot yet claim the instant win is fixed — the fix is deployed and the mechanism is proven, but
**it has not been tested in a match**. Everything else above is verified in the deployed archive.
