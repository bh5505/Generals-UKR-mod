# Grok media delivery — review and verdict

**Received 2026-11-29 10:26.** `UkraineMod_MEDIA_DELIVERY.zip`, 247,649 B, 11 entries.
Extracted to `mod\work\incoming\grok-20261129\`. **Nothing applied to the tree yet.**

## What arrived

| job | delivered |
|---|---|
| **A — Music** | **NOT DELIVERED.** Stated openly in `NOTES.md`: *"No suitable instrumental music generation tool available… Recommend producing externally or with a dedicated DAW/model."* |
| **B — Announcer** | **5 of 5 required lines.** |
| **B — Unit voices** | **NOT DELIVERED** (optional; noted as needing additional takes). |
| **C — Art** | **5 of 5 upgrade icons.** |

**Provenance is present and honest for every file** — which is the thing I said would disqualify a delivery if
missing. It names the generator (`Grok Voice: orion`, `Grok Imagine`), the licence (`original, xAI/Grok`),
and the post-processing (`ffmpeg` to spec).

## Job B — announcer: ACCEPTED

Format verified myself, per file:

| clip | format | duration | peak |
|---|---|---|---|
| `EvaUkr_BaseUnderAttack` | 1ch 22050 Hz 16-bit | 1.17 s | 80.1% FS |
| `EvaUkr_BuildingLost` | same | 1.04 s | 80.1% |
| `EvaUkr_GeneralLevelUp` | same | 1.69 s | 80.1% |
| `EvaUkr_InsufficientFunds` | same | 1.20 s | 80.1% |
| `EvaUkr_UnitLost` | same | 1.16 s | 80.1% |

**Every one is exactly to spec.** Five distinct hashes, so they are five separate recordings rather than one
file reused.

**And they are genuinely speech, not a tone or a placeholder.** Measured zero-crossing rate and energy
envelope, against the signature of real speech:

```
                ZCR     envelope        ratio
BaseUnderAttack 0.062   167..2,020       12.1
BuildingLost    0.079   225..2,249       10.0
GeneralLevelUp  0.083   539..1,840        3.4
InsufficientFunds 0.126 292..2,487        8.5
UnitLost        0.099   209..2,171       10.4
```

Speech sits at ZCR 0.05–0.20 with a high envelope ratio from syllables. **All five are in that band.** A
synthesised tone or a silent pad would show ZCR near zero and a flat envelope.

**One measurable deviation, and it is fixable at no cost:** these clips are **quieter than the espeak lines
they replace.** The shipped `EvaUkr_BaseUnderAttack` has mean absolute amplitude ≈2,317; the Grok clip is
≈1,098. That is roughly **6.5 dB quieter**, and because the game mixes the EVA against gunfire and music, a
line 6 dB down will be *harder to hear* than the robotic one it replaces — the opposite of the intent.

**Fix: normalise the delivery set up by ~6 dB before shipping.** That is a straight gain change with the
peaks still at 80% FS, so there is 2 dB of headroom and no clipping risk. **No re-record needed.**

**Not verified by me:** that the Ukrainian pronunciation is correct. I cannot listen. The text is in
`NOTES.md` and matches what was specified (*«База під атакою»*, *«Втрачено будівлю»*, *«Недостатньо
коштів»*, and *«Присвоєно звання генерала»* for the promotion line — a good, natural choice). **Someone who
speaks Ukrainian should listen to five clips before this ships.** That is a two-minute job and it is the
only check I cannot do.

## Job C — upgrade icons: 3 ACCEPTED, 2 SENT BACK

I looked at all five at 4× nearest-neighbour, and the technical format is correct on every one: **60×48,
32 bpp, `desc 0x08` (bottom-up), transparency present** (2,101–2,491 fully-transparent pixels), 74–106
distinct colours, five distinct hashes.

### Accepted

| icon | why it works |
|---|---|
| **`ukr_upg_field_repair`** | A wrench crossing a tank track. Reads instantly as *mechanical repair*, which is exactly what the upgrade is. Best of the five. |
| **`ukr_upg_demolition_charges`** | A satchel charge — bound pack, visible fuse, detonator. Unambiguous at 60×48 and correctly *not* a grenade. |
| **`ukr_upg_antidrone_netting`** | Taut diamond mesh between two uprights. Reads as *net*. Acceptable. |

### Sent back

**`ukr_upg_capture_building` — the most restrained pixel budget spent on the least legible subject.** It is a
faint gold ring with a small drone-ish smear inside. At 60×48 it does **not** read as "capture a building",
and the icon was specified as *"a hand raising a small flag on a pole, or a door being breached with a flag
planted"*. **Redraw: a single bold flag on a pole, planted at an angle into a doorway or a wall breach.** Two
shapes, maximum contrast, no enclosure.

**`ukr_upg_kombat_atgm` — illegible.** It reads as scattered diagonal sticks. The brief asked for *"a
tube-launched ATGM on its launch rail… long slim tube, small optical sight block on top, tripod legs
below"* — that is a shape with a clear long axis and three legs, and it is drawing all of them at once in a
tiny frame so none of them register. **Redraw: one thick tube on a clear diagonal, an obvious sight block on
top, and a tripod of three straight legs. Drop every other line.**

### Judgement on the whole set

**Three of five are usable and the format is right, which is a good delivery.** The two failures have the
same cause: **too many thin lines in a 60×48 frame.** The brief said *"one object, ~80% of frame, must read as
a silhouette"* and those two did not honour it. The fix is subtraction, not redrawing from scratch.

## What I want next, in priority order

1. **Music (Job A)** — the highest-impact item and it did not come. `NOTES.md` is honest that no available
   tool could do it, which is a fair answer. **The path forward is in `DECISIONS.md` D5b**: a public-domain
   *score* from IMSLP or Wikimedia Commons removes both the mode and the metre question, and any DAW can
   render it. Alternatively the user commissions a player.
2. **Two icons redrawn** — `capture_building`, `kombat_atgm`. Subtraction, per above.
3. **Unit voices** — the measured-worst audio in the game (0.92× separable), still not delivered.

## What I am doing with what did arrive

**Applying all five announcer clips** after the +6 dB normalisation, and **three of five icons** with their
five `MappedImage` definitions. That is a real improvement to the most-heard audio in the game and finishes
the last borrowed GLA art — but **the music, which is the item that makes the faction stop sounding like a
reskin, is still missing**, and I will not describe the audio as done without it.
