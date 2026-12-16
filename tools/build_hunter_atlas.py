#!/usr/bin/env python3
"""Build the unified 96-frame native pixel-art atlas for the Gothic Demon Hunter protagonist
from the 8 studio-grade 4x3 chroma-keyed empty-handed animation sheets.

Outputs:
  - assets/sprites/characters/hunter_gothic_atlas.png  (12x8 grid of 112x96 cells = 1344x768)
  - assets/sprites/characters/hunter_gothic_atlas.json (clips + per-frame weapon grip sockets)
  - Optional dark-velvet review gallery images in --preview-dir
"""
import argparse
import json
import math
import os
from collections import deque
from PIL import Image

CELL_W = 112
CELL_H = 96
PIVOT_X = 56
GROUND_Y = 86
TARGET_STAND_H = 64.0  # 64px vs 88px Crimson Duke -> heroic Bloodborne/Castlevania scale!

# Airborne frames (sheet_idx, frame_idx_0_to_11) centered vertically
AIRBORNE_FRAMES = {
    (4, 4), (4, 5),                                           # Sheet 5: roll dive & mid-roll tuck
    (6, 0), (6, 1), (6, 2), (6, 4), (6, 5), (6, 6), (6, 7),  # Sheet 7: aerial jump/fall/slash/pogo/plunge
    (6, 8), (6, 9), (6, 10), (6, 11),                         # Sheet 7: grapple & vault
}

# Per-frame weapon grip socket [dx, dy_from_feet, angle_deg] calibrated pixel-by-pixel against hunter_gothic_atlas.png!
# dx > 0 is forward (right), dy < 0 is up from ground line.
SOCKETS_DEG = [
    # Row 0: Idle (0..3) + Unified 8-Frame Run (4..11)
    [[13,-34,26],[13,-34,24],[13,-34,24],[13,-34,26],
     [21,-45,-10],[18,-36,22],[18,-37,22],[23,-45,-12],
     [21,-44,-10],[18,-36,22],[18,-37,22],[23,-45,-12]],
    # Row 1: Blade 3-Hit Combo (0..3 overhead, 4..7 rising uppercut, 8..11 heavy horizontal)
    [[-10,-56,-145],[19,-35,20],[22,-23,42],[16,-34,22],
     [8,-22,68],[17,-41,-15],[14,-56,-76],[15,-40,-30],
     [-17,-40,-155],[29,-43,0],[23,-30,28],[16,-38,-24]],
    # Row 2: Iaido (0..3) + Linear Spear Thrust (4..7) + Upward Spear & Jab (8..11)
    [[-10,-34,-160],[-6,-28,-168],[26,-31,4],[18,-38,-25],
     [16,-42,-5],[29,-42,0],[29,-41,0],[18,-38,-15],
     [18,-42,-42],[24,-55,-45],[24,-40,0],[17,-38,-20]],
    # Row 3: Heavy Overhead Slam (0..4) + Whirlwind (5..7) + Kick & Flail (8..11)
    [[0,-28,60],[-4,-58,-140],[-4,-58,-145],[18,-26,45],
     [14,-10,62],[-6,-35,-165],[24,-44,0],[22,-30,28],
     [14,-42,-35],[12,-42,-35],[16,-38,-25],[-8,-54,-125]],
    # Row 4: Guard/Parry (0..3) + Roll/Backstep (4..7) + Hurt & Execution (8..11)
    [[15,-49,-58],[18,-45,0],[15,-44,-45],[22,-42,-12],
     [18,-24,25],[8,-24,45],[14,-26,20],[16,-30,15],
     [12,-35,25],[15,-34,20],[16,-32,15],[29,-44,0]],
    # Row 5: Ranged Mastery — Bow riser on front hand (0..3), Crossbow/Gun trigger on rear hand (4..11)
    [[21,-40,0],[23,-47,0],[21,-52,-28],[21,-46,-6],
     [7,-47,0],[6,-48,-24],[9,-44,24],[6,-49,-14],
     [8,-50,-28],[8,-34,20],[10,-38,10],[8,-47,0]],
    # Row 6: Aerial Jump/Fall (0..3) + Air Slash/Pogo/Plunge (4..7) + Grapple (8..11)
    [[14,-52,-35],[15,-48,-22],[16,-44,12],[14,-30,22],
     [-10,-54,-135],[21,-34,24],[10,-28,85],[16,-18,88],
     [18,-50,-40],[22,-52,-42],[12,-58,-85],[12,-30,24]],
    # Row 7: Search/Loot (0..2) + Heal (3..5) + Throw (6..7) + Torch/Pick/Social (8..11)
    [[12,-20,45],[16,-22,30],[14,-24,15],[12,-36,15],
     [12,-52,-10],[12,-36,15],[-14,-46,-145],[24,-34,15],
     [20,-47,-18],[4,-58,-125],[12,-34,22],[18,-34,10]],
]


