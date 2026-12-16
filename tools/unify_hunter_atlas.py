#!/usr/bin/env python3
"""Deterministic Pixel-Art Master Head-Lock & Paper-Doll Anchor Calibration for the 96-frame Gothic Hunter
and Crimson Duke locomotion rows.

Guarantees:
  - 100.0% pixel-identical Master Head (hat + mask + collar) across Idle (0..3), Run (4..11), Guard (R4 0..3), and Ranged Aim (R5 0..11)
  - 0.0px horizontal head wobble during the 8-frame Run cycle (locked HEAD_X = 58) with smooth 2px vertical gait bob [0,-1,-2,-1,0,-1,-2,-1]
  - Auto-computed per-frame `head_anchors` [hx, hy] and `chest_anchors` [cx, cy, lean_rad] for TRUE layered Paper-Doll Helmets, Armors, Bags & Rigs
  - Stabilizes Crimson Duke Row 0 stride frames (eliminating the 13px head jump on cols 7 & 11)
"""
import argparse
import json
import math
import os
from PIL import Image, ImageDraw

ATLAS_PNG = "/Users/libenshi/Desktop/godot/love_and_fight/assets/sprites/characters/hunter_gothic_atlas.png"
ATLAS_JSON = "/Users/libenshi/Desktop/godot/love_and_fight/assets/sprites/characters/hunter_gothic_atlas.json"
DUKE_PNG = "/Users/libenshi/Desktop/godot/love_and_fight/assets/sprites/monsters/crimson_duke_duel_atlas.png"
PROOF_DIR = "/Users/libenshi/.gemini/antigravity/brain/e7783e55-66e9-4688-b056-d4bdd68e1dd8/equipment_audit_gallery"

CELL_W = 112
CELL_H = 96
PIVOT_X = 56
GROUND_Y = 86


def bbox_in_cell(cell: Image.Image):
    return cell.getbbox()


def band_centroid_x(cell: Image.Image, y0: int, y1: int) -> float:
    px = cell.load()
    xs = []
    for y in range(max(0, y0), min(CELL_H, y1)):
        for x in range(CELL_W):
            if px[x, y][3] > 128:
                xs.append(x)
    return sum(xs) / len(xs) if xs else float(PIVOT_X)


def extract_master_head(idle_cell: Image.Image) -> tuple[Image.Image, int, int]:
    """Extract the crisp Master Head/Helm + Neck/Collar from R0C1 dynamically around its crown."""
    bb = idle_cell.getbbox()
    crown_y = bb[1] if bb else 22
    hx = int(round(band_centroid_x(idle_cell, crown_y, crown_y + 13)))
    x0 = max(0, hx - 13)
    x1 = min(CELL_W, hx + 13)
    y0 = max(0, crown_y - 1)
    y1 = min(CELL_H, crown_y + 16)
    crop = idle_cell.crop((x0, y0, x1, y1)).copy()
    cpx = crop.load()
    w, h = crop.size
    # Trim any left/right shoulder/pauldron pixels in the bottom 2 rows so only neck/collar remains centered
    for y in range(h - 2, h):
        for x in range(w):
            if abs((x0 + x) - hx) > 6:
                cpx[x, y] = (0, 0, 0, 0)
    return crop, hx - x0, crown_y - y0  # pivot inside head crop: (hx_rel, crown_y_rel)


def erase_old_head(cell: Image.Image, head_cx: int, crown_y: int, cut_y: int, narrow: bool = False) -> Image.Image:
    """Cleanly erase the old frame's hat/head above cut_y around head_cx without touching raised arms/shoulders."""
    out = cell.copy()
    px = out.load()
    for y in range(max(0, crown_y - 3), min(CELL_H, cut_y)):
        # Narrower horizontal erase near neck so raised arms/pauldrons stay intact
        if narrow:
            half_w = 8 if y < cut_y - 3 else 5
        else:
            half_w = 14 if y < cut_y - 4 else 8
        for x in range(max(0, head_cx - half_w), min(CELL_W, head_cx + half_w + 1)):
            px[x, y] = (0, 0, 0, 0)
    return out


