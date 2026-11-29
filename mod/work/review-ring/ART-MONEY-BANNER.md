# ART — Money Banner (control bar money plate)

**Agent:** art-director · **Date:** 2026-11-29 09:40 · **Target:** `v2.26` shipped tree
**Deliverable:** `mod\uk\Art\Textures\ukr_cb_base.tga` (lane L7) + gate `tools\CheckMoneyPlate.ps1`

---

## Headline

**The plate had to be DRAWN. Punching alpha reveals nothing — it shows the terrain behind the control bar.**

The brief's central finding was wrong, and in the direction that mattered: retail does **not** cut
an alpha hole behind the money. Retail's money region is **opaque**, exactly like ours, and carries
its plate **baked into the same opaque texture**. Our texture simply has no plate. There was no
hidden layer to reveal.

**The bug is real and the user's eye was correct.** The fix is built, measured, and gated.

Second finding, same region: our bar's vertical divider seam sits at **x=398**, which is **inside**
the money window — it was cutting a dark line straight through the `$`. The text was sitting on top
of a structural divider. That is gone too.

---

## 1. The rect mapping — verified, and the brief's alpha number explained

Your arithmetic was right. I verified it three ways:

| check | result |
|---|---|
| `MappedImage UkrCB_Base` Coords `0,55..799,255` @ Position `0,399` Size `800,200` | 1:1, no scaling |
| late `ImagePart` rewrite in `ControlBarScheme.cpp` | same `0,399 / 800,200` |
| so `sheetY = screenY - 344` | `screen 443..462` → `sheet 99..118` |

Retail's schemes use the identical mapping (`Coords Top:55`, `Position Y:399`).

**But the alpha=0 you measured was a mapping error, not retail's design.** I reproduced it exactly:

```
mapping                               SU      SA      SN
screenY-344   (correct)             0.0%    0.0%    0.0%    <- money rect, fully opaque
screenY-399   (Position used as Top) 100%    100%    100%   <- subset of the bar's TOP CUT-OUT
raw screenY                         0.0%    0.0%    0.0%
```

`screenY-399` is off by **55 rows** — exactly the `Coords.Top` value. That lands in the command
bar's big see-through cut-out (retail sheet rows 55..104, where it opens onto the battlefield),
which is unrelated to the money window. I confirmed this visually: with alpha composited over a
checker, retail's transparency is the **gaps between chrome plates**, not a hole behind the money.

**Retail's money rect is alpha 255/255, 1580/1580 pixels, in all three bars:**

| | alpha=0 in money rect |
|---|---|
| retail `SACommandBar` | 0 / 1580 |
| retail `SUCommandBar` | 0 / 1580 |
| retail `SNCommandBar` | 0 / 1580 |

The four RGB values quoted in the brief (`22,25,30` · `18,21,26` · `37,42,49` · `36,40,48`) match
**no retail row**, but they match **our** `ukr_cb_base` exactly (`imgRows 56-60`, `64-67`, `82`,
`83-90`). So that table was sampled from our texture, at rows that weren't the money rect either.
The conclusion drawn from it — "the grey is flat by construction" — happens to be true, for a
different reason: there is no plate at all.

---

## 2. Punching alpha, done rather than argued

I ran the experiment. Money rect → alpha 0, composited over real terrain sampled from an actual
frame. See `mod\work\moneybanner\view\PUNCH-TEST.png`.

The control bar is drawn **over the 3D world**, and `UkrCB_Base` is the **last** thing drawn
(`Layer 4`; it is the only `ImagePart` in the scheme; nothing is beneath it). So transparent here =
**terrain shows through the command bar**. The test frame shows exactly that: grass, a blue strip
and a dark strip bleeding through the middle of the control bar, with `$ 10000` on top of it.

**This would have been a worse bug than the one we started with** — a hole in the HUD. It is also
what design law **L5** exists to prevent.

So: no alpha was changed. **0 alpha bytes differ** between the old and new texture.

---

## 3. What I actually shipped

A recessed well drawn into `ukr_cb_base.tga`, 3 px proud of the text window, so the bevel stays
outside the 79×19 text area and never fights the glyphs.

```
plate band  x 357..441   y 96..121    (85 x 26 px)   = 2210 px changed, exactly
  socket      1 px, (18,21,27)        cuts into the bar surface
  shadow      1 px, (8,9,12)          top + left      -> light from above
  catch light 1 px, (86,97,114)       bottom + right
  interior    vertical ramp (14,16,21) -> (30,35,44), photo-negative of that bevel
  corners     shadow corner wins, so the catch light can't out-glow the shadow
```

