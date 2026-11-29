# Two decisions for the user, with the evidence and a recommendation

Both are audio. Both are cheap or free. Neither is mine to decide.

---

## Decision 1 — music

### What actually happens today

All four Ukraine PlayerTemplates set `LoadScreenMusic = Credits` and `ScoreScreenMusic = Credits`. `MusicTrack
Credits` resolves to **`End_Credits.mp3`** (`Music.ini:209`), so **a Ukraine match's load screen plays the
game's end-credits music.** It resolves and it plays — it is not a broken reference, it is just the wrong
track. Zero music files ship with the mod.

The audio lead also found the in-match case: in-match music is not a PlayerTemplate field at all, it comes
from `SkirmishScripts.scb`, which has USA/China/GLA blocks and **no Ukraine block** — so Ukraine has no
in-match music selection either.

### The problem with the obvious fix

I checked whether there is a faction-neutral retail track to point at. There is not:

| candidate | actually plays |
|---|---|
| `Track1` | `USA_09.mp3` |
| `Track2` | `GLA_09.mp3` |
| `Track3` | `CHI_09.mp3` |
| `Shell` | `USA_11.mp3` |

Only **8** tracks have a non-faction filename, and they are: `Game_Silent` (Silence60.mp3), the six
`End_*` victory/defeat stingers, and `Credits`. **Every usable piece of in-game music is faction-tagged.** So
re-pointing Ukraine at "another track" means giving it GLA, USA or China music — which reads as *"this is a
GLA mod"* instantly, the exact impression to avoid.

### Recommendation: A — stop playing the credits music, ship silence in match

- `LoadScreenMusic` / `ScoreScreenMusic` → `Game_Silent`.
- Accept that a Ukraine match has no music rather than the wrong music.

**Trade-off:** removes the "end credits while loading" embarrassment for free, but a scored match is still
missing — silence is honest, GLA music is not.

**Rejected:** reusing GLA/USA/China tracks (reads as a reskin), and shipping a new track (we have no
composer and no licensed audio, and voice-cloning was already closed on evidence).

---

## Decision 2 — synthetic voice fidelity

### The verdict the user needs to hear plainly

The audio lead measured it rather than guessing. Against 277 retail GLA clips:

- **10.3× less energy above 3.6 kHz** — sounds muffled-robotic rather than "quiet soldier".
- **66% of energy in the 600–1200 Hz buzz band** vs retail's 47%.
- **Loudness is flat**: every clip normalised to the same RMS (1.01× spread) where retail varies **3.95×**.
  So a bark like "Ejecting!" is exactly as loud as a mumble "Moving." Ours never sounds urgent.
- **14 byte-identical clip groups covering 38 of 151 clips** — click a tank twice, hear the same bytes.

**His verdict: not shippable; a friend notices in the first mission — and the accent is not the reason.**

What works and should be defended: **zero GLA voice lines left**, zero dangling references, zero missing
WAVs, and the **writing is better than retail's** ("Trophy team here. / Looking for a ride."). The words
ship; the recording does not.

He also **falsified the project's own `VOICE-PROFILES-PLAN.md`**: rendering one sentence under all five
proposed espeak profiles moves pitch 3.5 semitones and the spectral centroid 6%, with formants unmoved. They
are five pitch-shifts of one speaker, and the plan's own falsification test fails. **Do not spend the 139-clip
re-render.**

### Recommendation: A — ship it as a disclosed compromise, and spend the effort on the fixable tells

**Trade-off:** a consistent zero-cost voice set that a friend will call synthetic — but nothing in the
remaining audio budget fixes that, and the cheap wins are elsewhere: **mix loudness** (the flat-RMS problem
is fixable in seconds and is the tell people notice first), the **6 silent `SuperweaponReady_{Ally,Enemy}_*`
EVA events** (in a LAN match you currently hear nothing when an enemy superweapon comes online), and the
music above.

**Rejected:** (B) investing in per-event loudness and variety — worth doing as part of A, but it does not
make it sound human; (C) one paid human recording session for the 43 EVA lines — highest quality per line,
but it is the first real money and the 154 unit barks would then be the new tell.

---

## One thing that cannot be decided from a report

The audio lead cannot listen — every claim above is spectral analysis, level measurement, hashes and source
reading. **A human spot-listen on `ukqsea`, `ukwsea`, and any `EvaUkr_Superweapon*` is worth more than the
remaining analysis.** If they sound acceptable, ship them and stop. If they sound like a robot reading a
manual, Decision 2 becomes urgent rather than important.
