#!/usr/bin/env python3
"""Build the unified 72-frame native pixel-art atlas for Crimson Duke Phase 1
from the 6 studio-grade 4x3 chroma-keyed animation sheets.

Outputs:
  - assets/sprites/monsters/crimson_duke_duel_atlas.png  (12x6 grid of 160x120 cells = 1920x720)
  - assets/sprites/monsters/crimson_duke_duel_atlas.json (named animation clips & cell metadata)
  - Optional dark-velvet review gallery images in --preview-dir
"""
import argparse
import json
import os
from collections import deque
from PIL import Image

CELL_W = 160
CELL_H = 120
PIVOT_X = 80
GROUND_Y = 110  # Feet touch y=110 in each 160x120 cell
TARGET_STAND_H = 88.0  # Matches original assets/sprites/monsters/arenas/crimson_duke.png (~88px)

# Airborne frames (sheet_idx, frame_idx_0_to_11) that should be vertically centered rather than foot-grounded
AIRBORNE_FRAMES = {
    (4, 2), (4, 3), (4, 4), (4, 5), (4, 6), (4, 7), (4, 11),  # Sheet 5: rising/apex/dive/fall
    (5, 1), (5, 2), (5, 3),                                   # Sheet 6: mid-air backflip
}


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
                    new_g = min(g, int(r * 0.70 + b * 0.30))
                elif g > rb_max - 4 and r > 55:
                    new_g = min(g, int(r * 0.74 + b * 0.26))
                else:
                    new_g = g
                opx[x, y] = (r, new_g, b, 255)
    return out


def extract_12_cells(keyed: Image.Image) -> list[Image.Image]:
    """Segment 12 sprites from a 4x3 grid using connected components assigned to nearest cell center,
    so sword tips crossing cell boundaries are NEVER clipped."""
    w, h = keyed.size
    cw, ch = w / 4.0, h / 3.0
    # Work on 2x downsampled mask for fast connected components
    mw, mh = w // 2, h // 2
    mask_img = keyed.getchannel("A").resize((mw, mh), Image.Resampling.BILINEAR)
    mpx = mask_img.load()

    visited = bytearray(mw * mh)
    cell_pixels = [set() for _ in range(12)]
    cell_centers = [((c + 0.5) * cw / 2.0, (r + 0.5) * ch / 2.0) for r in range(3) for c in range(4)]

    # Flood-fill connected components on alpha > 40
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
                continue  # ignore stray JPEG specks
            mx = sx / len(comp)
            my = sy / len(comp)
            best_cell = min(range(12), key=lambda ci: (mx - cell_centers[ci][0]) ** 2 + (my - cell_centers[ci][1]) ** 2)
            cell_pixels[best_cell].update(comp)

    # Render each isolated cell crop
    kpx = keyed.load()
    cells = []
    for ci in range(12):
        pts = cell_pixels[ci]
        if not pts:
            # Fallback to uniform crop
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
        # Tight alpha bbox
        bbox = crop.getbbox()
        cells.append(crop.crop(bbox) if bbox else crop)
    return cells


