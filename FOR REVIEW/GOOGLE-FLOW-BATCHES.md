# Google Flow — batch map (max 9 per request)

Flow returns **video (MP4)**. Cap for this project: **9 generations per request** (19 failed; 10 also failed). Do **not** ask Flow for `.wav` / `.mp3` — Batch 01 arrived as MP4; we convert here.

**Batch 01 is DONE** (5 announcer lines installed). Batch 02 was the next 10 (in flight or pending). From **Batch 03 onward, every batch is ≤9**.

Full line text and casting rules: `GOOGLE-FLOW-AUDIO-REQUEST.md`.

---

## Batch map (do in order)

| Batch | Count | Contents |
|---|---|---|
| **01** | **5** | **DONE.** Announcer FIRST five. `mod/work/audio/flow-20261129-batch01/` |
| **02** | **10** | Announcer: LowPower → Enemy Nuke detected (MP4 paste already issued) |
| **03** | **9** | Announcer: Enemy Particle detected → Own Particle ready |
| **04** | **9** | Announcer: Own HIMARS ready → Ally Particle launched |
| **05** | **9** | Announcer: Ally superweapon → Own sniper compromised (paste issued) |
| **06** | **1** | Announcer leftover: Own ColonelBurton (paste issued) |
| **07** | **9** | Unit RIFLE part A (paste issued) |
| **08** | **5** | Unit RIFLE part B (paste issued) |
| **09** | **3** | Unit VOL only (one cast per request) — **paste below** |
| 10 | 9 | Unit BUILD part A |
| 11 | 6 | Unit BUILD part B |
| 12 | 6 | Unit MOB |
| 13 | 3 | Unit VSN |
| 14 | 8 | SAB |
| 15 | 9 | TRP part A |
| 16 | 1 | TRP leftover |
| 17 | 9 | T72 (+ upgrade `ukura`) |
| 18 | 8 | ABR |
| 19 | 9 | MAR (8) + STG (1) |
| 20 | 9 | SHK part A |
| 21 | 2 | SHK leftover |
| 22 | 9 | HIM part A |
| 23 | 2 | HIM leftover + `ukurb` |
| 24 | 8 | BOM |
| 25 | 9 | PIK part A |
| 26 | 1 | PIK leftover |
| 27 | 9 | RPG |
| 28 | 9 | MIG |
| 29 | 9 | F16 part A |
| 30 | 2 | F16 leftover + eject `ukpeja` |
| 31 | 2 | Music: `UKR_Theme` + `UKR_Score` |
| 32 | 4 | In-match `UKR_Game_01` … `04` |

Keep one cast description fixed inside a unit batch. Do not mix tanker and pilot in one request.

---

## After Flow (any speech batch)

Send the MP4 zip here. Conversion on this end:

```
ffmpeg -y -i INPUT.mp4 -vn -ac 1 -ar 22050 -sample_fmt s16 -c:a pcm_s16le OUT.wav
```

---

## What to paste into Flow for Batch 03 (9 video clips)

Same announcer woman. **MP4 only — no WAV.** Copy everything inside the box.

```
BATCH 03 — Ukraine Mod announcer (9 video clips)

Output: nine separate short VIDEO clips (MP4), same format as before.
Do NOT produce WAV, MP3, or audio-only files. Video with a clear spoken audio track is required.

Rules for every clip:
- English with a Ukrainian accent. Not American, not British.
- Silent studio. No music, no echo, no radio crackle, no sound effects under the voice.
- SAME woman as the previous announcer clips: about forty, calm military announcer, medium-low voice, steady, slightly detached.
- She says the sentence EXACTLY ONCE, then is silent. No second reading. No extra words.
- Do not shout. Do not whisper.
- Keep speech under about 2 seconds. Short video is fine.
- Do not say "Scud" unless the sentence below literally contains those letters.

Generate nine separate MP4 clips. Keep the SAME woman for all nine.
Name or label each clip so the sentence is obvious (for example Woman_announces_enemy_particle_cannon_detected.mp4).

1) label: enemy_particle_cannon_detected
   Sentence: "Enemy particle cannon detected."
   Delivery: controlled alarm.

2) label: enemy_superweapon_detected
   Sentence: "Enemy superweapon detected."
   Delivery: controlled alarm. Do NOT say "Scud".

3) label: enemy_nuclear_missile_in_the_air
   Sentence: "Enemy nuclear missile in the air."
   Delivery: alarm, still not a shout.

4) label: enemy_particle_cannon_firing
   Sentence: "Enemy particle cannon firing."
   Delivery: alarm.

5) label: enemy_superweapon_launched
   Sentence: "Enemy superweapon launched."
   Delivery: alarm. Do NOT say "Scud".

6) label: enemy_attack_from_behind
   Sentence: "Enemy attack from behind."
   Delivery: urgent.

7) label: enemy_jamming_our_radar
   Sentence: "Enemy jamming our radar."
   Delivery: warning, technical.

8) label: nuclear_missile_ready
   Sentence: "Nuclear missile ready."
   Delivery: reward. A small lift.

9) label: particle_cannon_ready
   Sentence: "Particle cannon ready."
   Delivery: reward.
```