Palette is our steel ramp (`#2E3238` family). **No gold** — retail's plate is GLA gold-bezel chrome,
which is not ours to copy; the restraint is the point.

**The seam at x=398 is now covered** (luminance step across it inside the plate: **14.7 → 0.0**).

Numbers as written to disk:

| | before (`v2.26`) | after |
|---|---|---|
| alpha bytes changed | — | **0** |
| distinct RGB in money window | 11 | 59 |
| row-mean luminance span | 2.9 | 17.9 |
| seam step at x=398 | 14.7 | **0.0** |
| text contrast (white on field) | 217.2 | **229.4** |
| header / size / desc | 1024×256, 32bpp, `0x08` | unchanged |

Files:
```
mod\uk\Art\Textures\ukr_cb_base.tga      1048594 B
  sha256 F4A25932BF335B25F702337F098A283761A9FC7AD0113387A40E1C9EA34F09DB
backup (mod\work, never mod\uk):
  mod\work\moneybanner\backup\ukr_cb_base.pre-moneyplate.tga
  sha256 91348820D354149A55E1870494E8DC9C724889FC62F0EBCED9983B0692AD3F32
```

One texture serves **all four** control-bar schemes — `Ukraine8x6` and the three general variants
all use `MoneyUL X:360 Y:443 / MoneyLR X:439 Y:462` and `ImageName UkrCB_Base`.

---

## 4. Before / after at native size

`mod\work\moneybanner\view\` — every image below is **native 1:1** unless labelled.

- `COMPARE-1x.png` — retail / v2.26 / fixed, stacked, native
- `BA2-native-1x.png` — before/after, native, with the real money text at the engine's position
- `BA2-native-3x.png` — same at 3× (only to prove the bevel isn't a smudge)
- `PUNCH-TEST.png` — the alpha-punch experiment
- `OURS-bar-1x.png` — the whole shipped bar from a real capture

At 79×19 the plate reads as a plate: a dark inset with a lit lower edge and a visible surround. It
does **not** rely on fine detail, which is why it survives 1×. At 3× it is still clean — no dither,
no gradient banding, no text collision.

Judged honestly against retail: retail's plate is heavier and more ornate (outlined, gilded, with a
gradient mesh). Ours is deliberately plainer. It matches *our* bar's flat steel language rather than
retail's screenshot-and-chrome language. I think that is correct — copying retail's bevel onto a
flat panel would read as a sticker.

---

## 5. Item 3 — the other element windows

**Answer: no, there is no second money-bug hiding behind the other windows.** But the reason is
more interesting than "they're fine", and there is one genuine open item.

I checked every window `ControlBarScheme.cpp` positions by name. Two distinct situations:

**(a) Covered by their own button image — the base underneath never shows.**
`General`, `MinMax`, `UAttack` are exactly covered (button size == cell size). `Options`, `Worker`,
`Beacon`, `Chat` are **35 px wide in a 37 px cell**, so the base peeks ~1 px each side — that
1 px reads as part of the button chrome, not as a missing plate.

All these button images are authored with real structure already
(`ukr_cb_small` cells: 67–191 distinct luminances, stddev 25–92, alpha 0 holes present and used).
So they are not flat.

**(b) Genuinely exposed, base texture only — and only one of them still looks wrong.**

| window | what draws there | verdict |
|---|---|---|
| `MoneyDisplay` | base only | **was the bug — fixed** |
| `PowerWindow` (259,470–536,475) | base only, overlaid by `UkrCB_PowerWindow` | see below |

**`PowerWindow` — the open item.** Our base under it is genuinely flat (4 distinct luminances,
stddev 3.5) where retail has 176–207 distinct / stddev 89–95. It is a 278×6 strip, filled at runtime
by `W3DPowerDraw` with the power bar. On the shipped frame it measures 17 distinct / stddev 2 — i.e.
it reads as a clean flat strip, which is arguably *correct* for a progress bar. But it is the one
place left where retail has a frame and we have none. **I did not change it**: it needs a decision
about whether the power bar gets a drawn surround, and it is not the same defect the user reported.
Flagging it rather than quietly "fixing" a thing I can't see the frame context for.

The `Options`/`Worker`/`Beacon`/`Chat` cells are flat-ish in the base (7–8 distinct) *by design* —
they exist only to sit behind their buttons. Not a defect.

---

## 6. Gate

`tools\CheckMoneyPlate.ps1` — new. Encodes the three properties any recessed well has, and does
**not** demand retail's chrome:

1. **OPAQUE** — alpha 255 across the window. (An alpha hole renders *nothing*; that is the trap.)
2. **SHADOW** — interior darker than the darkest top-bevel row, by ≥ 6.
3. **LIGHT** — bottom bevel brighter than the interior, by ≥ 20.
4. **BOUNDARY** — plate band measurably differs from the bar surface outside it, by ≥ 4.
5. **NO SEAM** — no divider step > 2 luma inside the window (catches the x=398 class of bug).

Thresholds are **calibrated on the real files**, not guessed:

```
              v2.26(preserve)  fixed   threshold
