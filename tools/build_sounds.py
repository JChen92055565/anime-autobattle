"""Builds the game's sound effects by layering free recordings (all CC0: free to sell and share).

    python3 tools/build_sounds.py              builds every sound into art/audio/sfx/
    python3 tools/build_sounds.py hit_slash    only the sounds whose name starts with this

The first run downloads the recordings into tools/.sound_cache/ (about 100 MB, not in git).
Needs ffmpeg, 7z and numpy. Who made the recordings: docs/SOUND_CREDITS.md.

How to change a sound: find its line under RECIPES. Each layer is
    L("pack/recording", gain, at, pitch, low, high, cut)
        gain    louder or quieter than the other layers, in decibels
        at      start second
        pitch   1 = as recorded, 0.5 = an octave lower and twice as long
        low     remove everything below this many hertz (thinner, sharper)
        high    remove everything above this many hertz (duller, further away)
        cut     fade out after this many seconds
A name ending in _1, _2, ... is a variant: Sfx.play("hit_slash") picks one at random.
"""
import subprocess
import sys
import urllib.request
import wave
from pathlib import Path

import numpy as np

RATE = 44100
ROOT = Path(__file__).parent.parent
OUT = ROOT / "art/audio/sfx"
CACHE = Path(__file__).parent / ".sound_cache"
FILES = "https://opengameart.org/sites/default/files/"

# Short name -> files to download. Every pack is CC0 (see docs/SOUND_CREDITS.md).
PACKS = {
    "rpg": ["80-CC0-RPG-SFX_0.zip"],
    "k_rpg": ["RPGsounds_Kenney.zip"],
    "k_ui": ["kenney_interfaceSounds.zip"],
    "k_jingle": ["jingleSounds_Kenney.zip"],
    "old_rpg": ["rpg_sound_pack.zip"],
    "sword": ["sword_-_starninjas_1.zip", "sword_clash_-_starninjas_0.zip"],
    "punch": ["independent_nu_ljudbank-hits_and_punches.7z"],
    "thump": ["qubodupPunch.7z"],
    "impact": ["qubodupImpact.7z"],
    "swosh": ["swoshes.7z"],
    "bang": ["25-CC0-bang-sfx.zip"],
    "break": ["sfx_breaking_and_falling.zip"],
    "sfx": ["100-CC0-SFX_0.zip"],
    "sfx2": ["sfx_100_v2.zip"],
    "metal": ["100-CC0-wood-metal-SFX.zip"],
    "beast": ["80-CC0-creature-SFX_0.zip"],
    "beast2": ["80-CC0-creature-sfx-2.zip"],
    "magic": ["magical_1_0.ogg", "magical_2.ogg", "magical_3.ogg", "magical_4.ogg", "magical_5.ogg", "magical_7_0.ogg"],
    "chime": ["mousebyte_chimeyui.7z"],
    "single": ["Chunky%20Explosion.mp3", "fantasy_magic_button_1.mp3",
               "NenadSimic%20-%20Muffled%20Distant%20Explosion.wav"],
}


def L(name, gain=0.0, at=0.0, pitch=1.0, low=0, high=0, cut=0.0):
    return dict(name=name, gain=gain, at=at, pitch=pitch, low=low, high=high, cut=cut)


