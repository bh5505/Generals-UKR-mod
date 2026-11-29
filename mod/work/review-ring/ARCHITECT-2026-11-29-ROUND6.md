# ARCHITECT — ROUND 6: does it feel like a faction worth picking?

**Author:** Chief Architect. **Date:** 2026-11-29. **Round:** 6.
**Frame (given):** almost exclusively **Network LAN on Twilight Flame**, friends on USA / China / GLA.
The test is not "is it correct" — it is **"when my friend sees me pick Ukraine, do they want a turn."**
**Method:** static audit of the ship tree (`mod\uk\`) + engine source at `%TEMP%\opencode\ggc`
(GeneralsMD). **No game launched** — qa-lead owns the lease. Every runtime-dependent claim below is
either proved from source or labelled as a question.

**Everything here is read, not remembered.** Faction read through `tools\IniSource.ps1` —
`Resolve-FactionIni` / `Read-FactionIni`, 71 + 2 `Ukr-NNN_*.ini` files, 98 `Object` blocks,
16 `ObjectReskin` blocks.

---

## 0. HEADLINE

**The faction has a genuinely great pitch, a genuinely great wow moment, and a signature superweapon
that drops a GLA toxin field on your own army.**

Three findings, in the order they would cost the user a LAN game:

**1. The HIMARS salvo — the thing the brief calls already shipped and not up for debate — is a GLA
SCUD Storm with a GLA poison field, in GLA green, with a GLA icon.** Not a reskin *tell*. The actual
GLA mechanic, delivered under a Ukrainian name, and it **damages its owner** because the faction has
zero poison immunity. Chain, each link read verbatim:

```
Ukr-035_Ukr_HimarsBattery.ini:1207   Weapon = PRIMARY ScudStormWeapon
  ScudStormWeapon.ProjectileObject  = ScudStormMissile        (model UBScudStrm_M — retail, NOT in our overlay)
  ScudStormMissile : FireWeaponWhenDead StartsActive = Yes -> ScudStormDamageWeapon
  ScudStormDamageWeapon.FireOCL     = OCL_PoisonFieldLarge    <-- GLA toxin field, 45 s
```
```
UkraineOCL.ini:10-11   Texture = SCCScudStorm_GLA     Color = R:33 G:255 B:67 A:255   <-- GLA green
Weapon LargePoisonFieldWeapon  15 dmg / 140 radius / every 500 ms / 45 s
                               RadiusDamageAffects = ALLIES ENEMIES NEUTRALS
```
**Overrides in the ship tree: 0.** I grepped for `ScudStormMissile`, `ScudStormDamageWeapon`,
`OCL_PoisonFieldLarge`, `PoisonField*` — every link is retail.

And the owner is not exempt. `HumanArmor` (Armor.ini:48-62) has **no `POISON` entry**, so it falls to
the `ArmorTemplate` default of **1.00×** (`Armor.cpp` `clear()` sets every coefficient to 1.0f). The
field is `ALLIES ENEMIES NEUTRALS`, so **every Ukrainian infantryman standing in it takes 15 every
500 ms = 30 dps for 45 s ≈ 1,350 damage.** All 12 Ukraine infantry carry `PoisonedBehavior` and **not
one object in the faction uses `HazMatHumanArmor` / `ChemSuitHumanArmor` / `ToxinTruckArmor`** (0 hits).
**Your own superweapon is a no-go area for your own army**, and the faction's own bio sells "cheap
infantry."

**It is also audible to the whole LAN table.** The salvo carries **eight** GLA identity references
counted in §1.2 — and a GLA voice line (`sscuread`) announces it at `Type = world global everyone`,
which means **every player in the game hears a GLA voice** at the moment Ukraine fires its signature
weapon. Four of those eight tells are owned by no round-6 report, including this one's first draft.

**2. The wow moment exists and is locked behind the one general a newcomer will not pick.**
The Liutyi orbit is the best "lean forward" in the mod — and it is **Hrom-only**. Base Ukraine has
**no deep-strike power at all** (0 `SpectreGunship*` modules on `Ukr-005`). Detail in §2.

**3. Three items on the brief's "already shipped, not up for debate" list do not exist in the ship
tree.** That is Design Law / `AGENTS.md` §4 "produced is not delivered", and I have to say it plainly
because the brief's premise is wrong on them:

| claimed shipped | reality, measured |
|---|---|
| **Bohdana** | **0** references in `mod\uk\`. No object, no science consumer, no text. |
| **Tryzub** | **0** INI references. One **unreferenced** texture: `Art\Textures\ukr_ccx_tryzub.tga` (65,554 B). Art produced, wired to nothing. |
| **Foreign aid** | **0** definitions. The string appears in exactly **4 comment lines** in `UkraineCommandSet.ini` / `UkraineScience.ini`. No `Science`, no `Upgrade`, no `SpecialPower`. |

I am **not** re-litigating D1/D2/D3, and I am **not** proposing to add Bohdana (16-object cap). I am
correcting the premise: **the pitch in §1 cannot be built on Bohdana, because Bohdana is not in the
game.**

---

## 1. THE ONE-SENTENCE PITCH

> **Ukraine does not out-fight you — it out-sees you, and then something lands on you from further
> away than you can answer.**

Why this and not something else:

- **It is not USA.** USA's fantasy is *owning the air*. Ukraine's is *never needing to be in the air* —
  the Leleka (`450cr`, `VisionRange 250`, `DynamicShroudClearingRangeUpdate`, innate stealth
  `StealthDelay = 0`) is the best scout-per-credit in the game and it is the faction's real opening move.
- **It is not GLA.** GLA's fantasy is *more bodies than you have bullets*. Ukraine's is *fewer bodies,
  but every one of them knows where you are.*
- **It is not "cheap infantry + drones", which is the obvious wrong pitch.** That is the GLA pitch with
  a flag on it, and it is why the faction currently reads as GLA-with-Ukrainian-words.

**The honest caveat, and it is the finding:** that sentence is **true for Hrom and for nobody else
today.** For base Ukraine the second clause has no verb — there is no strike. See §2.

### 1.1 Is there any spine under the pitch, in numbers?

Yes, and it is real — which is why the pitch is worth fixing rather than abandoning:

| The pitch's clause | Delivered by | Cost / gate | Verdict |
|---|---|---|---|
| **"out-sees you"** | `Ukr_SpyDrone` (Leleka) 450cr, `VisionRange 250`, innate stealth | `SCIENCE_UkrRecon` (rank 1, 1 pt) | **real, for all four templates** |
| | `Ukr_SuperweaponIDCheck` `RadiusCursorRadius 300`, 60 s reload | `SCIENCE_UkrRecon` | real — best-value power in the tree |
| **"something lands"** | `Ukr_Liutyi` orbit: **260 dmg @ 40 radius, every 400 ms, 25 s orbit, range 2222** | module on 3 of 4 CCs, **button only on Hrom** | **half-built** |
| | `Ukr_GAVehicleHimarsTruck` `SCUDLauncherGunExplosive` 300 @ 50, range 200-350 | 1200cr, `Upgrade_UkrHimarsDelivery` 600 s | real but `180 HP`, **no `ArmorSet`** |
| **"cheap infantry hold the line"** | Strilets 150cr/5 s/**120 HP** | Barracks | real — and **directly contradicted by the poison field in §0** |

**So: the recon half of the pitch is fully delivered and is the faction's strongest idea. The strike
half is delivered to one general.** That is a one-file fix, not a design problem — see §2.

### 1.2 Addendum (added after the audio-lead's round-6 report landed): **eight tells, four unowned**

Cross-referencing `AUDIO-LEAD-20261129-ROUND6.md` against my own §0.1 chain, I found that the HIMARS
salvo carries **eight distinct GLA identity references**, and **four of them appear in no round-6
report** — not mine (I covered the mechanic and the decal), not gameplay's (no mention of `Poison`,
`FireOCL`, or the decal), not art-director's (no mention of `decal`, `green`, or `SCCScudStorm`), and
**not audio-lead's**, whose census (`sscuread`, `vtomweaa`, `InitiateSound`, "global everyone": **0 hits
each**) checked *unit voices and EVA lines*, not **world SFX routed through a shared GLA sample**.

| # | tell | VIA | owned by |
|---|---|---|---|
| 1 | `ScudStormWeapon` (GLA weapon) | `Ukr-035:1207` | me — §0 |
| 2 | `ScudStormMissile` → model `UBScudStrm_M`, **not in our overlay** | `Weapon.ini:1587` | me — §0 |
| 3 | `OCL_PoisonFieldLarge` (GLA toxin, 45 s, `ALLIES`) | `ScudStormDamageWeapon.FireOCL` | me — §0 |
| 4 | decal `SCCScudStorm_GLA`, `R:33 G:255 B:67` (GLA green) | `UkraineOCL.ini:10-11` | me — §0 |
| **5** | **`InitiateSound = ScudStormInitiated` → sample `sscuread` — a GLA voice, `Type = world global everyone`, so the whole table hears it** | `UkraineSpecialPower.ini:7` | **NOBODY** |
| **6** | **`FireSound = ScudStormLaunch` → sample `vtomweaa` — the same sample retail's `TomahawkWeapon` uses** | via `ScudStormWeapon` | **NOBODY** |
| **7** | **`ProjectileDetonationFX = ScudStormMissileDetonation` (GLA impact FX)** | via `ScudStormWeapon` | **NOBODY** |
| **8** | **`SoundAmbient = ToxicPoolAmbientLoop` → samples `gtoxlo2a/b/c/d` — a toxic gurgle loop that plays for the full 45 s of the field** | `PoisonFieldLarge` | **NOBODY** |

**Overrides for 5–8 in the ship tree: 0.** Verified by grepping `mod\uk\` for
`ScudStormInitiated`, `ScudStormLaunch`, `ScudStormMissileDetonation` as `AudioEvent`/`FXList`
definitions — none exist.

**Why this matters more than the visual tells, not less.** Tell 5 is `Type = world global everyone`:
it is **audible to every player in the LAN game**, at high priority, with **no distance falloff**. So the
one moment Ukraine is supposed to feel like a peer power, every human at the table hears a **GLA
voice line** announce it. You cannot unhear that, and a friend who has played GLA for twenty years will
name it out loud before the missiles land.

**This is the cheapest win in the whole report.** All four are pure INI repointing inside existing
objects (no new asset, no new slot, no art):
- **5** — repoint `Ukr_SuperweaponHimars.InitiateSound` to an existing Ukrainian EVA clip, or to
  `NoSound` (**and audio-lead's own rule applies: *silence is a choice, wrong audio is a wound***).
- **7** — repoint `ProjectileDetonationFX` to a non-toxic explosion FX.
- **8** — dropping `FireOCL` (my §4 #1 fix) **deletes tell 8 outright**, because the field object that
  owns the toxic loop stops existing. One fix, two tells.

**Owner: audio-lead (5, 6) + integrator (7, 8 — 8 falls out of the §4 #1 weapon fix).** I am amending
§6 accordingly. I am recording this as an **architectural cross-check finding**: it existed only in the
seam between three specialists' lanes, which is exactly what this role is for.

---

## 2. THE "WOW MOMENT"

**It exists. It is the Liutyi orbit. It is currently a Hrom-exclusive, and that is the single
cheapest head-turn in the project to fix.**

### 2.1 Name it

`Ukr_Liutyi` — the deep-strike drone, fired from the Command Center, `SPECIAL_SPECTRE_GUNSHIP`.
It arrives, orbits for **25 s** at radius 250, and puts a **260-damage, 40-radius** warhead into
whatever you point at **every 400 ms** — 62 shells — from `AttackRange 2222`. Model `UKRC3LIUTYI`.
It is the one thing in this faction that makes a USA player look up.

**Why it is memorable rather than merely strong** — and this is the number that matters:

| | Liutyi (ours) | Spectre Gunship (retail USA) |
|---|---|---|
| warhead | **260 dmg @ 40 radius** | 80 dmg @ 25 radius |
| fire interval | 400 ms | 300 ms |
| orbit | **25 s** | 15 s |
| shots per orbit | **62** | 50 |
| damage per orbit | **≈ 16,100 (core)** | ≈ 4,000 |
| HP / armour | 600 / `TankArmor` | 600 / `SpectreGunshipArmor` |

**Ours is roughly 4× the damage of the USA superweapon it is cloned from, and it has a *worse* armour
table** (`TankArmor` gives `JET_MISSILES` 100% — no reduction; `SpectreGunshipArmor` gives 25%). That
is a good trade: overwhelming offence, fragile while it works, 25 seconds to do it. **That is a
lean-forward moment with a real risk attached.** Do not touch those numbers.

### 2.2 The problem, exactly

| template | `SpectreGunshipDeploymentUpdate` module | CC button (`Ukr_Command_SpectreGunship`) | powers-bar button |
|---|---|---|---|
| **base Ukraine** (`Ukr-005`) | **0** | 0 | 0 |
| Zelenskyy (`Ukr-007`) | 1 | **0** | **0** |
| **Hrom** (`Ukr-009`) | 1 | **1** (slot 7) | **1** (slot 6) |
| Melnyk (`Ukr-011`) | 1 | **0** (slot 7 is SpySat) | **0** (slot 3 is SpySat) |

Read it plainly: **Zelenskyy and Melnyk have the module compiled into their Command Center and no
button anywhere that reaches it** — not on the building, not on the powers bar. They are carrying dead
weight; the ability is unreachable. Base Ukraine does not have it at all.

And the default faction's own bio (CSF `TOOLTIP:UkrBioUkraine`) says:

> *"…cheap infantry, borrowed armour, drones and **long-range strikes**. …strongest in air defence and
> **strike depth**."*

**The first template a friend picks advertises strike depth and has zero strike powers.** That is the
worst kind of defect: not a bug, a broken promise, printed on the faction-select screen.

### 2.3 The cheapest fix (no new object, no new art, no new slot)

**Give the button to the templates that already have the module, and give the module to the base
template.** Three lanes, all inside the 16-object cap because nothing new is created:

1. **L3 (integrator) — `Ukr_Zel_GLACommandCenterCommandSet` and `Ukr_Melnik_GLACommandCenterCommandSet`:**
   add `Ukr_Command_SpectreGunship` to a free slot. Melnyk's slot 7 is Spy Satellite; move that to a
   shortcut-only button (he already has `Ukr_Command_SpySatelliteScanFromShortcut` at powers-bar slot 3)
   and free the panel slot.
2. **L1 (integrator) — `Ukr-005_Ukr_GLACommandCenter.ini`:** copy `ModuleTag_40` verbatim from `Ukr-009`
   (`SpectreGunshipDeploymentUpdate`, `GunshipTemplateName = Ukr_Liutyi`). It is 5 lines.
3. **L3 — `SpecialPowerShortcutUkraine`:** add `Ukr_Command_SpectreGunshipFromShortcut`, exactly as
   `Hrom_SpecialPowerShortcutUkraine` already does at slot 6. **Verified safe:**
   `ControlBar::populateSpecialPowerShortcut` (`ControlBar.cpp:3369-3394`) *hides* a shortcut button
   whose power the player does not own or whose `RequiredScience` is missing — it cannot throw and
   cannot show a dead button. So wiring it for all four templates is safe even before the science is bought.

**If the user wants generals to stay different — the right split is not "who gets the strike", it is
"whose strike is better."** Give everyone the power; let **Hrom** keep `DroneSwarm` + `Bober`, let
**Melnyk** keep the cheaper militia, let **Zelenskyy** keep Patriot + the repair ladder. A signature
power that three quarters of the roster cannot reach is not differentiation, it is a bug with a
rationale attached.

---

## 3. DOES THE ROSTER HAVE A SPINE?

### 3.1 The first five minutes — traced, with the numbers that decide it

Starting cash on default LAN settings is **10,000** (`GameData.ini:440`; `multiplayer.ini` marks it
`Default = Yes`) — not 200cr. So the first five minutes are bought with the bank, and the question is
**"is the menu legible?"**, not "can I afford it".

Worker panel, `Ukr_GLAWorkerCommandSet`, 14/14 slots:

| # | button | cost/time | note |
|---|---|---|---|
| 1 | Supply Stash | 1500 / 10 s | economy, retail parity |
| 2 | Minefield | 200 / 6 s | **requires Barracks** — not the free opener it looks like |
| 3 | Barracks | 500 / 10 s | |
| 4 | Palace | 2500 / 45 s | needs Arms Dealer |
| 5 | Igla Post | 900 / 15 s | |
| 6 | Volunteer Centre | 2500 / 30 s | needs Palace |
| 7 | Pidpillia (tunnel) | 800 / 15 s | needs Barracks |
| 8 | Dragon's Teeth | 150 / 5 s | **requires Barracks** |
| 9 | Arms Plant | 2500 / 15 s | needs Supply Stash only |
| 10 | Command Post | 2000 / 45 s | |
| 11 | Aerodrome | 1000 / 30 s | |
| 12 | Patriot Battery | 900 / 25 s | |
| 14 | Disarm Mines | — | |

**Verdict: the opening IS obvious, and it is good.** 10,000cr buys Stash + Arms Plant + Barracks +
Palace (6,500) inside 80 s of build time and leaves change. The decision at t≈10 s — *economy, or
barracks-and-armour* — is a real one. **The problem is not legibility, it is that the menu is
identical on all four templates**, so the first two minutes teach the player nothing about their general.

### 3.2 Core army, and the trap choices

**What a new player will actually end up with** (Arms Plant slot order): T-72 (600/7 s) as volume,
Shilka (700/6 s) as the only thing that can touch aircraft, Pickup (500/10 s) as transport, then T-64
(900/10 s) or the "Leopard 2A4" (900/10 s) as the tank.

**Trap #1 — the T-64 is a strictly worse Leopard 2A4 at an identical price, and it also costs a
science point.** This is the worst single decision in the roster and it is uncomfortable:

| | `Ukr_GALightTank` (T-64) | `Ukr_AmericaTankAbrams` (Leopard 2A4) |
|---|---|---|
| cost / time | **900 / 10 s** | **900 / 10 s** |
| HP | 450 | **480** |
| gun | `CrusaderTankGun` 60 dmg | `CrusaderTankGun` 60 dmg — **identical** |
| `ArmorSet` absent | **0 in the file** | `TankArmor` |
| gate | **`Science = SCIENCE_UkrMotorPool`** (1 purchase point) | **none** (`Prerequisites` block is empty) |

Same price, same build time, same gun; the Leopard has **+30 HP and the armour table**, and the T-64
**requires a paid science point the Leopard does not.** The Ukrainian T-64 is a straight downgrade of
a foreign tank that sits in the next slot. A friend will notice this in one game and will say the word
"reskin."

The `ArmorSet` absence is not cosmetic — mine, and independently confirmed by
`GAMEPLAY-2026-11-29-ROUND6.md`: `findArmorTemplateSet` returns null → `ActiveBody::validateArmorAndDamageFX`
never runs → `Armor::adjustDamage` is `return m_template ? … : damage` (`Armor.h:77-80`) → **1.00×
against everything**, and `m_curDamageFX` is never set, so **the tank shows no hit feedback either.**
A 450 HP "tank" that eats rifle fire at full rate and doesn't flinch.

**Trap #2 — the Pickup is `CAN_ATTACK` with no weapon and no armour.** The three
`BuildVariations` chassis it names *do exist* — correcting gameplay's headline, which said they were
missing: they are authored in `mod\work\gameplay\combat\03-chassis-and-locomotor.ini` and carry
`WeaponSet{PRIMARY Ukr_TechnicalMachineGunWeapon}` + `ArmorSet{TruckArmor}`. **They were never merged
into `mod\uk\`** (0 hits). So this is a **merge**, not new authoring — half a day of someone's work
sitting on disk, unwired, exactly the failure mode `AGENTS.md` §4 exists to prevent. Meanwhile
`Ukr_TechnicalMachineGunWeapon` (*12 dmg / 180 ms / 150 range = 67 dps*) exists in `UkraineWeapon.ini`
and is referenced by **nothing in the ship tree**.

**Trap #3 — Kombat ATGM.** Sold at **Arms Plant slot 10 in all six command sets** (1,000cr). Its
button points at `Upgrade_GLAScorpionRocket`, a GLA upgrade. `TriggeredBy` census: its **only**
consumer in the faction is `Ukr_GATankScorpion` — the T-72. So a player buys an ATGM upgrade while
building T-64s and Leopards, and nothing happens. **A purchase with no consumer is a rule violation**
("every purchasable thing needs a real consumer").

**Trap #4 — `CommandSet` slot 3 is written twice in all six Arms Plant sets.** The Leleka is silently
erased:

```
UkraineCommandSet.ini:147   3 = Ukr_Command_ConstructUkrSpyDrone
UkraineCommandSet.ini:161   3 = Ukr_Command_ConstructInflatableHimars   <-- wins
```
`CommandSet::parseCommandButton` (`ControlBar.cpp:809-835`) does `buttonArray[buttonIndex] = commandButton;`
with **no duplicate assert** — last write wins, silently. So **the comment on line 147 ("Leleka also
builds here — the Aerodrome does not fit every map") is false**: the Arms Plant does not sell the
drone. On a map with no room for an Aerodrome (`1000cr / footprint`), **the faction's best scout is
unpurchasable.** Six sets, six one-line fixes. This is also hiding a second omission in the base set:
the T-64 (`Ukr_Command_ConstructUkrLightTank`, slot 12) is in the *base* Ukraine set only — Zelenskyy
and Hrom sets have **no slot 12 at all** (see §3.3).

**Trap #5 — `Ukr_Command_UpgradeSalvage` is a defined upgrade with a defined button and no home.**
`Upgrade_UkrSalvage` (800cr/30 s) exists; `Ukr_Command_UpgradeSalvage` exists; the Black Market slot
that would sell it is **commented out** (`UkraineCommandSet.ini:696`). So `SCIENCE_UkrSalvage`'s only
real consumer is the Trophy Team object gate, and the 800cr upgrade is unreachable. Either home the
button or delete the upgrade — one is dead content and the other is a live purchase.

### 3.3 Are the three generals differentiated? — Blunt answer: **two are, one is not.**

| | base Ukraine | **Zelenskyy** | **Hrom** | **Melnyk** |
|---|---|---|---|---|
| unique building | — | **Patriot Battery** 900/25 s | — | — |
| unique unit | — | KShM 800/15 s | **Bober** 600/5 s, 700 dmg | Dobrobat 220/4 s, 160 HP |
| CC panel differs | — | same 6 buttons as base | **DroneSwarm + Liutyi** | Spy Satellite only |
| own rank-3 science set | — | **yes** (Sustainment vs EmergencyRepair) | no | no |
| powers-bar count | 6 | 6 | **7** | 7 |
| barracks set | — | shares base | shares base | **byte-identical to base** |

- **Hrom is a real army** and it is the loudest: Drone Swarm (4/6/8 FPV at once), Liutyi, and a
  700-damage suicide drone. **A friend trying one Ukraine general should be handed Hrom.**
- **Zelenskyy is a real army** on three axes: the only scalable AA (Patriot), a unique transport
  (KShM), and his own science set where Sustainment replaces the neutral repair ladder. His problem is
  §2 — he owns the Liutyi module and can never press it.
- **Melnyk is the base army with a better militia.** I computed the set comparison rather than eyeballing
  it: `Ukr_Melnik_GLABarracksCommandSet` and `Ukr_GLABarracksCommandSet` are **identical, all 14 slots**.
  His "unique building" `Ukr_Melnik_GLABarracks` is **500cr / 10 s, the same numbers as the generic one**,
  with the same `DisplayName` (`OBJECT:UkrKazarma`) and the same `HoleName`. **A friend cannot see
  Melnyk at all except on the picker card.**

And the named-adds run in the opposite direction from the label: `Ukr_GLAArmsDealer` is
`Side = Ukraine`, so it is what Zelenskyy and Hrom actually build — their exclusive variants sit at a
*higher* worker slot, cost the same 2,500cr, and are reachable only by a player who reads the tooltips.
**`Ukr_Zel_GLAArmsDealer` and `Ukr_Hrom_GLAArmsDealer` are 875-line near-duplicates of the generic one**
(75 differing lines, and I checked: the differences are model names `UKRA1ARM*` → `UKRA2ARM*` and the
side tag). They exist to be different and are not.

### 3.4 Strict dominance, all of it

| worse | better | margin |
|---|---|---|
| T-64 900/10 s/450 HP/no armour | Leopard 900/10 s/480 HP/`TankArmor` | +30 HP + armour table, **and T-64 costs a science point** |
| Pickup 500cr, no gun, no armour | Pickup 500cr with chassis merged | 67 dps and `TruckArmor` for free |
| MiG 1200/10 s, 17 dps | F-16 2400/120 s + 500cr/600 s, 46 dps | F-16 wins on paper but **12× the build time**; not dominance, but the gate is theatre |
| EmergencyRepair ladder | Sustainment ladder (Zelenskyy) | identical power, different name — **not** dominance, but the differentiation is cosmetic |

---

## 4. RANK THE FIVE WEAKEST DESIGN DECISIONS

Uncomfortable, as asked. Each with what it is, why it is weak, and the cheapest fix.

### #1 — The HIMARS fires a GLA SCUD Storm with a GLA toxin field, and it kills your own infantry

**What:** `Ukr-035:1207` `Weapon = PRIMARY ScudStormWeapon` → `ScudStormMissile` → `ScudStormDamageWeapon`
→ `FireOCL = OCL_PoisonFieldLarge`. Zero overrides in the ship tree. Decal texture is
`SCCScudStorm_GLA` in `R:33 G:255 B:67` — GLA green. The missile model `UBScudStrm_M` is not even
in our overlay, so the projectile that lands is a retail GLA asset.

**Why it is weak:** it is the faction's most expensive, most advertised asset and it is the one thing
a friend will recognise instantly as "wait, that's the SCUD storm." Worse than the tell: the field
deals **15 damage every 500 ms for 45 s to `ALLIES`**, `HumanArmor` has no `POISON` entry so it lands
at **1.00×**, and the faction has **zero poison immunity**. **Your own superweapon creates a 140-radius
45-second no-go zone for your own cheap infantry** — the exact unit the faction's bio is built on.

**Cheapest fix (L1, one block, no new object):** give `Ukr_HimarsBattery` its own weapon set pointing at
a new `Ukr_HimarsSalvoWeapon` cloned from `SCUDLauncherGunExplosive` (300 @ 50, `EXPLOSION`) with
`ProjectileObject = SCUDMissile` and `FireOCL` **deleted**, then change `OCL_UkrHimarsSalvo`'s
`DeliveryDecal` to a Ukrainian MappedImage in **steel/amber, not green**. Net: one weapon block, one
OCL field, one texture. **It also fixes the "6 × 500 @ 50" number from a tournament-illegal
one-button base-delete to a real barrage.**

**Owner: integrator (L1/L2). Art for the decal: art-director. Do not let this ship as-is.**

### #2 — The wow moment is Hrom-only, and the default template's bio promises it

**What:** §2. Base Ukraine: 0 deep-strike modules. Zelenskyy and Melnyk: module present, **no button
on the building or the powers bar**. Only Hrom can press it.

**Why it is weak:** the best 25 seconds in the mod is behind the general a newcomer will not choose,
and the faction-select bio of the *default* template claims "long-range strikes… strongest in strike
depth". **A promise printed on the picker, unkept in the match, is the most expensive kind of defect** —
it is the first thing that makes someone distrust the whole mod.

**Cheapest fix:** wire the button (3 lanes, listed in §2.3). **Zero new objects, zero new art.** This is
the highest fun-per-line change available in the project right now.

**Owner: integrator (L1/L3) after I rule; text-lead to keep the bio honest either way.**

### #3 — The T-64 is a strictly worse Leopard 2A4 at the same price, needs a science, and has no armour

**What:** §3.2. 900/10 s both; 450 vs 480 HP; identical `CrusaderTankGun`; T-64 has **no `ArmorSet`**
(→ 1.00× damage from everything, and no hit FX); T-64 additionally requires `SCIENCE_UkrMotorPool`.

**Why it is weak:** the Ukrainian national tank is the faction's *worse* option, and it is the one you
pay a science point for. That inverts the entire identity premise — this is a mod about Ukraine's own
equipment. It is also the unit the "hell, it's a reskin" judgement will be made on.

**Cheapest fix (two lines, L1):**
```
Ukr-052_Ukr_GALightTank.ini  add:  ArmorSet / Conditions = None / Armor = TankArmor / DamageFX = TankDamageFX / End
                             drop: Science = SCIENCE_UkrMotorPool from Prerequisites
```
Then the T-64 is a 450 HP `TankArmor` tank at 900cr with no gate, and the Leopard at 900cr/480 HP is
a **sidegrade, not a replacement** — which is exactly what Design Law L1 asks for ("a brigade may field
M55S and Bradley; another Leopard and MaxxPro"). Heterogeneity, not hierarchy.

**Also add the missing `ArmorSet` to the other four** — `Ukr_GAVehicleQuadCannon` (`QuadCannonArmor`),
`Ukr_GAVehicleTechnical` (`TruckArmor`), `Ukr_GAVehicleHimarsTruck` (`TruckArmor`),
`Ukr_GAVehicleInflatableHimars` (`TruckArmor`).

Precisely, and I checked each rather than generalising: **two of the five are confirmed regressions
against a named retail twin** — `Ukr_GAVehicleQuadCannon` vs retail `GLAVehicleQuadCannon`
(`QuadCannonArmor`: `SMALL_ARMS` 50%, `JET_MISSILES` 30%) and `Ukr_GAVehicleHimarsTruck` vs retail
`GLAVehicleScudLauncher` (`TruckArmor`: `SMALL_ARMS` 50%). **One is inherited** — retail
`GLAVehicleTechnical` has no `ArmorSet` on the base object either; its three `BuildVariations` chassis
carry `TruckArmor`, which is the same unmerged-file problem as the gun. **Two have no retail twin at
all** — the T-64 is a new object and the inflatable decoy does not exist in retail, so for those two
the table is a *design choice I am recommending*, not a defect I am reporting.

I am not going to claim "every retail twin has the table", because that is false and this project's
standard is that a claim carries its evidence.

**Owner: integrator (L1) — it is five 4-line blocks.**

### #4 — Slot 3 is written twice in all six Arms Plant sets; the Leleka is unreachable there

**What:** §3.2 trap #4. `ControlBar.cpp:833` is last-write-wins with no assert, so
`Ukr_Command_ConstructInflatableHimars` silently replaces `Ukr_Command_ConstructUkrSpyDrone` at slot 3
in `Ukr_GLAArmsDealerCommandSet` and its five siblings.

**Why it is weak:** (a) the faction's **best scout is unpurchasable on any map without Aerodrome space**,
(b) the decoy — a *gimmick* — outranks the *core mechanic* of the faction's own pitch, and (c) the
comment on line 147 asserts the opposite of what the engine does, so the next reader will believe it.
**Six sets, six misleading comments, one silent erasure.** This is the "gate that lies" pattern in data
form.

**Cheapest fix (6 lines, L3):** move the fake HIMARS to a genuinely free slot in each set (base: 6 is
free; Zel: 5 and 6; Hrom: 12). **Then add a check** — a duplicate-slot detector in
`ValidateCommandSets.ps1` that self-tests. **A check that has never failed is not a check**
(`AGENTS.md` §5); this one would have caught a live defect on first run.

**Owner: integrator (L3) + qa-lead (gate with `-SelfTest`).**

### #5 — Melnyk is a paint job, and his "unique" building is the same building

**What:** §3.3. Barracks command set **byte-identical** to base. `Ukr_Melnik_GLABarracks` is
500cr/10 s, same `DisplayName`, same hole. No unique science set, no unique power panel, no unique
building.

**Why it is weak:** the picker sells three generals; the first ten minutes deliver two. **And the brief
explicitly traded Toxin and Stealth away to make room for Hrom and Melnyk** — so one of the two things
that purchase bought is currently invisible. That is the expensive kind of finding.

**Cheapest fix (no new object, and it fits his stated fantasy "mass mobilisation"):** give Melnyk his
own rank-3 science set — a copy of `Ukraine_SCIENCE_Ukr_CommandSetRank3` with one slot replaced by a
**Dobrobat cost/discount** science with a real `ProductionCostChangePercent` consumer. He already owns
the militia unit; this makes the militia *cheaper for him than for anyone else*, which is felt in the
first three minutes and needs zero art.

**Owner: gameplay proposes (L4), integrator writes, I approve the science shape.**

---

## 5. WHAT I RULED OUT, AND ON WHAT EVIDENCE

Recording these so the next cycle does not re-derive them.

| Claim I considered | Verdict | Evidence |
|---|---|---|
| The Technical's `BuildVariations` chassis are missing | **WRONG — they exist, unmerged** | Authored in `mod\work\gameplay\combat\03-chassis-and-locomotor.ini:85,261,428` with `Ukr_TechnicalMachineGunWeapon` + `TruckArmor`; **0** definitions in `mod\uk\`. Fix is a merge. |
| The Ukraine EVA superweapon lines are undefined | **WRONG — they are fine** | `Speech\EvaUkrainian.ini:106,151` define `DialogEvent EvaUkr_SuperweaponLaunched_Own_ScudStorm` / `…Ready…` with `.wav` filenames. The `EvaUkr_*` names in `Eva.ini` resolve as DialogEvents, not AudioEvents. |
| `TankArmor` reduces `JET_MISSILES` | **WRONG — it does not** | `Armor.ini:124-143` defines no `JET_MISSILES`, so it defaults to 1.00×. Relevant to §2: Liutyi is more fragile than retail's Spectre, deliberately. |
| The F-16's 600 s approval is a bug | **No — it is the user's design** | `UkraineUpgrade.ini:238-244` quotes the user directly ("it took like a year"). Not mine to overrule. I note only that `BuildTime 120` on top of it makes the reward arrive after a LAN game usually ends. |
| Science economy is oversubscribed | **Confirmed, not mine to rule on here** | 7 points per match (`Rank.ini`) against 20 purchasables. `GAMEPLAY-2026-11-29-ROUND6.md` §4 has the full table; I endorse it and will not duplicate. |
| Airplane `Armor`/`ArmorSet` on the MiG/F-16 | **Not a defect** | Both derive `AirplaneArmor` via the standard path; no divergence from retail. |

---

## 6. WHO MUST NOW ACT

| # | action | owner | lane | blocking? |
|---|---|---|---|---|
| 1 | HIMARS: own weapon (no `FireOCL`), own decal, non-green colour, **own `ProjectileDetonationFX`; and repoint `InitiateSound` off `ScudStormInitiated`** (§1.2 tells 5–8) | **integrator** + art-director (decal) + audio-lead (tell 5) | L1 / L8 / L9 | **yes — do not ship the SCUD storm as Ukraine's signature** |
| 2 | Wire `Ukr_Command_SpectreGunship` to Zelenskyy + Melnyk panels and the base `SpecialPowerShortcutUkraine`; add `ModuleTag_40` to `Ukr-005` | **integrator** | L1 / L3 | **yes — cheapest head-turn in the project** |
| 3 | Five missing `ArmorSet` blocks (2 confirmed regressions, 1 inherited, 2 design recommendations — see #3); drop `SCIENCE_UkrMotorPool` from the T-64 | **integrator** | L1 | yes — silent 1.00× damage on the whole tank line |
| 4 | Fix slot-3 collisions in the six Arms Plant sets; add a self-testing dup-slot gate | **integrator** + qa-lead | L3 / gates | no, but cheap |
| 5 | Melnyk rank-3 science set with a real militia-discount consumer | gameplay → integrator | L4 | no |
| 6 | Strike **Bohdana**, **Tryzub**, **foreign aid** from the player-facing feature list; either wire the `ukr_ccx_tryzub.tga` texture or delete it | **text-lead** + release | L5 / docs | yes — the brief's premise is wrong on all three |
| 7 | Merge the three Technical chassis + `Ukr_TechnicalMachineGunWeapon` into `mod\uk\` | **integrator** | L1 | no, but it is a half-day of finished work sitting idle |
| 8 | **HIMARS audio: repoint `InitiateSound` off the GLA `sscuread` sample; confirm `ScudStormLaunch` (`vtomweaa`, shared with US Tomahawk) is acceptable or replaced** — see §1.2 | **audio-lead** | L9 | no, but it is the loudest tell in the faction |

---

## 7. INVITATION TO DISAGREE

I got one thing wrong tonight and caught it myself: I initially wrote that the `EvaUkr_*` EVA
superweapon lines were undefined audio events. They are `DialogEvent`s in `Speech\EvaUkrainian.ini`
and they are fine. **I withdrew that claim before it reached anyone** — but it is recorded here because
the shape of the error is the one this project keeps repeating: I inferred from a missing `AudioEvent`
that a name was dangling, without checking the other definition file.

**Where I expect to be challenged, and what would move me:**

1. **"The HIMARS poison field is on-theme — Ukraine does use thermobaric and incendiary."**
   Then show me the Ukrainian unit immune to it, or the `DamageType` that is not `POISON`. Right now the
   field damages `ALLIES` and no Ukrainian object resists poison. **On-theme is not the issue; killing
   your own infantry is.**
2. **"Giving Liutyi to everyone erases Hrom's identity."**
   Show me one other Hrom-exclusive that is felt in ten minutes. `Bober` (600cr, best dmg-per-credit in
   the faction) already is. **Bober is Hrom's identity; Liutyi is the faction's.**
3. **"The T-64 should stay gated because the science tree needs consumers."**
   Then the gate must buy *something the Leopard cannot do*. Today it buys a worse tank. **Give it the
   `ArmorSet` first, re-measure, and if the science then has no consumer, gate the T-64 on something
   the Leopard genuinely lacks — not on being available.**
4. **"The HIMARS launch sound is fine — `vtomweaa` is just a generic missile noise."**
   Then tell me why retail's **Tomahawk** uses the same sample at **`VolumeShift = -20`** and we use it
   at **`Volume = 105`**. If it is generic, it does not need to be louder than the American one. **The
   `InitiateSound` is the harder case and I do not think it is defensible: `sscuread` is a GLA voice
   line, and `Type = world global everyone` means the whole LAN table hears it.**

A specialist who says "your ruling is wrong because X" and shows X is worth more than five who comply.
**Both the poison-field chain (§0.1) and the Leopard/T-64 table (§3.2) are reproducible from the INI
in under two minutes** — if either is wrong, I want the correction in writing and I will amend this file.

---

*Read the faction through `tools\IniSource.ps1`. Never hardcode a filename.*
