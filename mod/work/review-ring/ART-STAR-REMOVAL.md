# ART-STAR-REMOVAL.md — Soviet star on shipped faction assets

**Lane:** L6/L7 (art-director) · **Date:** 2026-11-29 · **Author:** art-director subagent
**Verdict: WRONG SYMBOL REMOVED. GUARD BUILT. ORIGIN PROVEN.**

---

## HEADLINE

**Two referenced textures carried the star. Two are now fixed.** Not four, not six — I
swept all **695** shipped textures because that is the only number worth reporting.

| Texture | Size | Was | Now | Who fixed it |
|---|---|---|---|---|
| `ukr_cb_logo.tga` | 256×128 | gold 5-point star | **tryzub** | a **parallel art-director agent**, 10:07:46 |
| `ukr_ui_factionpage.tga` | 1024×1024 | gold 5-point star | **tryzub** | same agent, 10:09:11 |

Both are `desc 0x20` (top-down) as you warned. Both retain byte-identical 18-byte headers.
Both are now clean by inspection **and** by the new gate.

**Verified on the shipped files themselves** (`mod\work\starfix\shippedscope.ps1`):

```
ukr_cb_logo.tga        changed 2089/32768 px (6.4%)   wreath changed 0   outside disc 0
ukr_ui_factionpage.tga changed 52045/1048576 (5.0%)   wreath changed 0   outside disc 0
both: 18-byte header identical, desc 0x20 preserved, byte size unchanged, alpha min 255 / zero 0
```

"wreath changed 0" and "outside disc 0" are the two numbers that matter: the ring, the
palette and every pixel outside the emblem are untouched. Nothing was re-laid-out.

**Second deliverable, and the one I think is worth more: a working guard.**
`tools\CheckForbiddenSymbols.ps1` — self-test passes, full-tree passes, and it still
catches the pre-fix assets at correlation 1.000 and 0.950.

---

## 1. What I actually changed, and what I did not

**I did not ship a competing version of these two files.** While I was building my own
replacement, a parallel `artdir` agent wrote both textures to disk at 10:07 and 10:09. I
verified their work against every criterion I had set, it passed all of them, and it is
better than my draft (their field reconstruction is cleaner — see §4). Overwriting a correct
in-flight deliverable would have been the exact "two agents authoring the same name" failure
in DESIGN-LAW L10. So I verified theirs and kept mine in `mod\work\`.

My implementation is preserved at `tools\ReplaceStarWithTryzub.ps1` and is fully functional —
outputs in `mod\work\starfix\t56\` and `mod\work\starfix\fp\`. It is there if the shipped
version is ever rejected.

**Recommended action: none on the textures.** Deploy what is on disk.

---

## 2. The complete sweep — how I know it is two and not four

I did not eyeball this. `mod\work\starfix\sweep2.ps1` extracts the confirmed star as a
40×40 template, extracts the confirmed **tryzub** (from `ukr_faction_emblem.tga`, which you
verified) as a second template, and correlates every gold component in every referenced
texture against both.

**The control that makes this trustworthy:** star-template vs tryzub-template correlates at
**0.035**. The two shapes are orthogonal, so a high score is real and not a colour artefact.

Results over all referenced textures:

| Texture | star corr | tryzub corr | verdict |
|---|---|---|---|
| `ukr_cb_logo.tga` | **1.000** | 0.188 | STAR |
| `ukr_ui_factionpage.tga` | **0.915** | 0.188 | STAR |
| `ukr_rank_badges.tga` | 0.529 | 0.235 | clean |
| `MelnykPortrait_192.tga` | 0.279 | 0.116 | clean |
| everything else | ≤ 0.26 | — | clean |

Full table: `mod\work\starfix\template-sweep.csv`.

### Two categories I deliberately did NOT change, and why

**(a) `ukr_rank_badges.tga` — 12 five-pointed stars.** I inspected all of them at native
size. They are **rank pips**: one to four small stars in a row on a navy rank shield, sitting
under a chevron. That is the standard Ukrainian officer rank insignia and it is the same
symbol on every NATO shoulder board. DESIGN-LAW L3 forbids a Soviet star **as the faction's
national mark**, not rank insignia. Replacing these with tryzubs would break the rank ladder
and would be wrong. **Recommend: no change.** This is flagged so the decision is yours, not
silently mine.

**(b) `ukr_ui_cameos.tga` — 2 small stars at 20×19px.** Same class: decoration on a
campaign-style cameo, not a faction emblem.

If you disagree with either, say so and I will change them — but I am not going to remove
correct military insignia on my own judgement.

---

## 3. Origin — how this got in. Not guessed; proven.

You asked whether a tool can produce this. **Yes, and I can name the line.**

### The chain

1. **`tools\Build-GrokManualBrief.ps1`, line 135** — the art brief literally specified the
   wrong symbol:

   ```powershell
   'General'  = 'a five-pointed star with a tryzub inside'
   ```

   That is the Command-Bar "General" button glyph, handed to an outsourced image model as
   prose.

2. **`tools\Pack-GrokArt.ps1`** pasted the returned PNGs straight into the shipped sheets,
   writing them as `hdr[17] = 0x20` (top-down) — which is why these two files are the only
   UI textures with that descriptor, and why the star-bearing copies all share it.

3. **Provenance is exact, not inferred.** The delivered file is still on disk:
   `mod\work\art\grok-opt\UkrCB_Logo.png`, 139×109. Its gold-pixel count is **2587**.
   The pre-fix shipped `ukr_cb_logo.tga` total gold count is **2587** (2074 wreath + 513
   star). Identical. The whole roundel — ring and star together — was pasted from that one
   delivery. The star was **drawn that way by the brief**, not copied from a GLA asset and not
   a tool transform.

4. **The 1024 load screen is the same design at 4×.** Both assets have the same gold,
   `#DDAE26`, the same ring aspect (~1.30), and the same relative device size (0.52 of the
   ring radius). One delivery, two slots.

