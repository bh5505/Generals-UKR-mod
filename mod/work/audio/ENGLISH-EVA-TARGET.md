# ENGLISH-EVA-TARGET.md — the measurement that survives the language change

**Status: REFERENCE TARGET. Not a shipped state.**
Written 2026-11-29 by audio-lead, after the five Ukrainian-language clips were pulled from the tree
under decision **D7** (English, spoken with a Ukrainian accent).

This file exists because the *quality procedure* the Ukrainian five proved is language-independent.
When the English re-delivery lands (`FOR REVIEW\GROK-EVA-REDELIVERY-ENGLISH.md`), this is the test.

Every number below was **re-measured today on the archived clips**, not quoted from an earlier report.

---

## 1. The target

| Metric | espeak set (being replaced) | Grok Ukrainian set | **Target for the English five** |
|---|---|---|---|
| Energy above 3.6 kHz, set mean | **0.182 %** | **1.964 %** | **≥ 1.9 %** |
| Ratio vs espeak | 1.0× | **10.78×** | **≥ 10×** |
| Full-scale samples (≥ 32767) | 0 | **0** | **exactly 0** |
| Peak % FS | 97.66 % all five | 94.81 – 97.41 % | **94 – 98 %** |
| Burst concentration (loudest 10 % of HF frames) | 53.5 – 60.6 % | **89.7 – 94.5 %** | **≥ 85 %** |
| Spectral flatness, active frames | 0.049 – 0.093 | **0.226 – 0.317** | **≥ 0.20** |

**The one-line test:** run `grok-eva-measure.ps1` on the English five. If the set mean above 3.6 kHz
is **≥ 1.9 %**, the procedure transferred. If it lands near **0.18 %**, the top end was lost in
transport and the clips are no better than espeak no matter how good they sound.

---

## 2. Per-clip, as measured

`grok-eva-measure.ps1` — the same analyser as `verify-audio-claims.ps1`, which produced the
10.88× that justified the purchase. Not a reimplementation.

### Grok Ukrainian set (`mod\work\audio\grok-eva-ukrainian\`)

| clip | dur s | peak % FS | at FS | mean \|x\| | **top >3.6 kHz** |
|---|---|---|---|---|---|
| `EvaUkr_BaseUnderAttack` | 1.173 | 95.90 | 0 | 3520 | **1.317 %** |
| `EvaUkr_BuildingLost` | 1.039 | 97.41 | 0 | 3882 | **1.604 %** |
| `EvaUkr_GeneralLevelUp` | 1.694 | 96.39 | 0 | 4418 | **1.842 %** |
| `EvaUkr_InsufficientFunds` | 1.202 | 94.81 | 0 | 3476 | **3.428 %** |
| `EvaUkr_UnitLost` | 1.162 | 97.19 | 0 | 3811 | **1.627 %** |
| **set mean** | | | **0** | | **1.96376 %** |

### espeak set (`mod\work\audio\pre-grok-eva\` — now back in the tree)

| clip | dur s | peak % FS | at FS | mean \|x\| | **top >3.6 kHz** |
|---|---|---|---|---|---|
| `EvaUkr_BaseUnderAttack` | 1.389 | 97.66 | 0 | 2317 | **0.1709 %** |
| `EvaUkr_BuildingLost` | 1.189 | 97.66 | 0 | 2409 | **0.0815 %** |
| `EvaUkr_GeneralLevelUp` | 1.550 | 97.66 | 0 | 2354 | **0.2516 %** |
| `EvaUkr_InsufficientFunds` | 1.760 | 97.66 | 0 | 2101 | **0.2605 %** |
| `EvaUkr_UnitLost` | 1.128 | 97.66 | 0 | 2217 | **0.1469 %** |
| **set mean** | | | **0** | | **0.18228 %** |