# name: (loudness, seconds of echo, [layers]). Loudness 0.1 is quiet, 0.3 loud, 0.5 huge.
RECIPES = {
    # --- Everyday hits: a sharp front, a body and a low thump ---
    "hit_slash_1": (0.21, 0, [L("rpg/blade_01", -1, 0, 0.9, 500), L("punch/hit14", 0, 0, 1.1, 70), L("thump/qubodupPunch05", -5, 0.02, 1.1)]),
    "hit_slash_2": (0.21, 0, [L("rpg/blade_03", -1, 0, 0.85, 500), L("punch/hit12", 0, 0, 1.1, 70), L("thump/qubodupPunch04", -6, 0.02, 1.2)]),
    "hit_slash_3": (0.21, 0, [L("k_rpg/knifeSlice2", 0, 0, 1.0, 400, 0, 0.25), L("punch/hit16", 0, 0, 1.1, 70), L("thump/qubodupPunch05", -5, 0.02, 1.0)]),
    "hit_slash_4": (0.21, 0, [L("sword/sword.6", -3, 0, 0.85, 500, 9000), L("impact/qubodupImpactMeat02", 0, 0.02, 1.05), L("thump/qubodupPunch04", -7, 0.02, 1.2)]),
    "hit_blunt_1": (0.25, 0, [L("punch/hit23", 0, 0, 1.0), L("thump/qubodupPunch01", -3), L("impact/qubodupImpactStone", -6, 0, 0.9)]),
    "hit_blunt_2": (0.25, 0, [L("punch/hit25", 0, 0, 1.05), L("thump/qubodupPunch04", -3), L("impact/qubodupImpactWood", -6, 0, 0.85)]),
    "hit_blunt_3": (0.25, 0, [L("punch/hit24", 0, 0, 1.1), L("thump/qubodupPunch03", -4), L("break/bfh1_hit_06", -5)]),
    "hit_blunt_4": (0.25, 0, [L("punch/hit31", 0, 0, 1.05), L("thump/qubodupPunch02", -3), L("break/bfh1_hit_01", -7, 0, 0.8)]),
    "hit_magic_1": (0.20, 0.25, [L("rpg/spell_01", 0, 0, 1.15, 90), L("bang/bang_10", -5, 0, 1.2, 100, 5000), L("break/bfh1_glass_hit_01", -14, 0.01, 0.8)]),
    "hit_magic_2": (0.20, 0.25, [L("rpg/spell_01", 0, 0, 1.35, 90), L("bang/fw_06", -5, 0, 1.3, 100, 5000, 0.3), L("break/bfh1_glass_hit_02", -14, 0.01, 0.7)]),
    "hit_magic_3": (0.20, 0.25, [L("rpg/spell_02", -4, 0, 0.7, 150, 8000), L("bang/bang_08", -2, 0, 1.0, 100, 4500), L("impact/qubodupImpactMeat02", -5, 0.02, 0.9)]),
    # Played on top of a normal hit.
    "crit_1": (0.27, 0.3, [L("sword/sword_clash.9", -4, 0, 0.8, 700, 10000), L("bang/bang_02", 0, 0, 0.95), L("thump/qubodupPunch01", 0, 0, 0.85)]),
    "crit_2": (0.27, 0.3, [L("sword/sword_clash.1", -4, 0, 0.75, 700, 10000), L("bang/bang_07", 0, 0, 0.9), L("thump/qubodupPunch03", 0, 0, 0.85)]),
    "hit_heavy_1": (0.38, 0.6, [L("bang/cannon_01", 0, 0, 0.75), L("break/bfh1_rock_breaking_01", -5, 0.02, 0.8), L("thump/qubodupPunch01", 0, 0, 0.7), L("break/bfh1_rock_falling_01", -13, 0.18, 0.9)]),
    "hit_heavy_2": (0.38, 0.6, [L("bang/cannon_04", 0, 0, 0.7), L("break/bfh1_rock_breaking_03", -7, 0.02, 0.7), L("thump/qubodupPunch03", 0, 0, 0.7), L("rpg/stones_01", -13, 0.2, 0.9)]),
    "block_1": (0.18, 0.2, [L("break/bfh1_metal_hit_04", 0, 0, 0.9), L("sword/sword_clash.4", -9, 0, 0.8, 600, 8000)]),
    "block_2": (0.18, 0.2, [L("break/bfh1_metal_hit_02", 0, 0, 0.9), L("sword/sword_clash.2", -9, 0, 0.8, 600, 8000)]),
    "defeat_1": (0.20, 0.2, [L("punch/hit19", 0, 0, 0.9), L("swosh/swosh-26", -8, 0.02, 0.8, 150), L("magic/magical_4", -12, 0.05, 1.5, 300, 0, 0.6)]),
    "defeat_2": (0.20, 0.2, [L("punch/hit34", 0, 0, 0.9), L("swosh/swosh-39", -8, 0.02, 0.8, 150), L("magic/magical_4", -12, 0.05, 1.7, 300, 0, 0.6)]),

    # --- Swings, shots and support ---
    "swing_1": (0.16, 0, [L("swosh/swosh-15", 0, 0, 1.0, 180), L("sfx2/sfx100v2_air_03", -9, 0, 1.0, 1500, 9000)]),
    "swing_2": (0.16, 0, [L("swosh/swosh-17", 0, 0, 1.0, 180), L("sfx2/sfx100v2_air_03", -9, 0, 1.15, 1500, 9000)]),
    "swing_3": (0.16, 0, [L("swosh/swosh-20", 0, 0, 1.05, 180), L("sfx2/sfx100v2_air_03", -9, 0, 1.3, 1500, 9000)]),
    "swing_4": (0.16, 0, [L("swosh/swosh-25", 0, 0, 1.0, 180), L("sfx2/sfx100v2_air_03", -9, 0, 0.9, 1500, 9000)]),
    "swing_heavy_1": (0.20, 0, [L("swosh/swosh-29", 0, 0, 1.0, 90), L("swosh/swosh-15", -6, 0.2, 0.7, 120), L("sfx2/sfx100v2_air_02", -10, 0.15, 1.3, 1200, 9000)]),
    "swing_heavy_2": (0.20, 0, [L("swosh/swosh-33", 0, 0, 1.0, 90), L("swosh/swosh-20", -6, 0.2, 0.7, 120), L("sfx2/sfx100v2_air_02", -10, 0.15, 1.3, 1200, 9000)]),
    "shoot_1": (0.15, 0.15, [L("rpg/spell_02", -2, 0, 1.1, 250, 7000), L("swosh/swosh-22", 0, 0, 1.2, 200)]),
    "shoot_2": (0.15, 0.15, [L("rpg/spell_01", -3, 0, 1.7, 250, 7000), L("swosh/swosh-36", 0, 0, 1.2, 200)]),
    "shoot_3": (0.15, 0.15, [L("rpg/spell_02", -2, 0, 0.9, 250, 7000), L("swosh/swosh-42", 0, 0, 1.3, 200)]),
    "heal": (0.13, 0.5, [L("single/fantasy_magic_button_1", 0, 0, 1.2, 300, 9000, 1.0)]),
    "buff": (0.22, 0.4, [L("chime/Chime_Confirm", 0, 0, 0.8), L("magic/magical_2", -4, 0, 1.3, 150, 0, 0.9), L("sword/sword.8", -12, 0, 0.8, 600)]),
    "shield": (0.22, 0.5, [L("sfx/gong_01", -3, 0, 1.5, 200), L("break/bfh1_metal_hit_05", 0, 0, 0.9), L("magic/magical_3", -6, 0, 1.4, 250, 0, 0.8)]),
    "taunt": (0.30, 0.6, [L("beast2/roar_05", 0, 0, 0.85), L("beast2/monster_17", -9, 0, 0.8, 300), L("break/bfh1_metal_hit_05", -3, 0, 0.7), L("bang/cannon_02", -7, 0, 0.7)]),
    "revive": (0.24, 0.9, [L("magic/magical_1_0", 0, 0, 1.2, 150), L("chime/Chime_LevelUp", -2, 0.5, 0.8), L("sfx/bell_01", -12, 0.5, 0.6)]),
    "boss": (0.40, 1.0, [L("sfx/gong_01", 0, 0, 0.5), L("beast2/roar_06", 0, 0.12, 0.65), L("beast2/monster_19", -8, 0.12, 0.7, 300), L("bang/cannon_01", -2, 0, 0.5), L("sfx2/sfx100v2_thunder_01", -8, 0, 0.8, 0, 0, 1.6)]),

    # --- Ultimates ---
    "ult_charge": (0.26, 0.3, [L("magic/magical_1_0", 0, 0, 1.25, 120, 0, 0.75), L("swosh/swosh-32", -5, 0, 1.6, 120), L("rpg/spell_fire_05", -8, 0, 1.0, 100, 0, 0.8)]),
    "ult_impact": (0.45, 0.8, [L("single/Chunky%20Explosion", 0, 0, 1.0, 0, 0, 1.6), L("bang/cannon_01", 0, 0, 0.65), L("thump/qubodupPunch01", 0, 0, 0.6), L("sword/sword_clash.9", -14, 0, 0.6, 600)]),
    "eclipse_rise": (0.36, 1.0, [L("single/NenadSimic%20-%20Muffled%20Distant%20Explosion", -6, 0, 1.0, 35), L("magic/magical_3", 0, 0.1, 0.65, 80), L("sfx/gong_01", -4, 0.05, 0.4), L("sfx2/sfx100v2_misc_22", -8, 0, 0.8, 60, 0, 2.2)]),
    "blade_vanish": (0.30, 0.5, [L("swosh/swosh-30", 0, 0, 1.6, 150), L("old_rpg/sword-unsheathe3", -7, 0.05, 0.9, 500), L("rpg/spell_01", -6, 0.18, 0.7, 60)]),
    "blade_cut": (0.24, 0.2, [L("sword/sword.4", 0, 0, 0.9, 500, 11000), L("swosh/swosh-22", -3, 0, 1.3, 150), L("rpg/blade_03", -5, 0.03, 0.8, 400)]),
    "blade_click": (0.26, 0.9, [L("k_rpg/metalLatch", 0, 0, 0.75), L("old_rpg/metal-ringing", -10, 0.02, 1.2, 800), L("thump/qubodupPunch02", -8, 0, 0.8)]),
    "blade_storm": (0.46, 1.0, [L("sword/sword_clash.9", -6, 0, 0.7, 400), L("rpg/blade_03", -3, 0, 0.7), L("sword/sword.4", -7, 0.05, 0.8, 400), L("sword/sword.6", -8, 0.11, 0.8, 400), L("rpg/blade_01", -5, 0.16, 0.7), L("bang/cannon_01", 0, 0.03, 0.6), L("single/Chunky%20Explosion", -3, 0.05, 1.0, 0, 0, 1.8)]),
    "fox_rise": (0.30, 0.8, [L("rpg/spell_fire_05", 0, 0, 0.7, 60), L("rpg/spell_fire_03", -3, 0.2, 0.7, 60), L("magic/magical_3", -4, 0, 0.8, 100), L("beast/breath", -14, 0, 0.6)]),
    "fox_ignite": (0.24, 0.2, [L("rpg/spell_fire_06", 0, 0, 1.2, 80, 0, 0.5), L("rpg/spell_01", -3, 0, 1.0, 60), L("swosh/swosh-26", -6, 0, 1.1, 150)]),
    "fox_command": (0.26, 0.7, [L("swosh/swosh-31", -2, 0, 2.6, 120), L("sfx/bell_01", -10, 0.15, 0.8), L("rpg/spell_fire_02", 0, 0.1, 1.1, 80)]),
    "fox_burst": (0.40, 0.3, [L("bang/fw_05", 0, 0, 0.75), L("rpg/spell_fire_06", -3, 0, 1.0, 80, 0, 0.6), L("thump/qubodupPunch04", 0, 0, 0.8)]),
    # Swells up to the final blast: the sun falls for 0.3 seconds.
    "fox_last": (0.32, 0, [L("swosh/swosh-32", 0, 0, 2.6, 100), L("rpg/spell_fire_05", -4, 0, 1.6, 80, 0, 0.5)]),
    "light_wall": (0.32, 0.9, [L("break/bfh1_metal_hit_05", 0, 0, 0.7), L("metal/metal_slam_01", 0, 0, 0.8), L("sfx/gong_01", -5, 0, 0.9), L("magic/magical_3", -4, 0.1, 1.0, 200)]),
    "light_charge": (0.28, 0.8, [L("magic/magical_1_0", 0, 0, 0.75, 100), L("chime/Chime_Load", -6, 0.5, 0.6), L("sfx/bell_01", -12, 0.8, 0.5)]),
    "light_fall": (0.34, 0, [L("swosh/swosh-41", 0, 0, 2.6, 80), L("rpg/spell_02", -8, 0, 0.8, 200)]),
    "light_impact": (0.52, 1.4, [L("single/Chunky%20Explosion", 0, 0, 0.8, 0, 0, 2.4), L("bang/cannon_01", 0, 0, 0.5), L("sword/sword_clash.9", -8, 0, 0.5, 300), L("sfx/gong_01", -6, 0, 0.6), L("sfx2/sfx100v2_thunder_01", -8, 0.1, 0.8, 0, 0, 2.2)]),
    "maw_roar": (0.50, 0.9, [L("beast2/roar_06", 0, 0, 0.42), L("beast2/roar_04", -2, 0.05, 0.5), L("beast2/monster_20", -3, 0.1, 0.6), L("beast2/monster_19", -6, 0.05, 0.6, 300), L("sfx2/sfx100v2_thunder_01", -8, 0, 0.7, 0, 0, 1.6)]),
    "maw_open": (0.42, 0.7, [L("beast2/monster_20", 0, 0, 0.5), L("beast2/grunt_07", -2, 0.1, 0.45), L("rpg/stones_02", -8, 0.1, 0.6), L("sfx2/sfx100v2_misc_22", -4, 0, 0.7, 0, 0, 2.0)]),
    "maw_bite": (0.52, 0.8, [L("bang/cannon_01", 0, 0, 0.6), L("metal/wood_breaking_01", 0, 0, 0.5), L("break/bfh1_rock_breaking_01", -2, 0.01, 0.6), L("thump/qubodupPunch01", 0, 0, 0.6), L("beast2/roar_05", -6, 0.1, 0.5)]),

    # --- Menus and rewards ---
    "ui_click": (0.10, 0, [L("k_ui/click_002", 0), L("k_ui/select_001", -8)]),
    "ui_open": (0.12, 0, [L("k_ui/open_001", -3), L("k_ui/select_001", 0, 0, 0.9), L("k_rpg/bookFlip2", -8, 0, 1.2)]),
    "coin_1": (0.15, 0.1, [L("k_rpg/handleCoins2", 0, 0, 1.0, 300), L("old_rpg/coin3", -8, 0.02, 0.8)]),
    "coin_2": (0.15, 0.1, [L("rpg/item_coins_01", 0, 0, 1.0, 300), L("old_rpg/coin3", -8, 0.02, 0.9)]),
    "coin_3": (0.15, 0.1, [L("rpg/item_coins_03", 0, 0, 1.0, 300, 0, 0.4), L("old_rpg/coin3", -9, 0.02, 0.85)]),
    "drop": (0.18, 0.4, [L("rpg/item_gem_01", 0), L("k_ui/confirmation_001", -5, 0.05), L("k_rpg/dropLeather", -6)]),
    "level_up": (0.22, 0.5, [L("chime/Chime_LevelUp", 0), L("swosh/swosh-26", -10, 0, 1.0, 200)]),
    "awaken": (0.30, 1.0, [L("magic/magical_1_0", 0, 0, 1.0, 100), L("chime/Chime_LevelUp", 0, 0.6, 0.75), L("sfx/gong_01", -8, 0.6, 1.0), L("bang/fw_06", -8, 0.6, 0.7)]),
    "summon_start": (0.30, 0.6, [L("swosh/swosh-32", -2, 0, 1.6, 100), L("magic/magical_2", 0, 0, 1.0, 100), L("bang/cannon_02", -8, 0.4, 0.6)]),
    "tier_up": (0.24, 0.5, [L("k_ui/confirmation_002", 0), L("sfx/bell_01", -8, 0, 0.9), L("thump/qubodupPunch02", -5, 0, 0.9)]),
    "reveal": (0.24, 0.6, [L("chime/Chime_Confirm", 0), L("bang/fw_06", -6, 0, 0.9), L("magic/magical_3", -8, 0, 1.4, 200, 0, 1.0)]),
    "reveal_big": (0.36, 1.2, [L("k_jingle/jingles_HIT10", 0), L("bang/cannon_01", -4, 0, 0.7), L("magic/magical_1_0", -6, 0, 1.2, 150), L("bang/fw_02", -12, 0.3, 0.9), L("chime/Chime_LevelUp", -5, 0.45, 0.8)]),
}