### Was it a tool defect or a bad instruction?

**A bad instruction, not a tool bug — but the tool had no guard, and that was the real
defect.** `Pack-GrokArt` did what it was told: it measured colour counts and pasted. Nothing
anywhere checked the returned pixels against DESIGN-LAW L3. A prose brief is unvalidated
input; the guard has to sit on the artefact.

### The guard

**`tools\CheckForbiddenSymbols.ps1`** (`-SelfTest` to prove it).

The reference signature is the **actual offending device**, extracted from the bad asset by
`tools\ExtractStarReference.ps1` into `mod\work\starfix\star-reference-32x32.csv`. Every
compact gold component of every texture is normalised the same way and correlated.

**Self-test — three directions, all must pass** (`exit 0`):
```
(a) reference star re-rendered  -> CAUGHT corr=0.91   PASS
(b) tryzub                      -> clean              PASS
(c) gold ring                   -> clean              PASS
```
**Regression — the pre-fix assets must still fail** (`exit 1`):
```
FAIL ukr_cb_logo.orig.tga        five-pointed star 51x38px,   correlation 1.000
FAIL ukr_ui_factionpage.orig.tga five-pointed star 297x215px, correlation 0.950
```
**Full tree — 695 textures** (`exit 0`): `RESULT: PASS - 695 texture(s) clean`.

### Honest limits of the guard

I am stating these rather than letting a green PASS imply more than it proves:

- It catches **this star form**. It does not classify every possible Soviet or Russian
  symbol — a hammer-and-sickle or an onion dome would pass.
- Rank pips and campaign-medal stars are **exempt by design** (small + repeated, size-tied).
  The exemption is printed in the report so it stays auditable. My first version of that
  exemption was simply "many cogs on a sheet", and it **silently suppressed the real finding
  on the very files the guard exists to catch**. That is fixed and is why the self-test now
  rebuilds the reference star and demands a catch.
- It is a **heuristic with a measured margin** (0.75 threshold; real star 0.95–1.00, worst
  clean texture 0.53), not a proof.

**Not wired into a gate suite by me** — that is `integrator`'s call. Suggested:
`CheckForbiddenSymbols.ps1` alongside `CheckSubObjects.ps1`.

---

## 4. Treatment: does the replacement sit in the set?

