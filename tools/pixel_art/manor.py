"""Register transparent manor art to a shared 50 × 54 foot-anchored frame."""
from PIL import Image
from .canvas import SPRITES
from .estate import MASTERS, finish_sprite


def cut(sheet, bounds):
    image = sheet.crop(bounds)
    alpha = image.getchannel("A").point(lambda a: 255 if a >= 128 else 0)
    return image.crop(alpha.getbbox())


def people(name, rows, heights):
    source = Image.open(MASTERS / f"{name}.png").convert("RGBA")
    sheet = Image.new("RGBA", (200, 54 * len(heights)))
    for row, height in enumerate(heights):
        frames = [cut(source, (col*source.width//4, rows[row],
                               (col+1)*source.width//4, rows[row+1])) for col in range(4)]
        scale = min(height / frames[0].height, 48 / max(i.width for i in frames))
        for col, img in enumerate(frames):
            size = (round(img.width*scale),min(53,round(img.height*scale)))
            frame = finish_sprite(img.resize(size, Image.Resampling.LANCZOS), 100)
            sheet.paste(frame, (col*50+(50-frame.width)//2, (row+1)*54-frame.height))
    sheet.save(SPRITES / "characters" / f"{name}.png")


def build_directions():
    people("manor_axial", [0,262,514,775,1021,1282,1536], [50,49,50,46,50,50])
    people("manor_side_seats", [0,252,508,769,1025,1280,1536], [50,49,50,46,50,50])


def build():
    build_directions()
    people("manor_people", [0,278,526,779,1017,1271,1536], [50,49,50,46,50,50])
    people("manor_walk", [0,300,610,919,1247], [50,50,49,49])
    people("manor_resident_walk", [0,308,586,875,1199], [50,46,50,50])
    from . import manor_models
    manor_models.build()
