#!/usr/bin/env python3
"""Build cameo-matched Ukraine structure W3Ds via W3DStandalone primitives.

Cameo UI already shows Ukrainian architecture; live Draw modules still used
renamed GLA donors. This rebuilds primary silhouettes from box/prism recipes
so the placed building reads like the purchase picture.

Outputs:
  mod/uk/Art/Textures/ukr_bnw_*.tga   (atlases)
  mod/uk/Art/W3D/UKRBNW.w3d etc.
  mod/work/cameo-buildings/recipes/*.json
  preview PNGs under mod/work/cameo-buildings/previews/
    (override with UKR_CAMEO_PREV_DIR)
"""
from __future__ import annotations

import json
import math
import os
import struct
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
TEX = ROOT / "mod/uk/Art/Textures"
W3D = ROOT / "mod/uk/Art/W3D"
WORK = ROOT / "mod/work/cameo-buildings"
RECIPES = WORK / "recipes"
# Default under the repo so non-Cursor hosts do not need write access to /opt.
PREV = Path(os.environ.get("UKR_CAMEO_PREV_DIR", str(WORK / "previews")))
PWSH = "pwsh"

# Official Ukraine colours
BLUE = (0x00, 0x57, 0xB7, 255)
BLUE_DK = (0x00, 0x3D, 0x82, 255)
YELLOW = (0xFF, 0xD7, 0x00, 255)
BEIGE = (0xC8, 0xB8, 0x9A, 255)
BEIGE2 = (0xB0, 0x9E, 0x7E, 255)
BRICK = (0x8A, 0x5A, 0x45, 255)
ROOF = (0x4A, 0x4D, 0x52, 255)
ROOF2 = (0x3A, 0x3D, 0x42, 255)
CONC = (0x9A, 0x9A, 0x92, 255)
CONC2 = (0x7A, 0x7A, 0x74, 255)
SANDBAG = (0xC2, 0xB0, 0x84, 255)
SANDBAG2 = (0xA8, 0x96, 0x6C, 255)
OLIVE = (0x6E, 0x72, 0x58, 255)
OLIVE2 = (0x58, 0x5C, 0x44, 255)
METAL = (0x6A, 0x6E, 0x72, 255)
METAL2 = (0x4A, 0x4E, 0x52, 255)
WINDOW = (0x2A, 0x34, 0x3C, 255)
DARK = (0x2A, 0x2A, 0x28, 255)
WHITEWASH = (0xEC, 0xEA, 0xE2, 255)


def write_tga32(path: Path, img: Image.Image) -> None:
    """Uncompressed 32-bit TGA, bottom-up, descriptor 0x08 (matches DdsOps.WriteTga32)."""
    rgba = img.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()
    hdr = bytearray(18)
    hdr[2] = 2
    hdr[12] = w & 0xFF
    hdr[13] = (w >> 8) & 0xFF
    hdr[14] = h & 0xFF
    hdr[15] = (h >> 8) & 0xFF
    hdr[16] = 32
    hdr[17] = 0x08
    body = bytearray()
    for y in range(h - 1, -1, -1):
        for x in range(w):
            r, g, b, a = px[x, y]
            body += bytes((b, g, r, a))
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(bytes(hdr) + body)


def noise_rect(draw: ImageDraw.ImageDraw, box, c0, c1, step=4):
    x0, y0, x1, y1 = box
    for y in range(y0, y1, step):
        for x in range(x0, x1, step):
            t = ((x * 17 + y * 31) & 7) / 7.0
            c = tuple(int(c0[i] * (1 - t) + c1[i] * t) for i in range(4))
            draw.rectangle([x, y, min(x + step, x1) - 1, min(y + step, y1) - 1], fill=c)