Ratio 1.96376 / 0.18228 = **10.77×** (the brief's "10.8×" is correct).

---

## 3. CORRECTION: "0.88× retail" is wrong — it is 1.14× retail, i.e. ABOVE

The brief as issued to me said *"0.88× retail"*. **That figure is inverted and I have not copied it
into this target.**

The retail GLA reference is **1.719 %**, a mean over **277 retail clips** (`AUDIO-LEAD-DORIAN.md`
§5, reproducing round 7).

| | |
|---|---|
| Grok set | 1.964 % |
| Retail GLA (277 clips mean) | 1.719 % |
| **Grok / retail** | **1.14× — 14 % ABOVE retail** |

0.88 is retail ÷ grok (1.719 / 1.964 = 0.875). Read forwards, the Grok set **exceeds** the retail
announcer's top end rather than falling short of it.

**Why this matters, and it is not pedantry:** "0.88× retail, i.e. +1.2 dB above it" is
self-contradictory — a value *below* 1.0 cannot be *above* retail. A future agent inheriting the
0.88 figure would target a number that is **below** the real reference and would ship a duller set
than the one already achieved. The correct statement is: **the Grok set reached 1.14× the retail
announcer's top end — slightly brighter than retail, not 12 % short of it.**

**Caveat on the 1.719 % itself:** it was measured over the retail *EVA* corpus. The single retail
clip on disk here, `egunitl.wav`, measures **3.2986 %** — nearly double the 277-clip mean. So the
corpus figure is diluted by quiet and short lines, and the honest framing is a *band*, not a point:
**the Grok set sits between 0.60× and 1.14× of retail depending on which retail reference is used.**
Both readings are far from the 10.88× deficit, which is the actual claim being made.

---

## 4. Two over-claims in the brief I could not sustain

The brief asked me to record "sibilance, not a noise floor" as proven. Two parts hold and two do not.

**Holds — burst concentration.** 89.7 – 94.5 % of HF energy is carried by the loudest 10 % of HF
frames, against 53.5 – 60.6 % for espeak (even spread would be 10 %). This is the strongest single
result: high-frequency energy that is *concentrated in short events* is the signature of fricatives
and plosives. A steady hiss floor cannot produce this. **Use this as the headline test.**

**Holds — flatness beats espeak.** Active-frame SFM 0.226 – 0.317 vs espeak 0.049 – 0.093. The
Grok clips are far less tonal than espeak, i.e. they contain genuine noise-like content.

**Does not hold — "not a noise floor".** Minimum frame level is **−54.1 dBFS** on the Grok set
versus **−180 dBFS (exact digital silence)** on espeak. There *is* a measurable floor in the Grok
clips; what is true is that it is ~50 dB below peak and quiet, not that it is absent. Phrase it
as "the floor is quiet and does not carry the HF energy", not as "there is no floor".

**Does not hold — flatness as proof of sibilance.** `grok-eva-flatness.ps1` states its own rubric:
`0.4–0.7 = real fricative/sibilant`, `< 0.3 = strongly tonal`. The measured 0.226 – 0.317 sits
**below** the fricative band. So flatness here proves "not broadband white noise" and "much less
tonal than espeak" — it does **not** independently certify sibilance. Burst concentration is what
carries that claim.

**Also unreliable:** `grok-eva-topend-proof.ps1` reports a VAD ratio of **1.0** and **2.1** on
`GeneralLevelUp` and `BuildingLost` — values its own legend defines as "hiss-like" — while other
clips report 79× and 34,611×. The mean of 6,941× is dominated by outliers and is not meaningful.
**Do not quote the VAD ratio.** Burst and flatness are the usable columns.

---

## 5. The procedure to apply to the English five

Unchanged from what produced the above (recorded in `grok-eva-normalise.ps1`):

1. **Crest-aware normalisation, +10 – +12 dB**, targeting peak 94 – 98 % FS, **never a full-scale
   sample**. The source clips arrived at 36 – 42 % FS; that is the whole reason this step exists.
2. **Soft-knee shaper** above 30000, ceiling 32000. No hard clipping — capped samples read as
   distortion and inflate the HF metric dishonestly.
3. **Sibling equalisation** to 1.0000× spread across the set, so no one line is louder than its
   neighbours. A loud `InsufficientFunds` that fires repeatedly is the worst possible outlier.
4. **Re-measure all seven columns** and compare to §1 before installing anything.

**Reject a file if:** it has any full-scale sample, its peak exceeds 98 % FS, it runs outside
0.8 – 2.0 s, or its top end falls under 1.0 %.

---

## 6. What this does NOT claim

- **This does not fix the EVA.** 38 of the 43 installed clips are still espeak. The five are five.
- **Nobody has listened to any of them.** Every figure here is numerical. The measurement says the
  top end exists; it cannot say the words are intelligible or that the accent sounds Ukrainian.
- **The unit voices are untouched** and remain 0.92× separable — a player still cannot tell two
  units apart by ear. That is measured on 78 between-set / 260 within-set pairs and it is a
  separate, larger problem than the announcer.