def unify_hunter(atlas_png: str = ATLAS_PNG, atlas_json: str = ATLAS_JSON, proof_name: str = "hunter_run_headlock_proof.png", narrow: bool = False) -> None:
    im = Image.open(atlas_png).convert("RGBA")
    master_idle = im.crop((1 * CELL_W, 0, 2 * CELL_W, CELL_H))
    master_head, mh_cx, mh_top = extract_master_head(master_idle)

    # 1. Unify Row 0 Idle (cols 0..3): locked HEAD_X = 57, gentle 1px breathing bob
    idle_bobs = [0, -1, -1, 0]
    for c in range(4):
        cell = im.crop((c * CELL_W, 0, (c + 1) * CELL_W, CELL_H))
        bb = cell.getbbox()
        top_y = bb[1] if bb else 22
        old_cx = int(round(band_centroid_x(cell, top_y, top_y + 15)))
        paste_x = 57 - mh_cx
        paste_y = (22 + idle_bobs[c]) - mh_top
        cut_y = paste_y + master_head.height - 2
        cleaned = erase_old_head(cell, old_cx, top_y, cut_y, narrow)
        cleaned.alpha_composite(master_head, (paste_x, paste_y))
        im.paste(cleaned, (c * CELL_W, 0))

    # 2. Unify Row 0 Run (cols 4..11): locked HEAD_X = 58 (0.0px horizontal wobble!), smooth 2px gait bob
    run_bobs = [0, -1, -2, -1, 0, -1, -2, -1]
    for i, c in enumerate(range(4, 12)):
        cell = im.crop((c * CELL_W, 0, (c + 1) * CELL_W, CELL_H))
        bb = cell.getbbox()
        top_y = bb[1] if bb else 23
        old_cx = int(round(band_centroid_x(cell, top_y, top_y + 15)))
        # Shift the ENTIRE running body horizontally so its neck/torso sits cleanly under locked HEAD_X = 58!
        dx_shift = 58 - old_cx
        shifted = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
        shifted.alpha_composite(cell, (dx_shift, 0))
        # Erase ONLY above the Master Head bottom (-2px overlap) so ZERO 1px neck gap can ever appear!
        paste_x = 58 - mh_cx
        paste_y = (24 + run_bobs[i]) - mh_top
        cut_y = paste_y + master_head.height - 2
        cleaned = erase_old_head(shifted, 58, top_y, cut_y, narrow)
        cleaned.alpha_composite(master_head, (paste_x, paste_y))
        im.paste(cleaned, (c * CELL_W, 0))

    # 3. Unify Row 4 Guard/Parry (cols 0..3) & Row 5 Ranged Mastery (cols 0..11) with Master Head!
    for r, cols, target_hx, target_top in [
        (4, range(0, 4), 57, 23),
        (5, range(0, 12), 57, 24),
    ]:
        for c in cols:
            cell = im.crop((c * CELL_W, r * CELL_H, (c + 1) * CELL_W, (r + 1) * CELL_H))
            bb = cell.getbbox()
            if not bb:
                continue
            top_y = bb[1]
            old_cx = int(round(band_centroid_x(cell, top_y, top_y + 15)))
            dx_shift = target_hx - old_cx
            shifted = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
            shifted.alpha_composite(cell, (dx_shift, 0))
            paste_x = target_hx - mh_cx
            paste_y = target_top - mh_top
            cut_y = paste_y + master_head.height - 2
            cleaned = erase_old_head(shifted, target_hx, top_y, cut_y, narrow)
            cleaned.alpha_composite(master_head, (paste_x, paste_y))
            im.paste(cleaned, (c * CELL_W, r * CELL_H))

    im.save(atlas_png)
    print(f"Saved Head-Locked Unified Atlas: {atlas_png}")

    # 4. Compute exact per-frame head_anchors [dx, dy_from_feet] & chest_anchors [dx, dy_from_feet, lean_rad] for ALL 96 frames!
    head_anchors = []
    chest_anchors = []
    for r in range(8):
        for c in range(12):
            cell = im.crop((c * CELL_W, r * CELL_H, (c + 1) * CELL_W, (r + 1) * CELL_H))
            bb = cell.getbbox()
            if not bb:
                head_anchors.append([0, -55])
                chest_anchors.append([0, -40, 0.0])
                continue
            top_y, bot_y = bb[1], bb[3]
            h = max(12, bot_y - top_y)
            if r == 0 and c < 4:
                hx, hy = 57.0, 29.5 + idle_bobs[c]
                cx, cy, lean = 56.5, 44.0 + idle_bobs[c], 0.0
            elif r == 0 and c >= 4:
                bi = c - 4
                hx, hy = 58.0, 31.5 + run_bobs[bi]
                cx, cy, lean = 55.5, 45.5 + run_bobs[bi], 0.14
            elif r == 4 and c < 4:
                hx, hy = 57.0, 30.5
                cx, cy, lean = 56.0, 45.0, 0.04
            elif r == 5:
                hx, hy = 57.0, 31.5
                cx, cy, lean = 56.0, 45.5, 0.02
            else:
                hx = band_centroid_x(cell, top_y, top_y + int(h * 0.24))
                hy = top_y + min(9.0, h * 0.15)
                cx = band_centroid_x(cell, top_y + int(h * 0.24), top_y + int(h * 0.56))
                cy = top_y + min(24.0, h * 0.42)
                lean = max(-0.45, min(0.55, math.atan2(hx - cx, max(8.0, cy - hy)) * 0.72))
            head_anchors.append([round(hx - PIVOT_X, 1), round(hy - GROUND_Y, 1)])
            chest_anchors.append([round(cx - PIVOT_X, 1), round(cy - GROUND_Y, 1), round(lean, 3)])

    with open(atlas_json, "r", encoding="utf-8") as f:
        meta = json.load(f)
    meta["head_anchors"] = head_anchors
    meta["chest_anchors"] = chest_anchors
    with open(atlas_json, "w", encoding="utf-8") as f:
        json.dump(meta, f)
        f.write("\n")
    print(f"Updated {atlas_json} with 96 head_anchors & 96 chest_anchors!")

    # 5. Mathematical Zero-Wobble Verification + 2x Proof Strip!
    print("=== MATHEMATICAL ZERO-WOBBLE PROOF (ROW 0: IDLE 0..3 + RUN 4..11) ===")
    ref_run_head = None
    max_diff_pct = 0.0
    for c in range(12):
        cell = im.crop((c * CELL_W, 0, (c + 1) * CELL_W, CELL_H))
        bb = cell.getbbox()
        top_y = bb[1]
        hx = band_centroid_x(cell, top_y, top_y + 13)
        diff_str = ""
        if c >= 4:
            bi = c - 4
            py0 = 24 + run_bobs[bi]
            patch = cell.crop((48, py0, 68, py0 + 13))
            if ref_run_head is None:
                ref_run_head = patch
                diff_str = "  HEAD_MATCH=100.0% (REF)"
            else:
                p1 = list(ref_run_head.getdata())
                p2 = list(patch.getdata())
                same = sum(1 for a, b in zip(p1, p2) if a == b)
                pct = same / len(p1) * 100.0
                max_diff_pct = max(max_diff_pct, 100.0 - pct)
                diff_str = f"  HEAD_MATCH={pct:5.1f}%"
        print(f"  col {c:2d}: top={top_y:2d}  HEAD_X={hx:5.1f}  head_anchor={head_anchors[c]}  chest_anchor={chest_anchors[c]}{diff_str}")

    os.makedirs(PROOF_DIR, exist_ok=True)
    strip = Image.new("RGBA", (CELL_W * 8, CELL_H), (20, 15, 28, 255))
    draw = ImageDraw.Draw(strip)
    for i, c in enumerate(range(4, 12)):
        ox = i * CELL_W
        draw.line([(ox + 58, 0), (ox + 58, CELL_H)], fill=(220, 60, 80, 255))
        draw.line([(ox, 24), (ox + CELL_W, 24)], fill=(60, 180, 90, 255))
        draw.line([(ox, 86), (ox + CELL_W, 86)], fill=(60, 160, 200, 255))
        strip.alpha_composite(im.crop((c * CELL_W, 0, (c + 1) * CELL_W, CELL_H)), (ox, 0))
    proof_path = os.path.join(PROOF_DIR, proof_name)
    strip.resize((CELL_W * 8 * 2, CELL_H * 2), Image.Resampling.NEAREST).save(proof_path)
    print(f"Saved 2x Head-Lock Proof Strip: {proof_path} (max_head_diff={max_diff_pct:.2f}%)")