def atlas_barracks() -> Image.Image:
    """V bands for UKRBNW (kazarmа / institutional barracks cameo)."""
    W = H = 256
    im = Image.new("RGBA", (W, H), DARK)
    d = ImageDraw.Draw(im)
    # roof 0.00-0.18
    noise_rect(d, (0, 0, W, int(0.18 * H)), ROOF, ROOF2)
    # fascia 0.18-0.22
    d.rectangle([0, int(0.18 * H), W, int(0.22 * H)], fill=BLUE)
    # upper wall 0.22-0.48
    noise_rect(d, (0, int(0.22 * H), W, int(0.48 * H)), BEIGE, BEIGE2)
    for i in range(7):
        x = 18 + i * 34
        d.rectangle([x, int(0.28 * H), x + 16, int(0.42 * H)], fill=WINDOW)
        d.rectangle([x, int(0.28 * H), x + 16, int(0.42 * H)], outline=BLUE_DK)
    # weathered brick patches
    d.rectangle([4, int(0.40 * H), 22, int(0.48 * H)], fill=BRICK)
    d.rectangle([W - 26, int(0.36 * H), W - 4, int(0.48 * H)], fill=BRICK)
    # flag stripe 0.48-0.56
    d.rectangle([0, int(0.48 * H), W, int(0.52 * H)], fill=BLUE)
    d.rectangle([0, int(0.52 * H), W, int(0.56 * H)], fill=YELLOW)
    # lower wall 0.56-0.78
    noise_rect(d, (0, int(0.56 * H), W, int(0.78 * H)), BEIGE, BEIGE2)
    for i in range(4):
        x = 30 + i * 50
        d.rectangle([x, int(0.60 * H), x + 18, int(0.74 * H)], fill=WINDOW)
        d.rectangle([x, int(0.60 * H), x + 18, int(0.74 * H)], outline=DARK)
    # door band mid
    d.rectangle([W // 2 - 14, int(0.58 * H), W // 2 + 14, int(0.78 * H)], fill=BLUE_DK)
    # sandbags 0.78-0.90
    noise_rect(d, (0, int(0.78 * H), W, int(0.90 * H)), SANDBAG, SANDBAG2)
    for y in range(int(0.78 * H), int(0.90 * H), 10):
        off = 0 if ((y // 10) % 2 == 0) else 12
        for x in range(off, W, 24):
            d.rectangle([x, y, x + 20, y + 8], outline=SANDBAG2)
    # footing 0.90-1.00
    noise_rect(d, (0, int(0.90 * H), W, H), CONC, CONC2)
    return im


def atlas_cc() -> Image.Image:
    """V bands for UKRCCNW (bunker command center cameo)."""
    W = H = 256
    im = Image.new("RGBA", (W, H), DARK)
    d = ImageDraw.Draw(im)
    noise_rect(d, (0, 0, W, int(0.12 * H)), METAL, METAL2)  # roof deck
    noise_rect(d, (0, int(0.12 * H), W, int(0.55 * H)), OLIVE, OLIVE2)  # bunker walls
    # vision slits
    for i in range(5):
        x = 20 + i * 44
        d.rectangle([x, int(0.28 * H), x + 28, int(0.34 * H)], fill=DARK)
    d.rectangle([W // 2 - 12, int(0.40 * H), W // 2 + 12, int(0.55 * H)], fill=METAL2)  # door
    noise_rect(d, (0, int(0.55 * H), W, int(0.78 * H)), SANDBAG, SANDBAG2)
    for y in range(int(0.55 * H), int(0.78 * H), 12):
        off = 0 if ((y // 12) % 2 == 0) else 14
        for x in range(off, W, 28):
            d.ellipse([x, y, x + 24, y + 10], outline=SANDBAG2)
    d.rectangle([0, int(0.78 * H), W, int(0.88 * H)], fill=BLUE)
    d.rectangle([0, int(0.88 * H), W, H], fill=YELLOW)
    return im


def atlas_industrial(name_seed: int = 0) -> Image.Image:
    """Warehouse / arms / supply style."""
    W = H = 256
    im = Image.new("RGBA", (W, H), DARK)
    d = ImageDraw.Draw(im)
    noise_rect(d, (0, 0, W, int(0.22 * H)), ROOF, ROOF2)
    noise_rect(d, (0, int(0.22 * H), W, int(0.70 * H)), CONC, CONC2)
    # bay doors
    for i in range(3):
        x = 24 + i * 72
        d.rectangle([x, int(0.32 * H), x + 52, int(0.68 * H)], fill=DARK)
        d.rectangle([x, int(0.32 * H), x + 52, int(0.68 * H)], outline=METAL)
    noise_rect(d, (0, int(0.70 * H), W, int(0.85 * H)), SANDBAG, SANDBAG2)
    d.rectangle([0, int(0.85 * H), W, int(0.92 * H)], fill=BLUE)
    d.rectangle([0, int(0.92 * H), W, H], fill=YELLOW)
    return im


def atlas_palace() -> Image.Image:
    W = H = 256
    im = Image.new("RGBA", (W, H), DARK)
    d = ImageDraw.Draw(im)
    noise_rect(d, (0, 0, W, int(0.20 * H)), ROOF, ROOF2)
    d.rectangle([0, int(0.20 * H), W, int(0.26 * H)], fill=BLUE)
    noise_rect(d, (0, int(0.26 * H), W, int(0.75 * H)), WHITEWASH, BEIGE)
    for i in range(6):
        x = 16 + i * 40
        d.rectangle([x, int(0.36 * H), x + 18, int(0.55 * H)], fill=WINDOW)
        d.rectangle([x, int(0.36 * H), x + 18, int(0.55 * H)], outline=BLUE)
    d.rectangle([0, int(0.75 * H), W, int(0.82 * H)], fill=BLUE)
    d.rectangle([0, int(0.82 * H), W, int(0.88 * H)], fill=YELLOW)
    noise_rect(d, (0, int(0.88 * H), W, H), CONC, CONC2)
    return im


def atlas_defense() -> Image.Image:
    W = H = 256
    im = Image.new("RGBA", (W, H), DARK)
    d = ImageDraw.Draw(im)
    noise_rect(d, (0, 0, W, int(0.35 * H)), OLIVE, OLIVE2)
    noise_rect(d, (0, int(0.35 * H), W, int(0.70 * H)), METAL, METAL2)
    noise_rect(d, (0, int(0.70 * H), W, int(0.88 * H)), SANDBAG, SANDBAG2)
    d.rectangle([0, int(0.88 * H), W, int(0.94 * H)], fill=BLUE)
    d.rectangle([0, int(0.94 * H), W, H], fill=YELLOW)
    return im


def atlas_himars() -> Image.Image:
    W = H = 256
    im = Image.new("RGBA", (W, H), DARK)
    d = ImageDraw.Draw(im)
    noise_rect(d, (0, 0, W, int(0.25 * H)), OLIVE, OLIVE2)  # cab/pod
    noise_rect(d, (0, int(0.25 * H), W, int(0.55 * H)), METAL, METAL2)  # launcher
    # tube grid
    for i in range(6):
        for j in range(2):
            x = 40 + i * 28
            y = int(0.30 * H) + j * 28
            d.rectangle([x, y, x + 18, y + 18], outline=DARK, fill=METAL2)
    noise_rect(d, (0, int(0.55 * H), W, int(0.80 * H)), CONC, CONC2)  # pad
    noise_rect(d, (0, int(0.80 * H), W, H), SANDBAG, SANDBAG2)
    return im


def recipe_barracks() -> dict:
    # Footprint ~ UKRBARRACKSBODY (~74 x 87 x 24)
    return {
        "Texture": "ukr_bnw_barracks.tga",
        "Parts": [
            # plinth
            {"type": "box", "mesh": "PLINTH", "w": 76, "d": 88, "z0": 0, "z1": 1.5, "cx": 0, "cy": 0,
             "vTop": 0.90, "vBottom": 1.0, "capTop": True, "capBottom": True},
            # main block lower
            {"type": "box", "mesh": "BODY", "w": 72, "d": 84, "z0": 1.5, "z1": 13, "cx": 0, "cy": 0,
             "vTop": 0.56, "vBottom": 0.78, "capTop": False, "capBottom": False},
            # flag stripe belt (thin box around mid)
            {"type": "box", "mesh": "STRIPE", "w": 72.4, "d": 84.4, "z0": 11.5, "z1": 13.2, "cx": 0, "cy": 0,
             "vTop": 0.48, "vBottom": 0.56, "capTop": False, "capBottom": False},
            # upper storey
            {"type": "box", "mesh": "UPPER", "w": 72, "d": 84, "z0": 13.2, "z1": 24, "cx": 0, "cy": 0,
             "vTop": 0.22, "vBottom": 0.48, "capTop": False, "capBottom": False},
            # hip roof slab
            {"type": "box", "mesh": "ROOF", "w": 76, "d": 88, "z0": 24, "z1": 27.5, "cx": 0, "cy": 0,
             "vTop": 0.0, "vBottom": 0.18, "capTop": True, "capBottom": False},
            # porch
            {"type": "box", "mesh": "PORCH", "w": 18, "d": 10, "z0": 1.5, "z1": 10, "cx": 0, "cy": 47,
             "vTop": 0.56, "vBottom": 0.78, "capTop": True, "capBottom": False},
            {"type": "box", "mesh": "PORCHRF", "w": 20, "d": 12, "z0": 10, "z1": 11.2, "cx": 0, "cy": 47,
             "vTop": 0.0, "vBottom": 0.18, "capTop": True, "capBottom": False},
            # porch pillars
            {"type": "box", "mesh": "PILLAR1", "w": 1.6, "d": 1.6, "z0": 1.5, "z1": 10, "cx": -7, "cy": 43,
             "vTop": 0.18, "vBottom": 0.22, "capTop": False, "capBottom": False},
            {"type": "box", "mesh": "PILLAR2", "w": 1.6, "d": 1.6, "z0": 1.5, "z1": 10, "cx": 7, "cy": 43,
             "vTop": 0.18, "vBottom": 0.22, "capTop": False, "capBottom": False},
            {"type": "box", "mesh": "PILLAR3", "w": 1.6, "d": 1.6, "z0": 1.5, "z1": 10, "cx": -7, "cy": 51,
             "vTop": 0.18, "vBottom": 0.22, "capTop": False, "capBottom": False},
            {"type": "box", "mesh": "PILLAR4", "w": 1.6, "d": 1.6, "z0": 1.5, "z1": 10, "cx": 7, "cy": 51,
             "vTop": 0.18, "vBottom": 0.22, "capTop": False, "capBottom": False},
            # cupola
            {"type": "box", "mesh": "CUPOLA", "w": 10, "d": 10, "z0": 27.5, "z1": 34, "cx": 0, "cy": 0,
             "vTop": 0.22, "vBottom": 0.48, "capTop": False, "capBottom": False},
            {"type": "box", "mesh": "CUPOLARF", "w": 12, "d": 12, "z0": 34, "z1": 36, "cx": 0, "cy": 0,
             "vTop": 0.0, "vBottom": 0.18, "capTop": True, "capBottom": False},
            {"type": "prism", "mesh": "MAST", "sides": 6, "r0": 0.4, "r1": 0.25, "z0": 36, "z1": 42,
             "cx": 0, "cy": 0, "vTop": 0.18, "vBottom": 0.22, "capTop": True, "capBottom": False},
            # sandbags left of porch
            {"type": "box", "mesh": "BAGS", "w": 14, "d": 8, "z0": 1.5, "z1": 5.5, "cx": -16, "cy": 46,
             "vTop": 0.78, "vBottom": 0.90, "capTop": True, "capBottom": False},
        ],
    }


def recipe_cc() -> dict:
    # Footprint ~ UkrCmdHQ body (~100 x 110 x ~30 bunker, not the 67 GLA dome)
    return {
        "Texture": "ukr_bnw_cc.tga",
        "Parts": [
            {"type": "box", "mesh": "PLINTH", "w": 100, "d": 110, "z0": 0, "z1": 2, "cx": 0, "cy": 0,
             "vTop": 0.78, "vBottom": 0.88, "capTop": True, "capBottom": True},
            {"type": "box", "mesh": "BODY", "w": 90, "d": 100, "z0": 2, "z1": 18, "cx": 0, "cy": 0,
             "vTop": 0.12, "vBottom": 0.55, "capTop": True, "capBottom": False},
            # sandbag berms
            {"type": "box", "mesh": "BAGN", "w": 96, "d": 8, "z0": 2, "z1": 8, "cx": 0, "cy": 54,
             "vTop": 0.55, "vBottom": 0.78, "capTop": True, "capBottom": False},
            {"type": "box", "mesh": "BAGS", "w": 96, "d": 8, "z0": 2, "z1": 8, "cx": 0, "cy": -54,
             "vTop": 0.55, "vBottom": 0.78, "capTop": True, "capBottom": False},
            {"type": "box", "mesh": "BAGE", "w": 8, "d": 100, "z0": 2, "z1": 8, "cx": 48, "cy": 0,
             "vTop": 0.55, "vBottom": 0.78, "capTop": True, "capBottom": False},
            {"type": "box", "mesh": "BAGW", "w": 8, "d": 100, "z0": 2, "z1": 8, "cx": -48, "cy": 0,
             "vTop": 0.55, "vBottom": 0.78, "capTop": True, "capBottom": False},
            # radio mast
            {"type": "box", "mesh": "MAST", "w": 3, "d": 3, "z0": 18, "z1": 48, "cx": -10, "cy": -10,
             "vTop": 0.0, "vBottom": 0.12, "capTop": True, "capBottom": False},
            {"type": "box", "mesh": "MASTX", "w": 14, "d": 1.2, "z0": 40, "z1": 41.2, "cx": -10, "cy": -10,
             "vTop": 0.0, "vBottom": 0.12, "capTop": True, "capBottom": False},
            {"type": "box", "mesh": "MASTY", "w": 1.2, "d": 14, "z0": 36, "z1": 37.2, "cx": -10, "cy": -10,
             "vTop": 0.0, "vBottom": 0.12, "capTop": True, "capBottom": False},
            # dish (flattened prism)
            {"type": "prism", "mesh": "DISH", "sides": 12, "r0": 6, "r1": 6, "z0": 22, "z1": 24,
             "cx": 18, "cy": -8, "rot": 20, "vTop": 0.0, "vBottom": 0.12, "capTop": True, "capBottom": True},
            {"type": "box", "mesh": "DISHARM", "w": 1.5, "d": 1.5, "z0": 18, "z1": 22, "cx": 18, "cy": -8,
             "vTop": 0.0, "vBottom": 0.12, "capTop": False, "capBottom": False},
            # Ukrainian flag panel
            {"type": "box", "mesh": "FLAG", "w": 0.4, "d": 8, "z0": 28, "z1": 36, "cx": 40, "cy": 40,
             "vTop": 0.78, "vBottom": 1.0, "capTop": True, "capBottom": False},
            {"type": "box", "mesh": "FLAGPOLE", "w": 0.6, "d": 0.6, "z0": 18, "z1": 38, "cx": 40, "cy": 44,
             "vTop": 0.0, "vBottom": 0.12, "capTop": True, "capBottom": False},
        ],
    }


def recipe_arms() -> dict:
    return {
        "Texture": "ukr_bnw_arms.tga",
        "Parts": [
            {"type": "box", "mesh": "PLINTH", "w": 82, "d": 112, "z0": 0, "z1": 2, "cx": 0, "cy": 0,
             "vTop": 0.85, "vBottom": 1.0, "capTop": True, "capBottom": True},
            {"type": "box", "mesh": "BODY", "w": 76, "d": 104, "z0": 2, "z1": 22, "cx": 0, "cy": 0,
             "vTop": 0.22, "vBottom": 0.70, "capTop": False, "capBottom": False},
            {"type": "box", "mesh": "ROOF", "w": 80, "d": 108, "z0": 22, "z1": 28, "cx": 0, "cy": 0,
             "vTop": 0.0, "vBottom": 0.22, "capTop": True, "capBottom": False},
            # open bay (slightly inset dark face via forward porch void - dark box)
            {"type": "box", "mesh": "BAY", "w": 24, "d": 4, "z0": 2, "z1": 16, "cx": -20, "cy": 54,
             "vTop": 0.32, "vBottom": 0.68, "capTop": False, "capBottom": False},
            {"type": "box", "mesh": "CRATES", "w": 12, "d": 10, "z0": 2, "z1": 8, "cx": 30, "cy": 50,
             "vTop": 0.70, "vBottom": 0.85, "capTop": True, "capBottom": False},
            {"type": "prism", "mesh": "TIRE", "sides": 10, "r0": 3.5, "r1": 3.5, "z0": 2, "z1": 3.2,
             "cx": 38, "cy": 42, "vTop": 0.22, "vBottom": 0.32, "capTop": True, "capBottom": True},
        ],
    }


def recipe_supply() -> dict:
    return {
        "Texture": "ukr_bnw_supply.tga",
        "Parts": [
            {"type": "box", "mesh": "PLINTH", "w": 70, "d": 70, "z0": 0, "z1": 1.5, "cx": 0, "cy": 0,
             "vTop": 0.85, "vBottom": 1.0, "capTop": True, "capBottom": True},
            {"type": "box", "mesh": "BODY", "w": 64, "d": 64, "z0": 1.5, "z1": 18, "cx": 0, "cy": 0,
             "vTop": 0.22, "vBottom": 0.70, "capTop": False, "capBottom": False},
            {"type": "box", "mesh": "ROOF", "w": 68, "d": 68, "z0": 18, "z1": 22, "cx": 0, "cy": 0,
             "vTop": 0.0, "vBottom": 0.22, "capTop": True, "capBottom": False},
            {"type": "box", "mesh": "DOCK", "w": 20, "d": 12, "z0": 1.5, "z1": 8, "cx": 0, "cy": 38,
             "vTop": 0.70, "vBottom": 0.85, "capTop": True, "capBottom": False},
            {"type": "box", "mesh": "CRATE1", "w": 8, "d": 8, "z0": 1.5, "z1": 7, "cx": 28, "cy": 28,
             "vTop": 0.70, "vBottom": 0.85, "capTop": True, "capBottom": False},
            {"type": "box", "mesh": "CRATE2", "w": 8, "d": 8, "z0": 1.5, "z1": 7, "cx": -28, "cy": 28,
             "vTop": 0.70, "vBottom": 0.85, "capTop": True, "capBottom": False},
        ],
    }


def recipe_palace() -> dict:
    return {
        "Texture": "ukr_bnw_palace.tga",
        "Parts": [
            {"type": "box", "mesh": "PLINTH", "w": 90, "d": 70, "z0": 0, "z1": 2, "cx": 0, "cy": 0,
             "vTop": 0.88, "vBottom": 1.0, "capTop": True, "capBottom": True},
            {"type": "box", "mesh": "BODY", "w": 84, "d": 64, "z0": 2, "z1": 22, "cx": 0, "cy": 0,
             "vTop": 0.26, "vBottom": 0.75, "capTop": False, "capBottom": False},
            {"type": "box", "mesh": "ROOF", "w": 88, "d": 68, "z0": 22, "z1": 26, "cx": 0, "cy": 0,
             "vTop": 0.0, "vBottom": 0.20, "capTop": True, "capBottom": False},
            {"type": "box", "mesh": "PORTICO", "w": 24, "d": 10, "z0": 2, "z1": 14, "cx": 0, "cy": 37,
             "vTop": 0.26, "vBottom": 0.75, "capTop": True, "capBottom": False},
            {"type": "prism", "mesh": "DOME", "sides": 10, "r0": 8, "r1": 2, "z0": 26, "z1": 36,
             "cx": 0, "cy": 0, "vTop": 0.0, "vBottom": 0.20, "capTop": True, "capBottom": False},
        ],
    }


def recipe_blackmarket() -> dict:
    return {
        "Texture": "ukr_bnw_market.tga",
        "Parts": [
            {"type": "box", "mesh": "PLINTH", "w": 60, "d": 60, "z0": 0, "z1": 1.5, "cx": 0, "cy": 0,
             "vTop": 0.85, "vBottom": 1.0, "capTop": True, "capBottom": True},
            {"type": "box", "mesh": "BODY", "w": 54, "d": 54, "z0": 1.5, "z1": 16, "cx": 0, "cy": 0,
             "vTop": 0.22, "vBottom": 0.70, "capTop": False, "capBottom": False},
            {"type": "box", "mesh": "ROOF", "w": 58, "d": 58, "z0": 16, "z1": 20, "cx": 0, "cy": 0,
             "vTop": 0.0, "vBottom": 0.22, "capTop": True, "capBottom": False},
            {"type": "box", "mesh": "AWNING", "w": 30, "d": 8, "z0": 10, "z1": 12, "cx": 0, "cy": 31,
             "vTop": 0.70, "vBottom": 0.85, "capTop": True, "capBottom": False},
        ],
    }


def recipe_tunnel() -> dict:
    return {
        "Texture": "ukr_bnw_tunnel.tga",
        "Parts": [
            {"type": "box", "mesh": "PAD", "w": 40, "d": 40, "z0": 0, "z1": 1, "cx": 0, "cy": 0,
             "vTop": 0.70, "vBottom": 0.88, "capTop": True, "capBottom": True},
            {"type": "box", "mesh": "BUNKER", "w": 28, "d": 28, "z0": 1, "z1": 10, "cx": 0, "cy": 0,
             "vTop": 0.35, "vBottom": 0.70, "capTop": True, "capBottom": False},
            {"type": "box", "mesh": "HATCH", "w": 10, "d": 10, "z0": 10, "z1": 12, "cx": 0, "cy": 0,
             "vTop": 0.0, "vBottom": 0.35, "capTop": True, "capBottom": False},
            {"type": "box", "mesh": "BAGS", "w": 36, "d": 6, "z0": 1, "z1": 5, "cx": 0, "cy": 18,
             "vTop": 0.70, "vBottom": 0.88, "capTop": True, "capBottom": False},
        ],
    }


def recipe_igla() -> dict:
    return {
        "Texture": "ukr_bnw_igla.tga",
        "Parts": [
            {"type": "box", "mesh": "PAD", "w": 36, "d": 36, "z0": 0, "z1": 1, "cx": 0, "cy": 0,
             "vTop": 0.70, "vBottom": 1.0, "capTop": True, "capBottom": True},
            {"type": "box", "mesh": "NEST", "w": 24, "d": 24, "z0": 1, "z1": 6, "cx": 0, "cy": 0,
             "vTop": 0.35, "vBottom": 0.70, "capTop": True, "capBottom": False},
            {"type": "prism", "mesh": "TUBE", "sides": 8, "r0": 1.2, "r1": 1.2, "z0": 6, "z1": 18,
             "cx": 0, "cy": 0, "rot": 35, "vTop": 0.0, "vBottom": 0.35, "capTop": True, "capBottom": False},
            {"type": "box", "mesh": "BAGS", "w": 30, "d": 6, "z0": 1, "z1": 4.5, "cx": 0, "cy": 15,
             "vTop": 0.70, "vBottom": 0.88, "capTop": True, "capBottom": False},
        ],
    }


def recipe_himars() -> dict:
    # Cameo is a HIMARS truck on outriggers — build a launcher battery, not a Scud pad.
    return {
        "Texture": "ukr_bnw_himars.tga",
        "Parts": [
            {"type": "box", "mesh": "PAD", "w": 90, "d": 70, "z0": 0, "z1": 1.2, "cx": 0, "cy": 0,
             "vTop": 0.55, "vBottom": 0.80, "capTop": True, "capBottom": True},
            # truck cab
            {"type": "box", "mesh": "CAB", "w": 16, "d": 18, "z0": 1.2, "z1": 12, "cx": -28, "cy": 0,
             "vTop": 0.0, "vBottom": 0.25, "capTop": True, "capBottom": False},
            # chassis
            {"type": "box", "mesh": "CHASSIS", "w": 50, "d": 16, "z0": 1.2, "z1": 6, "cx": 0, "cy": 0,
             "vTop": 0.0, "vBottom": 0.25, "capTop": True, "capBottom": False},
            # launcher pod (elevated)
            {"type": "box", "mesh": "POD", "w": 28, "d": 14, "z0": 8, "z1": 16, "cx": 18, "cy": 0,
             "vTop": 0.25, "vBottom": 0.55, "capTop": True, "capBottom": False},
            # outriggers
            {"type": "box", "mesh": "OUT1", "w": 2, "d": 22, "z0": 1.2, "z1": 2.2, "cx": -10, "cy": 0,
             "vTop": 0.25, "vBottom": 0.55, "capTop": True, "capBottom": False},
            {"type": "box", "mesh": "OUT2", "w": 2, "d": 22, "z0": 1.2, "z1": 2.2, "cx": 20, "cy": 0,
             "vTop": 0.25, "vBottom": 0.55, "capTop": True, "capBottom": False},
            # spare pods on ground
            {"type": "box", "mesh": "SPARE1", "w": 14, "d": 10, "z0": 1.2, "z1": 6, "cx": 35, "cy": 24,
             "vTop": 0.25, "vBottom": 0.55, "capTop": True, "capBottom": False},
            {"type": "box", "mesh": "SPARE2", "w": 14, "d": 10, "z0": 1.2, "z1": 6, "cx": 35, "cy": -24,
             "vTop": 0.25, "vBottom": 0.55, "capTop": True, "capBottom": False},
        ],
    }


def recipe_patriot() -> dict:
    return {
        "Texture": "ukr_bnw_patriot.tga",
        "Parts": [
            {"type": "box", "mesh": "PAD", "w": 40, "d": 40, "z0": 0, "z1": 1, "cx": 0, "cy": 0,
             "vTop": 0.70, "vBottom": 1.0, "capTop": True, "capBottom": True},
            {"type": "box", "mesh": "BASE", "w": 18, "d": 18, "z0": 1, "z1": 6, "cx": 0, "cy": 0,
             "vTop": 0.35, "vBottom": 0.70, "capTop": True, "capBottom": False},
            {"type": "box", "mesh": "LAUNCH", "w": 8, "d": 20, "z0": 6, "z1": 14, "cx": 0, "cy": 0,
             "vTop": 0.0, "vBottom": 0.35, "capTop": True, "capBottom": False},
            {"type": "prism", "mesh": "RADAR", "sides": 10, "r0": 5, "r1": 5, "z0": 10, "z1": 11,
             "cx": 12, "cy": 0, "vTop": 0.0, "vBottom": 0.35, "capTop": True, "capBottom": True},
        ],
    }


def recipe_airfield() -> dict:
    return {
        "Texture": "ukr_bnw_airfield.tga",
        "Parts": [
            {"type": "box", "mesh": "PAD", "w": 120, "d": 80, "z0": 0, "z1": 1, "cx": 0, "cy": 0,
             "vTop": 0.70, "vBottom": 1.0, "capTop": True, "capBottom": True},
            {"type": "box", "mesh": "HANGAR", "w": 70, "d": 40, "z0": 1, "z1": 18, "cx": -10, "cy": 0,
             "vTop": 0.22, "vBottom": 0.70, "capTop": False, "capBottom": False},
            {"type": "box", "mesh": "ROOF", "w": 74, "d": 44, "z0": 18, "z1": 22, "cx": -10, "cy": 0,
             "vTop": 0.0, "vBottom": 0.22, "capTop": True, "capBottom": False},
            {"type": "box", "mesh": "TOWER", "w": 10, "d": 10, "z0": 1, "z1": 28, "cx": 45, "cy": -25,
             "vTop": 0.35, "vBottom": 0.70, "capTop": True, "capBottom": False},
            {"type": "box", "mesh": "TOWERCAB", "w": 14, "d": 14, "z0": 28, "z1": 34, "cx": 45, "cy": -25,
             "vTop": 0.22, "vBottom": 0.35, "capTop": True, "capBottom": False},
        ],
    }


BUILDINGS = [
    ("UKRBNW", "ukr_bnw_barracks.tga", atlas_barracks, recipe_barracks),
    ("UKRCCNW", "ukr_bnw_cc.tga", atlas_cc, recipe_cc),
    ("UKRARNW", "ukr_bnw_arms.tga", atlas_industrial, recipe_arms),
    ("UKRSUPNW", "ukr_bnw_supply.tga", lambda: atlas_industrial(1), recipe_supply),
    ("UKRPALNW", "ukr_bnw_palace.tga", atlas_palace, recipe_palace),
    ("UKRBMNW", "ukr_bnw_market.tga", lambda: atlas_industrial(2), recipe_blackmarket),
    ("UKRTUNNW", "ukr_bnw_tunnel.tga", atlas_defense, recipe_tunnel),
    ("UKRIGLNW", "ukr_bnw_igla.tga", atlas_defense, recipe_igla),
    ("UKRHIMNW", "ukr_bnw_himars.tga", atlas_himars, recipe_himars),
    ("UKRPATNW", "ukr_bnw_patriot.tga", atlas_defense, recipe_patriot),
    ("UKRAIRNW", "ukr_bnw_airfield.tga", lambda: atlas_industrial(3), recipe_airfield),
]


def run_standalone(model: str, recipe_path: Path, out_w3d: Path) -> None:
    cmd = [
        PWSH, "-NoProfile", "-File", str(ROOT / "tools/W3DStandalone.ps1"),
        "-Mode", "Primitives",
        "-Spec", str(recipe_path),
        "-OutFile", str(out_w3d),
        "-ModelName", model,
    ]
    print("+", " ".join(cmd))
    r = subprocess.run(cmd, cwd=str(ROOT), capture_output=True, text=True)
    sys.stdout.write(r.stdout)
    if r.returncode != 0:
        sys.stderr.write(r.stderr)
        raise SystemExit(f"W3DStandalone failed for {model}: {r.returncode}")


def main() -> int:
    RECIPES.mkdir(parents=True, exist_ok=True)
    PREV.mkdir(parents=True, exist_ok=True)
    TEX.mkdir(parents=True, exist_ok=True)
    W3D.mkdir(parents=True, exist_ok=True)

    for model, tex_name, atlas_fn, recipe_fn in BUILDINGS:
        print(f"=== {model} ===")
        atlas = atlas_fn()
        atlas_path = TEX / tex_name
        write_tga32(atlas_path, atlas)
        atlas.resize((256, 256)).save(PREV / f"{Path(tex_name).stem}.png")
        print(f"  texture {atlas_path}")

        recipe = recipe_fn()
        # mesh names must be <=15
        for p in recipe["Parts"]:
            if len(p["mesh"]) > 15:
                raise SystemExit(f"mesh name too long: {p['mesh']}")
        recipe_path = RECIPES / f"{model.lower()}-recipe.json"
        recipe_path.write_text(json.dumps(recipe, indent=2) + "\n", encoding="utf-8")
        out = W3D / f"{model}.w3d"
        run_standalone(model, recipe_path, out)
        print(f"  model {out} ({out.stat().st_size} bytes)")

    print("DONE", len(BUILDINGS), "buildings")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
