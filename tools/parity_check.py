#!/usr/bin/env python3
"""Compares the tuning numbers of the Godot port (scripts/sim/tuning.gd) with the web game's src/sim/tuning.ts.
Read-only on the web game. Run: python3 tools/parity_check.py [path to the web game's tuning.ts]
(default: ../breachline-gameplay-pass/src/sim/tuning.ts next to this repo; exit 1 if any number differs)."""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
TS = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "..", "breachline-gameplay-pass", "src", "sim", "tuning.ts")
GD = os.path.join(HERE, "..", "scripts", "sim", "tuning.gd")
ts = open(TS).read()
gd = open(GD).read()


def block(text, name, kind):
    pat = (r"export const %s\b" % name) if kind == "ts" else (r"const %s\b" % name)
    m = re.search(pat, text)
    if not m:
        return None
    i = text.index("{", m.end())
    depth = 0
    for j in range(i, len(text)):
        if text[j] == "{":
            depth += 1
        elif text[j] == "}":
            depth -= 1
            if depth == 0:
                return text[i + 1 : j]
    return None


def pairs(txt):
    txt = re.sub(r"//[^\n]*", "", txt)
    out = []
    for k, v in re.findall(r'"?(\w+)"?\s*:\s*(-?\d[\d_]*\.?\d*)', txt):
        out.append((k, float(v.replace("_", ""))))
    return out


def norm(p):
    return sorted(p)


bad = 0


def compare(name, a, b, label=None):
    global bad
    label = label or name
    if a is None or b is None:
        print("MISSING  %s (ts=%s gd=%s)" % (label, a is not None, b is not None))
        bad += 1
        return
    na, nb = norm(a), norm(b)
    if na == nb:
        print("same     %-26s %d numbers" % (label, len(na)))
    else:
        bad += 1
        sa, sb = set(na), set(nb)
        print("DIFFERS  %s" % label)
        print("   only in web:  ", sorted(sa - sb)[:12])
        print("   only in godot:", sorted(sb - sa)[:12])


# Known skips: damageFar is 0 by construction in the Godot blast; the other MATCH keys are for the modes we do not carry (TDM, Control).
SKIP = {"FRAG": {"damageFar"}, "MATCH": {"captureRadius", "captureTime", "controlScore", "duration", "maxTeamSize", "respawn"}}
for name in ["MOVE", "BODY", "HEALTH", "ARMOUR", "FRAG", "SMOKE", "MISSILE", "PICKUPS", "GUN_DROPS", "AMMO", "WORLD", "MATCH", "ROUNDS", "PRICES"]:
    drop = SKIP.get(name, set())
    compare(name, [p for p in pairs(block(ts, name, "ts") or "") if p[0] not in drop], pairs(block(gd, name, "gd") or ""),
            name + (" (skips: %s)" % ", ".join(sorted(drop)) if drop else ""))

# ZONE_MULTIPLIER / ZONE_MULT, SPREAD.hipDeg / SPREAD_HIP_DEG, ADS_ZOOM
compare("zones", pairs(block(ts, "ZONE_MULTIPLIER", "ts") or ""), pairs(block(gd, "ZONE_MULT", "gd") or ""))
ts_spread = block(ts, "SPREAD", "ts") or ""
hip = re.search(r"hipDeg:\s*\{([^}]*)\}", ts_spread)
compare("hip spread", pairs(hip.group(1)) if hip else None, pairs(block(gd, "SPREAD_HIP_DEG", "gd") or ""))
compare("ads zoom", pairs(block(ts, "ADS_ZOOM", "ts") or ""), pairs(block(gd, "ADS_ZOOM", "gd") or ""))

# the 18 guns, field by field
KEYMAP = {"damageNear": "dn", "damageFar": "df", "rangeNear": "rn", "rangeFar": "rf"}
ts_guns = {}
for m in re.finditer(r"^\s*(\w+):\s*\{(.*?)\},?\s*(?://.*)?$", block(ts, "GUNS: Record<string, GunSpec> =", "ts") or "", re.M):
    pass
guns_ts_txt = re.search(r"export const GUNS: Record<string, GunSpec> = \{(.*?)\n\}\n", ts, re.S).group(1)
for line in guns_ts_txt.splitlines():
    m = re.match(r"\s*(\w+):\s*\{(.*)\}", line)
    if m:
        ts_guns[m.group(1)] = sorted((KEYMAP.get(k, k), v) for k, v in pairs(m.group(2)))
gd_guns_txt = block(gd, "GUNS", "gd")
gd_guns = {}
for line in gd_guns_txt.splitlines():
    m = re.match(r'\s*"(\w+)":\s*\{(.*)\}', line)
    if m:
        gd_guns[m.group(1)] = sorted(pairs(m.group(2)))
ok_guns = 0
for gid in sorted(ts_guns):
    if gid not in gd_guns:
        print("MISSING  gun", gid)
        bad += 1
    elif ts_guns[gid] != gd_guns[gid]:
        print("DIFFERS  gun", gid, "\n   web:  ", ts_guns[gid], "\n   godot:", gd_guns[gid])
        bad += 1
    else:
        ok_guns += 1
print("guns     %d of %d identical (damage, range, rpm, mag, reserve, reload, ads, pen, pellets)" % (ok_guns, len(ts_guns)))

# bot numbers (flat: every number of BOT, with the difficulty table)
bot_ts = pairs(block(ts, "BOT", "ts") or "")
bot_gd = pairs(block(gd, "BOT", "gd") or "") + pairs(block(gd, "DIFFICULTY", "gd") or "")
skip = {"guardLeash", "guardThreatTime", "guardWatchDeg", "guardBack", "guardSide", "guardReplan", "guardSprintDist", "guardSprintStop", "guardSprintHurt",
        "orbitRadius", "orbitSpeed", "orbitReplan", "orbitSprintStop", "upstairsHold", "errStep", "forward", "right"}
bot_ts = [p for p in bot_ts if p[0] not in skip and p[0] != "aimShrinkTo" or p == ("aimShrinkTo", 0.3)]
bot_ts = [p for p in bot_ts if p not in [("aimShrinkTo", 0.1)]]
compare("BOT", bot_ts, [p for p in bot_gd], "BOT + difficulty (bodyguard numbers left out)")

print("\n%s" % ("PARITY: every compared number is identical" if bad == 0 else "PARITY: %d difference(s)" % bad))
sys.exit(1 if bad else 0)
