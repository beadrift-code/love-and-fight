"""Native-size equipment masters. The in-world grip is (5, 11); inventory art is fitted independently."""
import json
from pathlib import Path
from PIL import Image
from . import armoury, held_illustrations, inventory_art, tailor
from .canvas import Canvas, strip, save, gem, INK, PARCH, BRASS, OAK, ICE

if "." in __package__:
    from ..build_hunter_art import STRIDES, OFFSETS, body_layer
else:
    from build_hunter_art import STRIDES, OFFSETS, body_layer

TIERS = [
    ("#50444a","#927565","#d3ac82"), ("#3f5555","#788e83","#c3cbb0"),
    ("#394e64","#748c9c","#c3cdd2"), ("#51425e","#897397","#d2b3cc"),
    ("#62484a","#b58656","#f3d394"), ("#4c3447","#99505e","#e8a19c"),
]
KINDS = ("shortbow","longbow","crossbow","matchlock","handcannon","sword","blade","dagger","axe","spear","mace","flail","shield","staff","pick")


ART = json.loads((Path(__file__).resolve().parents[2] / "scripts/data/equipment_art.json").read_text())


def weapon(kind,tier,identity="",released=False,draw_ratio=1.0):
    item = identity or held_illustrations.FRAMES[kind][tier-1]
    if item:
        tip = next((pose["tip"] for pose in ART["held"].get(kind, []) if pose["id"] == item), None)
        return held_illustrations.frame(item, kind, tip, released, draw_ratio=draw_ratio)
    c=Canvas(30,23)
    colors=TIERS[tier-1]
    shade,metal,light=colors
    if kind in ("shortbow","longbow"):
        armoury.bow(c,kind,tier,identity,colors,released,draw_ratio)
    elif kind in ("crossbow","matchlock","handcannon"):
        armoury.crosspiece(c,kind,tier,identity,colors)
    elif kind=="shield":
        armoury.guard(c,tier,colors)
    else:
        length=25 if kind in ("spear","staff") else (10 if kind in ("sword","blade","dagger") else 20)
        c.line(INK,(1,12),(length,10),width=3)
        c.line(OAK,(2,11),(length-1,10),width=2)
        c.line(BRASS,(3,11),(6,11))
        if kind in ("sword","blade","dagger"):
            armoury.blade(c,kind,tier,colors)
        elif kind in ("axe","spear","flail","mace"):
            armoury.weighted(c,kind,tier,colors)
        elif kind=="pick":
            c.poly(metal,(17,7),(20,3),(23,2),(21,6),(20,10),(23,14),(24,17),(20,15),(17,12),edge=INK)
            c.line(light,(18,8),(20,5),(22,3)); c.box(BRASS,(17,9,20,11))
            if tier>=4:
                c.poly(metal,(15,8),(14,6),(13,1),(16,2),(20,6),(19,9),edge=INK)
                c.line(ICE,(14,2),(17,5)); c.dot(PARCH,(20,4))
        else:
            c.line(BRASS,(18,10),(21,6),(25,5)); c.line(BRASS,(18,10),(22,13),(25,12))
            gem(c,24,9,4,metal,light)
            if tier>=5: c.line(light,(20,8),(21,4),(24,2)); c.dot(ICE,(25,2))
    return c.im