When the zip of MP4s lands, send it here. Ask for Batch 04 next.

---

## What to paste into Flow for Batch 04 (9 video clips)

Same announcer woman. **MP4 only — no WAV.** Copy everything inside the box.

```
BATCH 04 — Ukraine Mod announcer (9 video clips)

Output: nine separate short VIDEO clips (MP4), same format as before.
Do NOT produce WAV, MP3, or audio-only files. Video with a clear spoken audio track is required.

Rules for every clip:
- English with a Ukrainian accent. Not American, not British.
- Silent studio. No music, no echo, no radio crackle, no sound effects under the voice.
- SAME woman as the previous announcer clips: about forty, calm military announcer, medium-low voice, steady, slightly detached.
- She says the sentence EXACTLY ONCE, then is silent. No second reading. No extra words.
- Do not shout. Do not whisper.
- Keep speech under about 2 seconds. Short video is fine.
- Pronounce HIMARS as HIGH-marz. Do not say "Scud" unless the sentence below literally contains those letters.

Generate nine separate MP4 clips. Keep the SAME woman for all nine.
Name or label each clip so the sentence is obvious (for example Woman_announces_himars_ready.mp4).

1) label: himars_ready
   Sentence: "HIMARS ready."
   Delivery: reward. A small lift. HIGH-marz.

2) label: our_nuclear_missile_is_away
   Sentence: "Our nuclear missile is away."
   Delivery: confirmation, confident.

3) label: our_particle_cannon_has_fired
   Sentence: "Our particle cannon has fired."
   Delivery: confirmation.

4) label: our_himars_is_away
   Sentence: "Our HIMARS is away."
   Delivery: confirmation. HIGH-marz.

5) label: our_nuclear_missile_detected
   Sentence: "Our nuclear missile detected."
   Delivery: confirmation.

6) label: our_particle_cannon_detected
   Sentence: "Our particle cannon detected."
   Delivery: confirmation.

7) label: our_himars_is_online
   Sentence: "Our HIMARS is online."
   Delivery: confirmation. HIGH-marz.

8) label: ally_launched_nuclear_missile
   Sentence: "Ally launched nuclear missile."
   Delivery: report, not an alarm.

9) label: ally_particle_cannon_fired
   Sentence: "Ally particle cannon fired."
   Delivery: report.
```

When the zip of MP4s lands, send it here. Ask for Batch 05 next.

---

## What to paste into Flow for Batch 05 (9 video clips)

Same announcer woman. **MP4 only — no WAV.** After this, one announcer line remains (Batch 06), then unit voices.

```
BATCH 05 — Ukraine Mod announcer (9 video clips)

Output: nine separate short VIDEO clips (MP4), same format as before.
Do NOT produce WAV, MP3, or audio-only files. Video with a clear spoken audio track is required.

Rules for every clip:
- English with a Ukrainian accent. Not American, not British.
- Silent studio. No music, no echo, no radio crackle, no sound effects under the voice.
- SAME woman as the previous announcer clips: about forty, calm military announcer, medium-low voice, steady, slightly detached.
- She says the sentence EXACTLY ONCE, then is silent. No second reading. No extra words.
- Do not shout. Do not whisper.
- Keep speech under about 2 seconds. Short video is fine.
- Do not say "Scud" unless the sentence below literally contains those letters.

Generate nine separate MP4 clips. Keep the SAME woman for all nine.
Name or label each clip so the sentence is obvious (for example Woman_announces_ally_superweapon_launched.mp4).

1) label: ally_superweapon_launched
   Sentence: "Ally superweapon launched."
   Delivery: report. Do NOT say "Scud". An ally may not be Ukraine.

2) label: ally_nuclear_missile_detected
   Sentence: "Ally nuclear missile detected."
   Delivery: report.

3) label: ally_particle_cannon_detected
   Sentence: "Ally particle cannon detected."
   Delivery: report.

4) label: ally_scud_storm_detected
   Sentence: "Ally scud storm detected."
   Delivery: report. This one DOES say "scud storm" — the ally may be GLA.

5) label: enemy_infiltrator_detected
   Sentence: "Enemy infiltrator detected."
   Delivery: warning.

6) label: enemy_sniper_detected
   Sentence: "Enemy sniper detected."
   Delivery: warning.

7) label: enemy_commando_detected
   Sentence: "Enemy commando detected."
   Delivery: warning.

8) label: our_agent_is_compromised
   Sentence: "Our agent is compromised."
   Delivery: bad news, flat.

9) label: our_sniper_is_compromised
   Sentence: "Our sniper is compromised."
   Delivery: flat.
```