def pack_dir(pack):
    """The folder with a pack's recordings. Downloads and unpacks it the first time."""
    folder = CACHE / pack
    if folder.exists():
        return folder
    print("downloading", pack)
    unfinished = CACHE / (pack + ".part")
    unfinished.mkdir(parents=True, exist_ok=True)
    for file in PACKS[pack]:
        target = unfinished / file
        urllib.request.urlretrieve(FILES + file, target)
        if target.suffix in (".zip", ".7z"):
            subprocess.run(["7z", "x", "-y", f"-o{unfinished}", str(target)], check=True, capture_output=True)
            target.unlink()
    unfinished.rename(folder)
    return folder


def load(name):
    """A recording as numbers from -1 to 1, without the silence before it."""
    pack, stem = name.split("/")
    kinds = (".wav", ".ogg", ".flac", ".mp3")
    found = sorted(p for p in pack_dir(pack).rglob("*")
                   if p.suffix.lower() in kinds and p.name.split(".mp3.flac")[0].removesuffix(p.suffix) == stem)
    if not found:
        raise SystemExit(f"no recording called {name}")
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(found[0]), "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    sound = np.frombuffer(raw, np.float32).astype(float)
    start = np.argmax(np.abs(sound) > np.abs(sound).max() * 0.03)
    sound = sound[max(start - 40, 0):]
    return sound / np.abs(sound).max()