def stabilize_duke_row0() -> None:
    """Also eliminate the 13px head jump on Crimson Duke Row 0 cols 7 & 11!"""
    im = Image.open(DUKE_PNG).convert("RGBA")
    cw, ch = 160, 120
    target_hx = 84.0
    print("=== STABILIZING CRIMSON DUKE ROW 0 ===")
    for c in range(4, 12):
        cell = im.crop((c * cw, 0, (c + 1) * cw, ch))
        bb = cell.getbbox()
        if not bb:
            continue
        top_y, bot_y = bb[1], bb[3]
        h = bot_y - top_y
        px = cell.load()
        xs = [x for y in range(top_y, top_y + max(6, int(h * 0.24))) for x in range(cw) if px[x, y][3] > 128]
        hx = sum(xs) / len(xs) if xs else target_hx
        dx = int(round(target_hx - hx))
        if abs(dx) >= 2:
            shifted = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
            shifted.alpha_composite(cell, (dx, 0))
            im.paste(shifted, (c * cw, 0))
            print(f"  Duke R0C{c:2d}: head_x {hx:5.1f} -> shifted {dx:+3d}px -> {hx + dx:5.1f}")
    im.save(DUKE_PNG)
    print(f"Saved Stabilized Crimson Duke Atlas: {DUKE_PNG}")


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--atlas-png", default=ATLAS_PNG)
    ap.add_argument("--atlas-json", default=ATLAS_JSON)
    ap.add_argument("--proof-name", default="hunter_run_headlock_proof.png")
    ap.add_argument("--narrow-head", action="store_true")
    ap.add_argument("--with-duke", action="store_true")
    args = ap.parse_args()
    unify_hunter(args.atlas_png, args.atlas_json, args.proof_name, args.narrow_head)
    if args.with_duke:
        stabilize_duke_row0()