def chroma_key_despill(img: Image.Image) -> Image.Image:
    src = img.convert("RGBA")
    w, h = src.size
    px = src.load()
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    opx = out.load()
    for y in range(h):
        for x in range(w):
            r, g, b, _ = px[x, y]
            rb_max = max(r, b)
            g_excess = g - rb_max
            if g > 108 and g_excess > 34:
                opx[x, y] = (0, 0, 0, 0)
            elif g > 64 and g_excess > 14:
                alpha = int(max(0, min(255, (34 - g_excess) / 20.0 * 255)))
                new_g = min(g, int(r * 0.65 + b * 0.35))
                opx[x, y] = (r, new_g, b, alpha)
            else:
                if g > r and g > b:
                    new_g = min(g, int(r * 0.72 + b * 0.28))
                elif g > rb_max - 4 and r > 55:
                    new_g = min(g, int(r * 0.76 + b * 0.24))
                else:
                    new_g = g
                opx[x, y] = (r, new_g, b, 255)
    return out


def extract_12_cells(keyed: Image.Image) -> list[Image.Image]:
    w, h = keyed.size
    cw, ch = w / 4.0, h / 3.0
    mw, mh = w // 2, h // 2
    mask_img = keyed.getchannel("A").resize((mw, mh), Image.Resampling.BILINEAR)
    mpx = mask_img.load()

    visited = bytearray(mw * mh)
    cell_pixels = [set() for _ in range(12)]
    cell_centers = [((c + 0.5) * cw / 2.0, (r + 0.5) * ch / 2.0) for r in range(3) for c in range(4)]

    for y in range(mh):
        row_off = y * mw
        for x in range(mw):
            if visited[row_off + x] or mpx[x, y] <= 40:
                continue
            q = deque([(x, y)])
            visited[row_off + x] = 1
            comp = []
            sx = 0.0
            sy = 0.0
            while q:
                cx, cy = q.popleft()
                comp.append((cx, cy))
                sx += cx
                sy += cy
                for nx, ny in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)):
                    if 0 <= nx < mw and 0 <= ny < mh:
                        idx = ny * mw + nx
                        if not visited[idx] and mpx[nx, ny] > 40:
                            visited[idx] = 1
                            q.append((nx, ny))
            if len(comp) < 8:
                continue
            mx = sx / len(comp)
            my = sy / len(comp)
            best_cell = min(range(12), key=lambda ci: (mx - cell_centers[ci][0]) ** 2 + (my - cell_centers[ci][1]) ** 2)
            cell_pixels[best_cell].update(comp)

    kpx = keyed.load()
    cells = []
    for ci in range(12):
        pts = cell_pixels[ci]
        if not pts:
            r, c = divmod(ci, 4)
            cells.append(keyed.crop((int(c * cw), int(r * ch), int((c + 1) * cw), int((r + 1) * ch))))
            continue
        xs = [p[0] for p in pts]
        ys = [p[1] for p in pts]
        x0 = max(0, min(xs) * 2 - 2)
        y0 = max(0, min(ys) * 2 - 2)
        x1 = min(w, max(xs) * 2 + 4)
        y1 = min(h, max(ys) * 2 + 4)
        crop = Image.new("RGBA", (x1 - x0, y1 - y0), (0, 0, 0, 0))
        cpx = crop.load()
        for py in range(y0, y1):
            my_i = min(mh - 1, py // 2)
            for px_i in range(x0, x1):
                mx_i = min(mw - 1, px_i // 2)
                if (mx_i, my_i) in pts or (mx_i + 1, my_i) in pts or (mx_i - 1, my_i) in pts or (mx_i, my_i + 1) in pts or (mx_i, my_i - 1) in pts:
                    val = kpx[px_i, py]
                    if val[3] > 0:
                        cpx[px_i - x0, py - y0] = val
        bbox = crop.getbbox()
        cells.append(crop.crop(bbox) if bbox else crop)
    return cells


def pack_cell(sprite: Image.Image, scale: float, airborne: bool, row_idx: int = -1, col_idx: int = -1) -> Image.Image:
    # For Row 0 (Idle + Run), normalize per-frame height gently so the character never grows/shrinks mid-stride
    eff_scale = scale
    if row_idx == 0:
        if col_idx < 4:
            # Idle breathing: keep exact consistent 63-64px standing height
            eff_scale = (TARGET_STAND_H - (0.5 if col_idx in (0, 3) else 0.0)) / max(1.0, float(sprite.height))
        else:
            # Run cycle: subtle authentic 2px vertical bob (slightly taller on passing/push-off)
            target_run_h = 62.5 if col_idx in (6, 7, 10, 11) else 61.0
            eff_scale = target_run_h / max(1.0, float(sprite.height))

    sw = max(1, int(round(sprite.width * eff_scale)))
    sh = max(1, int(round(sprite.height * eff_scale)))
    if sw > CELL_W - 4 or sh > CELL_H - 4:
        fit = min((CELL_W - 4) / sw, (CELL_H - 4) / sh)
        sw = max(1, int(round(sw * fit)))
        sh = max(1, int(round(sh * fit)))

    small = sprite.resize((sw, sh), Image.Resampling.LANCZOS)
    spx = small.load()
    # Anchor horizontally on HEAD + UPPER-TORSO (0.04*sh .. 0.34*sh) so flowing coat tails
    # NEVER drag the character's center-of-mass back and forth across frames!
    head_sum_x = 0.0
    head_sum_w = 0.0
    torso_sum_x = 0.0
    torso_sum_w = 0.0
    bottom_y = 0
    for y in range(sh):
        row_xs = []
        for x in range(sw):
            r, g, b, a = spx[x, y]
            if a < 135:
                spx[x, y] = (0, 0, 0, 0)
            else:
                if g > r and g > b:
                    g = int(r * 0.70 + b * 0.30)
                spx[x, y] = (r, g, b, 255)
                row_xs.append(x)
                if y > bottom_y:
                    bottom_y = y
        if row_xs:
            # Use midpoint of head/upper-body silhouette (robust against hat brim asymmetry)
            cx = 0.5 * (row_xs[0] + row_xs[-1])
            w_px = float(len(row_xs))
            if 0.04 * sh <= y <= 0.26 * sh:
                head_sum_x += cx * w_px
                head_sum_w += w_px
            if 0.14 * sh <= y <= 0.42 * sh:
                torso_sum_x += cx * min(18.0, w_px)
                torso_sum_w += min(18.0, w_px)

    if row_idx == 0:
        # Lock head_x rock-steady across Idle and Run! (Run leans just +2px forward vs Idle)
        anchor_x = int(round(head_sum_x / head_sum_w)) if head_sum_w > 0 else sw // 2
        target_pivot_x = PIVOT_X if col_idx < 4 else (PIVOT_X + 2)
    elif row_idx in (5, 7):
        # Standing ranged aim / interactions: lock head+upper-torso steady
        anchor_x = int(round(head_sum_x / head_sum_w)) if head_sum_w > 0 else sw // 2
        target_pivot_x = PIVOT_X + 1
    else:
        # Dynamic combat/roll/aerial rows: anchor on upper torso so lunges still feel expressive
        anchor_x = int(round(torso_sum_x / torso_sum_w)) if torso_sum_w > 0 else sw // 2
        target_pivot_x = PIVOT_X

    dest_x = max(2, min(CELL_W - sw - 2, target_pivot_x - anchor_x))
    if airborne:
        dest_y = max(2, min(CELL_H - sh - 2, (CELL_H - sh) // 2 - 2))
    else:
        bob_lift = 2 if (row_idx == 0 and col_idx in (7, 11)) else (1 if (row_idx == 0 and col_idx in (6, 10)) else 0)
        dest_y = max(2, min(CELL_H - sh - 2, GROUND_Y - (bottom_y + 1) - bob_lift))

    cell = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
    cell.alpha_composite(small, (dest_x, dest_y))
    return cell


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--sheets", nargs=8, required=True)
    ap.add_argument("--out-dir", required=True)
    ap.add_argument("--prefix", default="hunter_gothic_atlas")
    ap.add_argument("--preview-dir", default="")
    args = ap.parse_args()

    all_raw_cells = []
    keyed_sheets = []
    for si, path in enumerate(args.sheets):
        print(f"[{si+1}/8] Keying & slicing {os.path.basename(path)}...")
        keyed = chroma_key_despill(Image.open(path))
        keyed_sheets.append(keyed)
        all_raw_cells.append(extract_12_cells(keyed))

    idle_heights = [c.height for c in all_raw_cells[0][:4]]
    ref_h = sorted(idle_heights)[len(idle_heights) // 2]
    scale = TARGET_STAND_H / float(ref_h)
    print(f"Calibrated Hunter standing height={ref_h}px -> scale={scale:.4f} (target {TARGET_STAND_H}px)")

    atlas = Image.new("RGBA", (CELL_W * 12, CELL_H * 8), (0, 0, 0, 0))
    for si in range(8):
        for fi in range(12):
            packed = pack_cell(all_raw_cells[si][fi], scale, (si, fi) in AIRBORNE_FRAMES, si, fi)
            atlas.alpha_composite(packed, (fi * CELL_W, si * CELL_H))

    os.makedirs(args.out_dir, exist_ok=True)
    atlas_png = os.path.join(args.out_dir, f"{args.prefix}.png")
    atlas_json = os.path.join(args.out_dir, f"{args.prefix}.json")
    atlas.save(atlas_png)

    sockets = []
    for row in SOCKETS_DEG:
        for dx, dy, deg in row:
            sockets.append([dx, dy, round(math.radians(deg), 3)])

    meta = {
        "cell": [CELL_W, CELL_H],
        "grid": [12, 8],
        "pivot": [PIVOT_X, GROUND_Y],
        "sockets": sockets,
    }
    with open(atlas_json, "w", encoding="utf-8") as f:
        json.dump(meta, f)
        f.write("\n")
    print(f"Saved Hunter 96-frame atlas: {atlas_png} ({atlas.size})")

    if args.preview_dir:
        os.makedirs(args.preview_dir, exist_ok=True)
        for si, ks in enumerate(keyed_sheets):
            bg = Image.new("RGBA", ks.size, (20, 14, 28, 255))
            bg.alpha_composite(ks, (0, 0))
            bg.save(os.path.join(args.preview_dir, f"sheet_{si+1}_clean.png"))
        bg_atlas = Image.new("RGBA", atlas.size, (20, 14, 28, 255))
        bpx = bg_atlas.load()
        for r in range(8):
            y_line = r * CELL_H + GROUND_Y
            for x in range(0, atlas.width, 2):
                bpx[x, y_line] = (62, 42, 74, 255)
        bg_atlas.alpha_composite(atlas, (0, 0))
        bg_atlas.save(os.path.join(args.preview_dir, "atlas_96frames_aligned.png"))
        print(f"Saved Hunter 96-frame previews to {args.preview_dir}")


if __name__ == "__main__":
    main()
