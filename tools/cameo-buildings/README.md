# Cameo-matched structure rebuild (pre-deploy)

## Problem
Purchase cameos already show Ukrainian architecture. Live `Draw` modules still
pointed at renamed GLA/USA donors, so built structures looked GLA.

## Approach
Parked `UKRBKX`/`UKRCCX` texture remaps keep the GLA silhouette — they cannot
match the cameos. Rebuild primary silhouettes with `tools/W3DStandalone.ps1`
(Primitives recipes) + atlas TGAs authored to the cameo read.

| Building | New model | Atlas |
|---|---|---|
| Barracks | `UKRBNW` | `ukr_bnw_barracks.tga` |
| Command Center | `UKRCCNW` | `ukr_bnw_cc.tga` |
| Arms Dealer | `UKRARNW` | `ukr_bnw_arms.tga` |
| Supply Stash | `UKRSUPNW` | `ukr_bnw_supply.tga` |
| Palace | `UKRPALNW` | `ukr_bnw_palace.tga` |
| Black Market | `UKRBMNW` | `ukr_bnw_market.tga` |
| Tunnel Network | `UKRTUNNW` | `ukr_bnw_tunnel.tga` |
| Igla / Stinger | `UKRIGLNW` | `ukr_bnw_igla.tga` |
| HIMARS Battery | `UKRHIMNW` | `ukr_bnw_himars.tga` |
| Patriot | `UKRPATNW` | `ukr_bnw_patriot.tga` |
| Airfield | `UKRAIRNW` | `ukr_bnw_airfield.tga` |

## Tools
- `tools/BuildCameoBuildings.py` — atlases + recipes + W3DStandalone
- `tools/RetargetCameoBuildings.py` — L1 `Model=` retarget (skips `*_A4*`/`*_A6*` fences)
- `tools/W3DStandalone.ps1` — Linux path join fix (`Join-Path`)

## Known limits
- Primitive box/prism geometry, not sculpted high-detail meshes.
- Damage/night/snow variants share the clean NW model for now.
- Construction fence modules still use donor A4/A6 art.
- In-game screenshot DoD still needs a Windows/`qa-lead` boot (`-noshellmap`).
