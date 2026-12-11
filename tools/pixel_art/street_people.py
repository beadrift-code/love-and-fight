"""Cut transparent character masters and align frames to a shared foot baseline."""
from functools import lru_cache
from pathlib import Path

from PIL import Image

MASTERS = Path(__file__).with_name("masters")


def read_pose_rows(file, columns, bounds):
    with Image.open(MASTERS / file) as source:
        image = source.convert("RGBA")
    rows = []
    for top, bottom in zip(bounds, bounds[1:]):
        poses = []
        for col in range(columns):
            pose = image.crop((col*image.width//columns, top, (col+1)*image.width//columns, bottom))
            silhouette = pose.getchannel("A").point(lambda value: 255 if value >= 175 else 0)
            poses.append(pose.crop(silhouette.getbbox()))
        rows.append(poses)
    return rows


def register_poses(poses, height, frame_size=(50, 54), head_anchor=None):
    # Each character uses one scale and palette across standing, gait and gift frames.
    frame_width, frame_height = frame_size
    scale = min(height/poses[0].height, (frame_height-1)/max(p.height for p in poses),
                (frame_width-1)/max(p.width for p in poses))
    native = []
    palette_samples = []
    for pose in poses:
        size = (round(pose.width*scale), round(pose.height*scale))
        frame = pose.resize(size, Image.Resampling.LANCZOS)
        alpha = frame.getchannel("A").point(lambda value: 255 if value >= 147 else 0)
        head = alpha.crop((0, 0, size[0], round(size[1]*0.28))).getbbox()
        head_x = (head[0]+head[2]) / 2
        rgb = frame.convert("RGB")
        palette_samples.extend(pixel for pixel, opacity in zip(rgb.getdata(), alpha.getdata()) if opacity)
        native.append((rgb, alpha, head_x))

    colors = Image.new("RGB", (len(palette_samples),1))
    colors.putdata(palette_samples)
    palette = colors.quantize(colors=48, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    cells = []
    for pixels, mask, head_x in native:
        art = pixels.quantize(palette=palette, dither=Image.Dither.NONE).convert("RGBA")
        art.putalpha(mask)
        cell = Image.new("RGBA", frame_size)
        desired_anchor = frame_width/2 if head_anchor is None else head_anchor
        x = max(0, min(frame_width-art.width, round(desired_anchor-head_x)))
        cell.paste(art, (x, frame_height-mask.getbbox()[3]))
        cells.append(cell)
    return cells


@lru_cache(maxsize=1)
def trade_poses():
    return read_pose_rows("street_trades.png", 4, [0, 280, 560, 841, 1121, 1402])