Shadow            -1.0         15.5    >= 6
Light             -1.9         71.5    >= 20
Boundary           0.4          9.8    >= 4
SeamStep          15.0          0.0    <= 2
```

**Self-test proves the rule fires on the texture that actually shipped the bug:**

```
$ tools\CheckMoneyPlate.ps1 -SelfTest
SELFTEST PASS: v2.26 texture correctly REJECTED
    - no recessed shadow: interior is only -1.0 darker than the top bevel (need >=6)
    - no catch light: bottom bevel only -1.9 brighter than the interior (need >=20)
    - plate is not distinguishable from the bar surface: boundary 0.4 (need >=4)
    - divider seam still crosses the money window: step 15.0 luma at x=398 (need <=2)

$ tools\CheckMoneyPlate.ps1
PASS  ukr_cb_base.tga  money plate present (shadow=15.5 light=71.5 boundary=9.8 seam=0 opaque=yes)
```

**The gate earned its keep on me.** My first plate drawing ramped the interior *bright at top →
dark at bottom*, contradicting the dark bevel line above it — physically wrong, and it read as an
embossed panel fighting its own shadow. I could not see that at 1×; the gate rejected it. Fixed.

---

## 7. What is NOT done — read this before calling it shipped

1. **No in-game capture of the fix.** Design law L8: "screenshot or it didn't happen." I rendered
   the plate from the real texture with the real text at the engine's position, which is strong
   evidence but is **not** a game frame. Someone with `Generals.exe` must capture the bar and look.
   I do not own the process.
2. **Not deployed, not packed, not tagged.** Release lane's job.
3. **`TexAlphaAudit.ps1` still exits non-zero** (~130 textures report partial alpha, pre-existing,
   including `ukr_cb_base` at 61% opaque — that is its normal transparent margin, not a defect).
   Unchanged by this work; noting it so my silence isn't read as a green.
4. **INI: none needed.** No lane conflict, nothing for `integrator`.

## 8. The star — status, honestly

**Not delivered by me. It is mid-flight in another lane and I stayed out of it.**

Evidence it is still unfixed on disk (`ukr_cb_logo.tga`, `ukr_ui_factionpage.tga` both still
`2026-11-28 15:26:59`, i.e. yesterday):

`mod\work\moneybanner\view\LOGO-4x.png` — the RightHUD emblem is a **gold five-point star on a
blue/yellow roundel**. That is the Soviet device sitting on a Ukrainian flag, which is precisely the
L3 / L2 failure.

The star lane was **actively writing** while I worked — `mod\work\starfix\dbg.ps1` at 09:35,
`ReplaceStarWithTryzub.ps1` rebuilt at 09:11, scratch renders in `mod\work\art-star\` through 09:33,
live PowerShell children at 09:38. Its writer owns `ukr_cb_logo.tga` / `ukr_ui_factionpage.tga`; had
I overwritten those files I would have corrupted a running iteration and lost its work.

So: **the worse defect is still open, in someone else's hands, and converging.** I did the cheap one
properly and gated it rather than racing for a half of both.

---

## Appendix — reproduction

```
tools\MakeMoneyPlate.ps1              draws the plate (asserts seam@398 + current state; rewrites in place)
tools\CheckMoneyPlate.ps1 -SelfTest   gate + proof it fires
mod\work\moneybanner\probe*.ps1       all measurements quoted above
mod\work\moneybanner\view\            native-size evidence images
```

Extracted retail reference (read-only): `mod\work\moneybanner\retail\` —
`sacommandbar.tga`, `sucommandbar.tga`, `sncommandbar.tga` from `TexturesZH.big`.