def shape(sound, layer):
    if layer["pitch"] != 1:
        spots = np.arange(0, len(sound) - 1, layer["pitch"])
        sound = np.interp(spots, np.arange(len(sound)), sound)
    if layer["low"] or layer["high"]:
        size = len(sound) + 2048
        hz = np.fft.rfftfreq(size, 1 / RATE)
        band = np.ones(len(hz))
        if layer["low"]:
            band *= 1 / np.sqrt(1 + (layer["low"] / np.maximum(hz, 1)) ** 4)
        if layer["high"]:
            band *= 1 / np.sqrt(1 + (hz / layer["high"]) ** 4)
        sound = np.fft.irfft(np.fft.rfft(sound, size) * band, size)[:len(sound)]
    if layer["cut"]:
        sound = sound[:int(layer["cut"] * RATE)].copy()
        tail = len(sound) // 3
        sound[-tail:] *= np.linspace(1, 0, tail) ** 2
    # Equally loud layers before the gain, so the gains in a recipe mean something.
    return sound / loudness(sound) * 10 ** (layer["gain"] / 20)


def loudness(sound):
    """The loudest 50 milliseconds."""
    window = np.ones(RATE // 20) / (RATE // 20)
    return np.sqrt(np.convolve(sound ** 2, window).max()) + 1e-9


def echo(sound, seconds):
    """A small hall around the sound."""
    rng = np.random.default_rng(7)
    t = np.arange(int(seconds * RATE)) / RATE
    tail = rng.normal(size=len(t)) * np.exp(-5 * t / seconds)
    tail = np.convolve(tail, np.ones(6) / 6, "same")  # duller than the sound itself
    size = len(sound) + len(tail)
    wet = np.fft.irfft(np.fft.rfft(sound, size) * np.fft.rfft(tail, size), size)
    dry = np.zeros(size)
    dry[:len(sound)] = sound
    return dry + wet / loudness(wet) * loudness(sound) * 0.22


def build(name):
    loud, seconds, layers = RECIPES[name]
    parts = [(shape(load(l["name"]), l), int(l["at"] * RATE)) for l in layers]
    sound = np.zeros(max(len(p) + at for p, at in parts))
    for part, at in parts:
        sound[at:at + len(part)] += part
    if seconds:
        sound = echo(sound, seconds)
    # Round off the peaks until the sound is as loud as it should be.
    drive = loud / loudness(sound)
    for _ in range(12):
        out = 0.92 * np.tanh(sound * drive / 0.92)
        drive *= loud / loudness(out)
    audible = np.nonzero(np.abs(out) > 0.002)[0]
    out = out[:audible[-1] + 1]
    tail = min(1500, len(out) // 4)
    out[-tail:] *= np.linspace(1, 0, tail)
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((out * 32767).astype("<i2").tobytes())
    return out


if __name__ == "__main__":
    wanted = sys.argv[1] if len(sys.argv) > 1 else ""
    for sound_name in RECIPES:
        if sound_name.startswith(wanted):
            result = build(sound_name)
            print(f"{sound_name}: {len(result) / RATE:.2f} s")