When the zip of MP4s lands, send it here. Ask for Batch 06 next.

---

## What to paste into Flow for Batch 06 (1 video clip)

Last announcer line. Same woman. **MP4 only.** After this, EVA is complete; Batch 07 starts unit voices (RIFLE).

```
BATCH 06 — Ukraine Mod announcer (1 video clip)

Output: one short VIDEO clip (MP4), same format as before.
Do NOT produce WAV, MP3, or audio-only files. Video with a clear spoken audio track is required.

Rules:
- English with a Ukrainian accent. Not American, not British.
- Silent studio. No music, no echo, no radio crackle, no sound effects under the voice.
- SAME woman as the previous announcer clips: about forty, calm military announcer, medium-low voice, steady, slightly detached.
- She says the sentence EXACTLY ONCE, then is silent. No second reading. No extra words.
- Do not shout. Do not whisper.
- Keep speech under about 2 seconds. Short video is fine.

Generate one MP4 clip.
Name or label: Woman_announces_our_commando_is_compromised.mp4

1) label: our_commando_is_compromised
   Sentence: "Our commando is compromised."
   Delivery: flat.
```

When the zip lands, send it here. Ask for Batch 07 next.

---

## What to paste into Flow for Batch 07 (9 video clips)

**New cast: RIFLE** — not the announcer woman. Young male infantry on a radio. **MP4 only.**

```
BATCH 07 — Ukraine Mod unit voice RIFLE (9 video clips)

Output: nine separate short VIDEO clips (MP4), same format as the announcer batches.
Do NOT produce WAV, MP3, or audio-only files. Video with a clear spoken audio track is required.

Cast (use this SAME man for all nine — do not reuse the announcer woman):
- Young man, early twenties. Light voice, eager, medium-fast.
- A rifleman answering orders on a radio. Not a tanker, not a pilot, not an announcer.

Rules for every clip:
- English with a Ukrainian accent. Not American, not British.
- Silent studio. No music, no echo, no radio crackle, no sound effects under the voice.
- He says the sentence EXACTLY ONCE, then is silent. No second reading. No extra words.
- Do not shout into distortion. Do not whisper.
- Keep speech under about 1.5 seconds. Short video is fine.
- Pronounce Strilets as strih-LETS.

Generate nine separate MP4 clips. Keep the SAME young man for all nine.
Name or label each clip so the sentence is obvious (for example Man_says_yes_command.mp4).

1) label: yes_command
   Sentence: "Yes, command?"
   Delivery: relaxed, half a beat of confidence. First bark a player hears.

2) label: strilets_here_command
   Sentence: "Strilets here, command."
   Delivery: select. strih-LETS.

3) label: moving_out_now
   Sentence: "Moving out now."
   Delivery: acknowledging an order.

4) label: on_the_move
   Sentence: "On the move."
   Delivery: acknowledging.

5) label: going_to_position
   Sentence: "Going to position."
   Delivery: acknowledging.

6) label: opening_fire
   Sentence: "Opening fire!"
   Delivery: committed. Not a scream.

7) label: attacking_target
   Sentence: "Attacking target."
   Delivery: committed.

8) label: strilets_ready_for_duty
   Sentence: "Strilets ready for duty."
   Delivery: just finished training. Slightly raw. strih-LETS.

9) label: we_take_them_alive
   Sentence: "We take them alive."
   Delivery: firm, not excited.
```

When the zip lands, send it here. Ask for Batch 08 next.

---

## What to paste into Flow for Batch 08 (5 video clips)

**Same RIFLE cast as Batch 07.** Last five rifleman lines. **MP4 only.**