def pack_cell(sprite: Image.Image, scale: float, airborne: bool) -> Image.Image:
    sw = max(1, int(round(sprite.width * scale)))
    sh = max(1, int(round(sprite.height * scale)))
    # Clamp if a huge smear/blade slightly exceeds cell bounds
    if sw > CELL_W - 4 or sh > CELL_H - 4:
        fit = min((CELL_W - 4) / sw, (CELL_H - 4) / sh)
        sw = max(1, int(round(sw * fit)))
        sh = max(1, int(round(sh * fit)))

    small = sprite.resize((sw, sh), Image.Resampling.LANCZOS)
    spx = small.load()
    # Binary pixel alpha + final green despill + weighted torso X centroid
    sum_x = 0.0
    sum_w = 0.0
    bottom_y = 0
    for y in range(sh):
        # Torso lives roughly in middle vertical band [20%..78%] — ignore ultra-thin blades/cape tips via row density
        row_xs = []
        for x in range(sw):
            r, g, b, a = spx[x, y]
            if a < 135:
                spx[x, y] = (0, 0, 0, 0)
            else:
                if g > r and g > b:
                    g = int(r * 0.68 + b * 0.32)
                spx[x, y] = (r, g, b, 255)
                row_xs.append(x)
                if y > bottom_y:
                    bottom_y = y
        if row_xs and 0.18 * sh <= y <= 0.82 * sh:
            # Weight by density around median of row so long sword tips don't pull X off-center
            med = row_xs[len(row_xs) // 2]
            weight = min(20.0, float(len(row_xs)))
            sum_x += med * weight
            sum_w += weight

    anchor_x = int(round(sum_x / sum_w)) if sum_w > 0 else sw // 2
    dest_x = PIVOT_X - anchor_x
    dest_x = max(2, min(CELL_W - sw - 2, dest_x))

    if airborne:
        dest_y = max(2, min(CELL_H - sh - 2, (CELL_H - sh) // 2 - 4))
    else:
        dest_y = GROUND_Y - (bottom_y + 1)
        dest_y = max(2, min(CELL_H - sh - 2, dest_y))

    cell = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
    cell.alpha_composite(small, (dest_x, dest_y))
    return cell


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--sheets", nargs=6, required=True, help="6 raw chroma-green sheet paths in order 1..6")
    ap.add_argument("--out-dir", required=True)
    ap.add_argument("--preview-dir", default="")
    args = ap.parse_args()

    all_raw_cells = []
    keyed_sheets = []
    for si, path in enumerate(args.sheets):
        print(f"[{si+1}/6] Chroma-keying & slicing {os.path.basename(path)}...")
        raw_img = Image.open(path)
        keyed = chroma_key_despill(raw_img)
        keyed_sheets.append(keyed)
        cells = extract_12_cells(keyed)
        all_raw_cells.append(cells)

    # Calibrate global scale from Sheet 1 Row 0 (idle standing frames 0..3) so every sheet shares 100% consistent scale!
    idle_heights = [c.height for c in all_raw_cells[0][:4]]
    ref_h = sorted(idle_heights)[len(idle_heights) // 2]
    scale = TARGET_STAND_H / float(ref_h)
    print(f"Calibrated standing height={ref_h}px -> scale={scale:.4f} (target {TARGET_STAND_H}px)")

    atlas = Image.new("RGBA", (CELL_W * 12, CELL_H * 6), (0, 0, 0, 0))
    for si in range(6):
        for fi in range(12):
            packed = pack_cell(all_raw_cells[si][fi], scale, (si, fi) in AIRBORNE_FRAMES)
            atlas.alpha_composite(packed, (fi * CELL_W, si * CELL_H))

    os.makedirs(args.out_dir, exist_ok=True)
    atlas_png = os.path.join(args.out_dir, "crimson_duke_duel_atlas.png")
    atlas_json = os.path.join(args.out_dir, "crimson_duke_duel_atlas.json")
    atlas.save(atlas_png)

    meta = {
        "cell": [CELL_W, CELL_H],
        "grid": [12, 6],
        "pivot": [PIVOT_X, GROUND_Y],
        "clips": {
            "idle":        [[0, 0], [0, 1], [0, 2], [0, 3]],
            "sprint":      [[0, 4], [0, 5], [0, 6], [0, 7]],
            "cleave_wind": [[1, 0], [1, 1], [1, 2]],
            "cleave_act":  [[1, 3], [1, 4]],
            "cleave_rec":  [[1, 5]],
            "up_wind":     [[1, 6], [1, 7]],
            "up_act":      [[1, 8], [1, 9], [1, 10]],
            "up_rec":      [[1, 11]],
            "iaido_wind":  [[2, 0], [2, 1], [2, 2]],
            "iaido_act":   [[2, 3], [2, 4]],
            "iaido_rec":   [[2, 5], [2, 6]],
            "spin_wind":   [[2, 7]],
            "spin_act":    [[2, 8], [2, 9], [2, 10]],
            "spin_rec":    [[2, 11]],
            "guard":       [[3, 0], [3, 1]],
            "deflect":     [[3, 2], [3, 3]],
            "counter_wind":[[3, 4]],
            "counter_act": [[3, 5], [3, 6]],
            "counter_rec": [[3, 7]],
            "thrust_wind": [[3, 7]],
            "thrust_act":  [[3, 8], [3, 9], [3, 10]],
            "thrust_rec":  [[3, 11]],
            "jump_rise":   [[4, 0], [4, 1], [4, 2], [4, 3]],
            "aerial_apex": [[4, 4], [4, 5]],
            "aerial_dive": [[4, 6], [4, 7]],
            "aerial_slam": [[4, 8], [4, 9], [4, 10]],
            "air_fall":    [[4, 11]],
            "backflip":    [[5, 0], [5, 1], [5, 2], [5, 3], [5, 4]],
            "stagger_hit": [[5, 5], [5, 6]],
            "kneel":       [[5, 7], [5, 8]],
            "shadow_cast": [[5, 9], [5, 10], [5, 11]],
        },
    }
    with open(atlas_json, "w", encoding="utf-8") as f:
        json.dump(meta, f, indent=2)
        f.write("\n")
    print(f"Saved atlas: {atlas_png} ({atlas.size})")

    if args.preview_dir:
        os.makedirs(args.preview_dir, exist_ok=True)
        # 1. Save 6 dark-velvet high-res clean sheet previews
        for si, ks in enumerate(keyed_sheets):
            bg = Image.new("RGBA", ks.size, (22, 14, 30, 255))
            bg.alpha_composite(ks, (0, 0))
            bg.save(os.path.join(args.preview_dir, f"sheet_{si+1}_clean.png"))
        # 2. Save aligned 72-frame native pixel atlas preview on dark gothic velvet (with subtle floor baseline ticks!)
        bg_atlas = Image.new("RGBA", atlas.size, (22, 14, 30, 255))
        bpx = bg_atlas.load()
        for r in range(6):
            y_line = r * CELL_H + GROUND_Y
            for x in range(0, atlas.width, 2):
                bpx[x, y_line] = (62, 42, 74, 255)
        bg_atlas.alpha_composite(atlas, (0, 0))
        bg_atlas.save(os.path.join(args.preview_dir, "atlas_72frames_aligned.png"))
        print(f"Saved previews to {args.preview_dir}")


if __name__ == "__main__":
    main()
