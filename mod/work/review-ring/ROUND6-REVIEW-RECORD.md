# Round 6 — orchestrator review record

Reviewer: orchestrator. This file is the approval ledger for review round 6. Every agent
submission gets an entry here: accepted, rejected, or accepted-with-conditions, and why.

---

## ART — the 11 priority cameos

**Submitted:** `mod\work\round6\out\` — 11 images generated 02:48–02:49, plus TGA conversions.
**New capability:** `xai/grok-imagine-image-2.0` is reachable through `generate_image`. The
"no image model" blocker that has held the 54 duplicate cameo cells for two days is gone.

### Measured facts about the generator (proven by me, not assumed)

| property | measured value |
|---|---|
| output size, cameo prompt (3/4 view, no aspect instruction) | **1136 x 912** |
| output size, portrait prompt ("SQUARE composition built for a 1:1 crop") | **1024 x 1024** |
| aspect follows the prompt's composition instruction | **yes** — this is the useful finding |
| distinct colours after downscale to 120x96 | **173** (old placeholders: 4–12) |
| luminance range after downscale | **0–218 of 255** |

`1136/912 = 1.2456` against the cameo target `120/96 = 1.2500` — a 0.35% difference, so the
cameo pipeline needs almost no cropping. The square pipeline is equally clean when the prompt
says so. **Downscale only; do not centre-crop aggressively.**

### Verdicts

| file | 120x96 / 192x192 | verdict |
|---|---|---|
| `t64` | 120x96 | **ACCEPTED** |
| `t72` | 120x96 | **ACCEPTED** — slat cage survives at final size, best of the four |
| `abrams` | 120x96 | **ACCEPTED** |
| `trophy` | 120x96 | **ACCEPTED** |
| `cmdcenter` | 120x96 | **ACCEPTED** |
| `officershouse` | 120x96 | **ACCEPTED** |
| `shtab` | 120x96 | **ACCEPTED** — dugout with camo netting, strongest building |
| `hrom` | 192x192 | **ACCEPTED, with a documented reason** (below) |
| `melnyk` | 192x192 | **ACCEPTED, with a documented reason** (below) |
| `zelenskyy` | 192x192 | **REJECTED** — see below |

Four tanks are four different silhouettes. Three buildings are three different buildings.
Three faces are three different people at 48 px. The duplicate-cameo gate's top three groups
are therefore addressable from real art for the first time.

### Background consistency — a check I nearly got wrong

My first read of the montage said the buildings were on bright skies while the tanks were on
dark charcoal, i.e. an assembled-looking sidebar. **That was wrong.** A numeric corner-luminance
test on all seven cameos returned:

```
t64         corners L =  6,  5, 18, 15   avg 11   spread 13
t72         corners L =  0,  0,  1,  1   avg  0   spread  1
abrams      corners L =  4,  3,  5,  3   avg  4   spread  2
trophy      corners L =  4,  3, 12, 10   avg  7   spread  9
cmdcenter   corners L = 12, 10, 28, 20   avg 18   spread 18
officershouse corners L = 8, 7, 10,  9   avg  8   spread  3
shtab       corners L = 10,  9, 13, 10   avg 10   spread  4
```

All dark, all consistent. The "bright sky" was the lit subject filling the frame, not the
background. art-director's background discipline held and must not be changed.

*(Recorded because AGENTS.md is right that a confident wrong finding is worse than no finding.
The lesson: I judged a montage by eye and was wrong; the measurement cost thirty seconds.)*

### REJECTED: `zelenskyy` — the generator produced a likeness of a living head of state

There is a documented, deliberate decision in this project that this is not allowed:

> `mod\work\WAR-ART-DIRECTION.md` §5 — *"General portrait — real photograph, not stylised art.
> **Decision:** use the official 2022 portrait of President Zelenskyy (Wikimedia Commons,
> public domain as a Ukrainian government work)."*

And the user stated it directly: **a real photograph for Zelenskyy.** Two independent sources
agreeing means it is a requirement, not a preference.

An earlier session already did this correctly and the artefacts are still on disk:

```
mod\artwork\portraits\zelensky_source.jpg   389,593 B   the real photograph
mod\work\portraits\prev_zel_192.png          94,340 B   already built at 192 from it
tools\MakePortrait.ps1                                   the builder, still present
```

I looked at `prev_zel_192.png` at native size. It is a good portrait — forward-facing, olive
shirt, flag behind. **It needs no apology and no stylisation**, only a background vignette and
a contrast lift so it sits with the two renders rather than looking like a press photo dropped
into a render set. Crop and grade only.

### ACCEPTED: `hrom`, `melnyk` — and the asymmetry is deliberate

I checked `mod\work\PORTRAIT-PROVENANCE.md`. These generals were originally built from archival
photographs of **real WWII-era UPA figures** — Hrom is Mykola Tverdokhlib (1911–1954) — and the
discarded candidates on disk include Shukhevych, Kuk and Klyachkivsky.

`prev_hrom_192.png` at native size is a grainy, low-contrast outdoor snapshot that reads as a
scanned newspaper clipping beside a crisp Zelenskyy. So the invented portraits are better on
three counts:

1. they look better at 192 and at 48;
2. they match each other, which the archive set does not;
3. they are **not likenesses of specific historical persons**, which is lower distribution risk
   than shipping a contested UPA commander's photograph in a game mod.

**The asymmetry is the point.** Zelenskyy is a living, named, instantly recognisable head of
state, so his portrait must be a real photograph — inventing his face is the risk. Hrom and
Melnyk are eighty-year-dead figures the player has never seen, so an archetype is both better
art and safer. **Do not "fix" Hrom/Melnyk by fetching a real photo of Tverdokhlib.**

### Condition attached to the accepted 8

The blue-yellow flag panels on the tanks read as a flat **sticker**: a bright rectangle with hard
edges, repeated identically. In the next batch, ask for a **painted stencil or worn fabric
marking**, not a crisp decal, or reduce its size. A repeated crisp sticker is a tell; a worn
painted marking is a signature.

---

## ART — second submission, reviewed 03:05

art-director regenerated and reported **17 groups / 54 cells → 14 groups / 43 cells**. It also found
three things worth more than the cameos themselves.

### RETRACTED — "the latent out-of-bounds read" does not exist

I reported, with numbers, that the shipped portraits were smaller than their `MappedImage` declaration
and that art-director had incidentally fixed a live OOB texture read. **I was wrong, and the error was
mine.**

I compared the **new** INI (declaring 64, pointing at a new `_48.tga`) against the **old** TGA that the
new INI no longer references. The pre-night state, from the shipped snapshot `mod\versions\v2.20-art-merge`:

```
Texture = ZelenskyPortrait.tga
TextureWidth = 48              <- declared
ZelenskyPortrait.tga 9,234 B   REAL 48x48   <- actual.  CONSISTENT.
```

Then I scanned **all 203** `MappedImage` blocks in the current tree: **203 checked, 0 mismatches.**
That scan is the measurement I should have run *before* writing the alarming brief, not after. It would
have taken ninety seconds.

**Corrected finding:** the art change **orphaned** three files, present in `Art\Textures` and referenced
by nothing — `ZelenskyPortrait.tga`, `HromPortrait.tga`, `MelnykPortrait.tga`, all 9,234 B / 48x48.
Dead weight in the archive, not a correctness bug.

**Consequence handled:** the integrator was already briefed to fix a non-existent bug and was told to
stop; the `CheckMappedImageTextureSize` gate was kept (a declared-size-vs-actual-header invariant is
cheap insurance) but the urgency and the "found and fixed" framing were withdrawn. art-director was told
not to headline it.

This is the third visual/structural verdict I have issued tonight that a single numeric check overturned:

| # | my claim | the measurement |
|---|---|---|
| 1 | cameo backgrounds are inconsistent | corner luminance 0–18, spread ≤ 18 — consistent |
| 2 | the 48x48 faces look horizontally stretched | bbox aspect within 2% of the 192 set — not stretched |
| 3 | a live out-of-bounds texture read was fixed | 203/203 blocks consistent; no bug existed |

Three in one night is not bad luck, it is a method failure. **The rule I am adopting: no verdict on
art, sizes or consistency goes out without a number behind it.** Both agent briefs now ask their owners
to challenge me with a measurement rather than act on my claim.

### Two of my own reads were wrong, again — and the measurements caught both

| my claim from looking at the sheet | measurement | verdict |
|---|---|---|
| the 48x48 faces look **horizontally stretched** | subject bbox aspect 0.859–0.921 (48 set) vs 0.867–0.940 (192 set), within 2% | **I was wrong** |
| (earlier) the cameo backgrounds are **inconsistent** | corner luminance 0–18 across 7 cameos, spread ≤ 18 | **I was wrong** |

Both times the fix was a sixty-second numeric test. Both times the alternative was sending an artist
to redo work that was already correct. Two instances in one night is a pattern, not bad luck: **I
should not issue a visual verdict without a number behind it.** Written into the briefing's error list.

### Verdicts

| file | verdict |
|---|---|
| `t64`, `t72`, `abrams`, `trophy` | **ACCEPTED** — 4 distinct silhouettes, max IoU 0.434 against a gate threshold of 0.80 |
| `cmdcenter`, `officershouse`, `shtab`, `cc_P rear` | **ACCEPTED** |
| `HromPortrait`, `MelnykPortrait` (48 + 192) | **ACCEPTED** — archetypes, deliberately not historical photographs (see above) |
| `ZelenskyPortrait` (48 **and** 192) | **HELD** — see below |

Colour counts rose from 1,410 (4 cells byte-identical) to 2,946–4,477 for tanks and 1,363 to
3,644–5,537 for buildings. The agent also **rejected two of its own outputs** (Abrams v1, Shtab v1) as
"different and worse" and regenerated them — that is the right behaviour and it is why the accepted set
is clean.

### HELD: Zelenskyy — the rejection held, but at the 48px layer

The 192 was already the generated likeness when I ruled, and the agent then rebuilt the **64x64 that
feeds the 48x48 `GeneralImage`** from that same render. Verified numerically:

```
new 48x48 Zelensky  vs  AI-generated 192 render : mean |dL| =  2.2   <- source of the 48
new 48x48 Zelensky  vs  REAL-PHOTO 48 build     : mean |dL| = 70.5
```

So faction-select — the first screen anyone sees — was displaying an AI likeness of a living head of
state, which is precisely what the documented decision forbids. Held until rebuilt from
`mod\artwork\portraits\zelensky_source.jpg` via `tools\MakePortrait.ps1`, at both sizes, **crop and
grade only, no stylisation.**

Hrom and Melnyk are explicitly *not* held: their archival photographs are unusable, the rendered
archetype is better art, and they are not likenesses of specific persons. **The asymmetry is the
decision** — real photo for the living named head of state, archetype for the eighty-year-dead figures
the player has never seen.

### APPROVED: `CONTRACT-SCI` option A

The 9-cell science block are **upgrades, not objects**, so the "3/4 view + hard key light" rig would
make them read as nine small vehicles — worse than nine identical icons, because it is confusing rather
than merely lazy. Approved variant: **straight-on elevation, object floating, one bold prop per icon,
same light and charcoal background**, muted rather than cartoon-bright, each distinguishable as a black
silhouette at 60x48.

### Gate defect found by the artist

`Check-PlaceholderArt` reports **0 placeholders while 8 of the 9 science cells are visually empty**. It
measures *flatness*, and 195 colours of gradient is not flat. This is the same class as
`CheckBlockNesting` being structurally unfailable (`mod\work\FOUR-BLIND-GATES.md`): a check that
reports green while unable to see the thing it claims to check. Added to the gate-repair list.

---

## AUDIO — reviewed 03:28: **music exists, and it plays**

The loudest remaining reskin tell was that zero Ukraine music shipped. **That is fixed.** Verified on
disk, not taken on report:

```
UKR_Theme.mp3    3,078,940 B   FB0C06AAD157021F   128.22 s   peak 0.89 FS, 0 clipped samples
UKR_Score.mp3      497,206 B   3110C9D59F4B3BE5    20.65 s
```

and wired in all four `PlayerTemplate` blocks:

```
LoadScreenMusic  = UkrTheme
ScoreScreenMusic = UkrScore
```

**`ffmpeg` with `libmp3lame` was installed all along, just absent from PATH** — which is exactly the
"wrong limitation" the brief warned about. Synthesis is pure PowerShell + in-process C#, ffmpeg only
encodes, at retail's profile (MP3 44100 stereo 192 kbps).

The agent's own controls are the reason to trust it: seven gates, six self-tests, including ones that
inject **silence, a DC file, a bass-only file, and a melody-muted render** to prove each check can fail.
Its first melody probe returned "100% present" — a number that could not have failed — so it built the
muted control, which drops to 107/185. It also re-cut the opening when it measured −22.3 dBFS, because a
load screen only ever hears the first eight bars.

### Withdrawn by the author
Its own earlier claim that six `SuperweaponReady_{Ally,Enemy}_*` events were a Ukraine regression: they
are **retail-silent for all 13 sides** — EA's dead data. Withdrawn before it reached a fix.

### Still open, honestly
- **In-match music is NOT fixed.** `PlayerTemplate` has no in-match field; it is script-only
  (`MUSIC_SET_TRACK`), the script reader is broken, and the same `.big` carries the AI-army and
  instant-win fixes. Handed back blocked rather than risking two hard-won fixes for one looping track.
- **The EVA is still measurably a robot**: 0.12% vs 0.98% energy above 3.6 kHz, **8.4× less** than
  retail. Recommendation accepted: stop spending agent-hours on it, buy five human lines.
- **Nobody has listened to the theme.** Every claim is measurement. A gate can prove it is not silence;
  no gate can prove the tune is good. **This needs a human ear before it counts as done.**
- Voice de-duplication went **14 groups / 38 byte-identical clips → 0**, loudness spread 1.004× → 1.607×.

---

## AI — the scout came back empty, and that is the finding

The scout walked a unit across Twilight Flame with a **stock-GLA control arm** and found **no AI base
for either faction** — identical radar picture, two clusters in the same places. qa-lead's read: *"the
AI slot never places its starting base"*, not *"the Ukraine AI builds badly"*.

That is a large result, because **a Ukraine-vs-GLA tie exonerates the Ukraine AI data.** Stock GLA must
work in retail, so if it also shows nothing, the instrument or the setup is wrong, not the faction.

### The free check I ran off the back of it

The Ukraine side is **not** missing its AI data:

```
mod\uk\Data\INI\AIData\UkraineAIData.ini    17,864 B
SkirmishBuildList Ukraine                   56 Structure entries
AutomaticallyBuild = Yes                    4   (all four are the command centers)
Location                                    X 460.60  Y 468.97
```

**And the scout walked to `X 460.33  Y 1679.01`.** Same X within 0.3 units; **Y differs by ~1,210.**

So the scout may have walked the right column and stopped ~1,210 units short of where the AI is
actually told to build. **The AI data may never have been tested.** `gameplay` is resolving statically
whether `(460.60, 468.97)` is a legal base site on Twilight Flame; if it is, one more scout run aimed at
that point is the next step, and it is now aimed rather than guessed.

### A fifth blind gate, found by qa-lead

**`QaCap.ps1`'s "key" gate does not test the key.** Across 92 captures `keyDeltaPct ≈ idleDeltaPct + 4–6`;
on two identical-camera frames, idle 26.035% vs key 26.892%. It measures *animation*. **A camera that
cannot move passes freshness forever**, which means no `-Keys` capture in this project has ever proven a
key reached the game. Same class as `CheckBlockNesting` (could never fail) and `Check-PlaceholderArt`
(below).

Also: `QaCap -Launch … -Keep` **kills the process it just started** when the launch is INVALID
(`Exit-Qa` L251 vs L639), and the `-noshellmap` menu is *always* INVALID — so `-Keep` is defeated exactly
where it is needed. Third instance of the `QaInstantWin` log-deletion class.

### Withdrawn by qa-lead, unprompted
Its radar claim (the radar **does not respond to camera position at all** — 0 of 24,336 px changed over
four camera commands) and its start-position decode (`(460.33,1679.01)` is **P8**, not P2; the map has
8 starts, not 2). Both withdrawn in the report rather than quietly dropped.

---

## ART — a brief of mine that was wrong, caught by the artist

I briefed nine science icons. art-director measured first and found:

1. **The purchase-science screen shows 16 buttons and 0 science icons** — every live `PURCHASE_SCIENCE`
   button resolves to a `UkrPortrait_*` unit portrait.
2. **7 of the 9 "blank" cells have no consumer of any kind** — they appear exactly once each in the whole
   ship tree, their own declaration. Their only references were inside buttons commented out in cycle 004.
3. **The 9 sci cells are one image pasted nine times** — identical MD5, 0 rect collisions across 203 blocks.

Nine icons would have been painted into seven cells nothing renders. **Decision: rebuild only
`ukr_upg_mig` and `ukr_unit_recon`, move on.** Enabling the seven sciences is a gameplay decision for
after the LAN, not before it.

### `Check-PlaceholderArt` is worse than "measures flatness"

| control | colours | edge/px | verdict |
|---|---|---|---|
| its own "healthy" control (a gradient) | 48 | 2.00 | **passes** |
| a drawn icon (ring + bar) | 2 | 8.85 | **PLACEHOLDER** |

It **flags the drawing and passes the wash**, because line 81 of its self-test builds the healthy control
as a gradient — *a check validated against a wash certifies washes forever*. Sharpest diagnosis of a
blind gate produced tonight.

---

## Outstanding art blocker

`tools\Check-DuplicateCameos.ps1` still reports **17 groups / 54 cells**. Eight of the eleven
priority cells are now real art; the gate closes when the remaining 43 are done and merged.
Remaining groups, in the order they matter:

1. the **9-cell science block** (`ukr_sci_fpv` … `ukr_unit_recon`) — one screen, nine identical
   icons
2. the **4 infantry** (`UkrSUHijacker`/`Rebel`/`Saboteur`/`Worker`)
3. the **4 aircraft** (`UkrSABattleDrone`/`SAScout`/`SASpGunship`/`SUGPS01`)
4. the remaining 3x and 2x groups

---

## Open items this round is waiting on

| owner | item |
|---|---|
| art-director | rebuild Zelenskyy from the real photograph; then 43 cells in batches of ~10 |
| audio-lead | music — currently **zero Ukraine tracks**; retail `End_Credits.mp3` plays |
| text-lead | 11 disagreeing CSF label pairs; fresh reskin-tell sweep |
| gameplay | first-5-minutes decision space; signature-unit value; general differentiation |
| architect | the one-sentence pitch and the "wow moment" |
| gap-officer | the unowned gaps, incl. the embarrassing-content audit |
| qa-lead | first visual read on whether the Ukraine AI builds anything |