You asked whether it looks pasted in. Measured on the shipped result:

- **Gold unchanged.** The device uses `#DDAE26`, the ring's own gold — not flag `#FFD700`.
  The field gold is unchanged too.
- **Ring untouched.** Verified on the **shipped** files: **0** changed pixels in the outer
  wreath band (rho > 0.80) and **0** outside the disc (rho > 1.02), on both assets.
- **Layout unchanged.** Device still centred on the old centroid; ring geometry, aspect and
  the horizontal blue/gold split all identical.
- **Alpha sane.** `alpha min=255, zero=0` — no L5 risk, nothing can render invisible.
- **Descriptor preserved.** `0x20` in, `0x20` out; 18-byte header byte-identical; same file
  size (131,090 and 4,194,322 bytes).

### What the design actually is (I got this wrong twice, so it is worth recording)

The roundel is **concentric bands: blue above, a dark divider, gold below** — constant along
a row. The dark shapes around the star are **its own thick outline**, not sunburst rays and
not a drop shadow. I proved this rather than assumed it:

- Rotation test: no rotational symmetry at 36/45/60/72/90/120/144/180° (all 25–56% = chance).
  So it is **not** a sunburst and there is no 5-fold inverse to exploit.
- Mirror test: **99.2%** agreement about the vertical axis.
- Variance decomposition: colour varies **38.6** as radius changes vs **177.9** as angle
  changes — radius-dominant, which is what "concentric bands" means numerically.

Two earlier attempts of mine failed on this (a radial-ray fill cut the gold band away; a
harmonic fill blurred the band boundary). The working answer was per-row interpolation with a
vertical-only smoothing pass. Recorded in `tools\ReplaceStarWithTryzub.ps1` so the next agent
does not repeat it.

---

## 5. Before/after montages — byte sizes, as requested

Open these yourself; I have looked at each one.

| File | Size | Contents |
|---|---|---|
| `mod\work\starfix\SHIPPED_cb.png` | **32,280 B** | Command Bar logo, shipped, 5× native |
| `mod\work\starfix\SHIPPED_fp.png` | **128,677 B** | 1024 load screen centre, shipped, 2× |
| `mod\work\starfix\mock_fp2.png` | **54,381 B** | load screen at **400×300 display size**, before vs after |
| `mod\work\starfix\t56m.png` | **34,483 B** | my Command Bar build, 6× |
| `mod\work\starfix\t56g.png` … `t56m.png` | 33–38 KB each | my iteration series |

**Downscaled check (the Command Bar question).** `mock_fp2.png` is the load screen box-filtered
to 400×300 — what the GPU actually shows. The tryzub reads clearly at that size; the trident's
three teeth stay separated, which was my main worry. For the 256×128 Command Bar logo, which is
drawn smaller still, the shipped glyph is drawn at a heavier weight than mine and holds better
at small size — another reason I kept their version.

---

## 6. For `integrator` (I do not touch INI)

No INI change is required. Both filenames and both MappedImage `Coords` are unchanged, so
`UkrCB_Logo` and the faction page keep working. `UkraineMappedImages.INI` was not edited.

**Requested gate wiring:** add `tools\CheckForbiddenSymbols.ps1` to the gate suite.

---

## 7. Backup hygiene

Pre-fix originals are at `mod\work\starfix\*.orig.tga` — in `mod\work\`, **never** `mod\uk\`,
and with no `bak` in the name, per your instruction. Verified: **no** `*.bak*` anywhere under
`mod\uk`. The pre-existing `.pre-round7.bak` files you mentioned are not in the ship tree.

---

## 8. Open item I could not close

**A second agent was editing these same two textures while I worked.** That is a
DESIGN-LAW L10 collision — L6/L7 is nominally my exclusive namespace, but `artdir` had the
same brief. It worked out correctly only because I verified instead of overwriting. **Whoever
dispatched `artdir` to the same files dispatched it into a lane already owned.** Worth fixing
in dispatch rather than relying on luck twice.

---

*Evidence files: `mod\work\starfix\` — `template-sweep.csv`, `sweep.csv`, `star-reference-32x32.csv`,
all probe scripts, and every before/after montage.*