def fitted(pic, size, vertical=False):
    if vertical: pic=pic.transpose(Image.Transpose.ROTATE_90)
    pic=pic.crop(pic.getbbox())
    w,h=size; ratio=min((w-2)/pic.width,(h-2)/pic.height)
    pic=pic.resize((max(1,round(pic.width*ratio)),max(1,round(pic.height*ratio))),Image.Resampling.NEAREST)
    out=Image.new("RGBA",size); out.paste(pic,((w-pic.width)//2,(h-pic.height)//2)); return out


def weapon_icon(pic,kind):
    upright=kind in ("sword","blade","axe","flail","mace","spear","longbow","shortbow")
    size=(12,22) if upright else ((13,15) if kind in ("shield","dagger") else (22,12))
    return fitted(pic,size,upright and kind not in ("longbow","shortbow"))


def build_wardrobe():
    # Keep the frame coordinates consumed by CharacterRig, including saved equipment rows.
    sprites = Path(__file__).resolve().parents[2] / "assets/sprites/characters"
    for slot, ids in ART["wear"].items():
        atlas = Image.new("RGBA", (40*len(OFFSETS),48*len(ids)))
        for row, identity in enumerate(ids):
            pattern = tailor.WearPattern()
            if slot == "helmet" and identity != "helm_leather":
                tailor.helmet(pattern, identity, tailor.DRESS[slot][row])
            elif slot == "armor" and identity != "arm_hunter_coat":
                tailor.chest(pattern,row)
            for i, (dx,dy) in enumerate(OFFSETS):
                if identity in ("helm_leather","arm_hunter_coat"):
                    cell = body_layer(i,3 if slot == "helmet" else 2)
                elif slot == "legs":
                    leg = tailor.WearPattern()
                    tailor.legwear(leg,row,STRIDES[i])
                    cell = leg.surface.im
                else:
                    cell = Image.new("RGBA",(40,48))
                    cell.paste(pattern.surface.im,(2*dx,2*dy))
                atlas.paste(cell,(40*i,48*row))
        atlas.save(sprites / f"worn_{slot}.png")
    strip([tailor.arm(row) for row in range(len(ART["wear"]["armor"]))]).save(sprites / "worn_sleeves.png")
    for slot in ("bag","rig"):
        atlas = Image.new("RGBA",(40*len(OFFSETS),6*48))
        for tier in range(1,7):
            pattern = tailor.WearPattern()
            tailor.load_carriage(pattern,slot,tier)
            for i,(dx,dy) in enumerate(OFFSETS):
                cell = Image.new("RGBA",(40,48))
                cell.paste(pattern.surface.im,(2*dx,2*dy))
                atlas.paste(cell,(i*40,(tier-1)*48))
        atlas.save(sprites / f"worn_{slot}.png")


def build():
    from . import expedition, workshop_parts
    workshop_parts.build()
    expedition.build()
    build_held_weapons()
    build_wardrobe()


def build_held_weapons():
    illustrated_icons = {filename for filename, _ in inventory_art.illustrations().values()}
    for kind in KINDS:
        frames=[weapon(kind,t) for t in range(1,7)]
        if kind not in ("pick","staff"):
            for tier,pic in enumerate(frames,1):
                legacy_name = f"ico_{kind}_t{tier}"
                if legacy_name not in illustrated_icons:
                    save(weapon_icon(pic,kind),f"items/{legacy_name}.png")
        for spec in ART["held"].get(kind,[]):
            pic=weapon(kind,spec["tier"],spec["id"])
            frames.append(pic)
        sheet=strip(frames)
        if kind in ("shortbow","longbow"):
            # Keep row 1 for the release frame. The other rows follow actual draw progress.
            slots = [(t, "") for t in range(1, 7)]
            slots += [(spec["tier"], spec["id"]) for spec in ART["held"].get(kind, [])]
            bow_sheet = Image.new("RGBA", (sheet.width, sheet.height * 4))
            for row, (released, ratio) in enumerate(((False, 0.0), (True, 0.0), (False, 0.5), (False, 1.0))):
                poses = [weapon(kind, tier, item, released, ratio) for tier, item in slots]
                bow_sheet.paste(strip(poses), (0, row * sheet.height))
            sheet = bow_sheet
        elif kind == "flail":
            flail_sheet = Image.new("RGBA", (sheet.width, sheet.height * 2))
            flail_sheet.paste(sheet)
            for index, pic in enumerate(frames):
                handle = pic.crop((0, 0, 12, pic.height))
                flail_sheet.paste(handle, (index * pic.width, sheet.height))
            sheet = flail_sheet
        save(sheet,f"characters/held_{kind}.png")