```
BATCH 08 — Ukraine Mod unit voice RIFLE (5 video clips)

Output: five separate short VIDEO clips (MP4), same format as before.
Do NOT produce WAV, MP3, or audio-only files. Video with a clear spoken audio track is required.

Cast (SAME young man as Batch 07 — do not switch voices):
- Young man, early twenties. Light voice, eager, medium-fast.
- A rifleman answering orders on a radio.

Rules for every clip:
- English with a Ukrainian accent. Not American, not British.
- Silent studio. No music, no echo, no radio crackle, no sound effects under the voice.
- He says the sentence EXACTLY ONCE, then is silent. No second reading. No extra words.
- Do not shout into distortion. Do not whisper.
- Keep speech under about 1.5 seconds. Short video is fine.

Generate five separate MP4 clips. Keep the SAME young man for all five.
Name or label each clip so the sentence is obvious.

1) label: taking_the_building
   Sentence: "Taking the building."
   Delivery: acknowledging.

2) label: we_must_fall_back
   Sentence: "We must fall back!"
   Delivery: afraid, still intelligible.

3) label: capturing_the_building
   Sentence: "Capturing the building."
   Delivery: working, concentrated.

4) label: flag_going_up
   Sentence: "Flag going up!"
   Delivery: a small lift. The capture succeeded.

5) label: trap_is_set
   Sentence: "Trap is set."
   Delivery: flat, quiet, satisfied.
```

When the zip lands, send it here. Ask for Batch 09 next.

---

## What to paste into Flow for Batch 09 (3 video clips)

**New cast: VOL** — different young man from RIFLE. Not the announcer. **MP4 only.** Builder is Batch 10 (kept separate so Flow does not mix voices).

```
BATCH 09 — Ukraine Mod unit voice VOL (3 video clips)

Output: three separate short VIDEO clips (MP4), same format as before.
Do NOT produce WAV, MP3, or audio-only files. Video with a clear spoken audio track is required.

Cast (SAME man for all three — NOT the rifleman from Batches 07-08, NOT the announcer woman):
- Young man, a little older / rougher than the rifleman. Volunteer / Dobrobat infantry.
- English with a Ukrainian accent.

Rules for every clip:
- Silent studio. No music, no echo, no radio crackle, no sound effects under the voice.
- He says the sentence EXACTLY ONCE, then is silent. No second reading. No extra words.
- Do not shout. Do not whisper.
- Keep speech under about 1.5 seconds. Short video is fine.
- Pronounce Dobrobat as DOH-bro-baht.

Generate three separate MP4 clips. Keep the SAME man for all three.
Name or label each clip so the sentence is obvious.

1) label: volunteer_here
   Sentence: "Volunteer here."
   Delivery: select. Short.

2) label: dobrobat_ready
   Sentence: "Dobrobat ready."
   Delivery: select. DOH-bro-baht.

3) label: volunteer_ready_for_duty
   Sentence: "Volunteer ready for duty."
   Delivery: just built. Slightly raw.
```

When the zip lands, send it here. Ask for Batch 10 next.

---

## What to paste into Flow for Batch 10 (9 video clips)

**New cast: BUILD** — foreman, late thirties. Not RIFLE, not VOL, not the announcer. **MP4 only.**

```
BATCH 10 — Ukraine Mod unit voice BUILD (9 video clips)

Output: nine separate short VIDEO clips (MP4), same format as before.
Do NOT produce WAV, MP3, or audio-only files. Video with a clear spoken audio track is required.

Cast (SAME man for all nine — a builder, not a soldier):
- Man, late thirties. Practical, unhurried. A construction foreman on a radio.
- English with a Ukrainian accent.
- NOT the rifleman, NOT the volunteer, NOT the announcer woman.

Rules for every clip:
- Silent studio. No music, no echo, no radio crackle, no sound effects under the voice.
- He says the sentence EXACTLY ONCE, then is silent. No second reading. No extra words.
- Do not shout. Do not whisper.
- Keep speech under about 1.5 seconds. Short video is fine.

Generate nine separate MP4 clips. Keep the SAME man for all nine.
Name or label each clip so the sentence is obvious.

1) label: builder_here
   Sentence: "Builder here."
   Delivery: select.

2) label: ready_to_work
   Sentence: "Ready to work."
   Delivery: select.

3) label: going_to_site
   Sentence: "Going to site."
   Delivery: move.

4) label: moving
   Sentence: "Moving."
   Delivery: move.

5) label: quick_march
   Sentence: "Quick march!"
   Delivery: a bit quicker — he has been upgraded.

6) label: we_must_run
   Sentence: "We must run!"
   Delivery: afraid.

7) label: building_complete
   Sentence: "Building complete."
   Delivery: satisfied, short.

8) label: cannot_build_there
   Sentence: "Cannot build there."
   Delivery: flat refusal. Not angry.

9) label: clearing_mines
   Sentence: "Clearing mines."
   Delivery: working.
```

When the zip lands, send it here. Ask for Batch 11 (BUILD leftover, 6 clips) next.
