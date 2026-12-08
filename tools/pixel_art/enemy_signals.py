"""Native two-world-pixel cues for committed enemy attacks in the dark mine."""
from PIL import Image, ImageDraw

from .canvas import SPRITES, INK


def build():
    # Rows match EnemyAttackCue.Mark. The last column is the locked, open shape.
    palette = [
        ("#a46761", "#e8a989"), ("#917d9b", "#e1cad9"), ("#739875", "#d6e3a4"),
        ("#ad644c", "#ffca81"), ("#946588", "#e4b1c9"), ("#ad6173", "#f2c1bc"),
        ("#8e7099", "#dec6e5"), ("#be9458", "#ffeab0"), ("#858397", "#ead7ae"),
        ("#99718f", "#e8bdd9"), ("#998873", "#e5d4ac"),
    ]
    cell = 15
    sheet = Image.new("RGBA", (cell * 4, cell * len(palette)))
    for row, (mid, light) in enumerate(palette):
        for k in range(4):
            tile = Image.new("RGBA", (cell, cell))
            d = ImageDraw.Draw(tile)
            def stroke(points, color=light):
                d.line(points, fill=INK, width=3)
                d.line(points, fill=color)
            n = 2 + k
            if row == 0:  # Two half-brackets close on the bolt axis.
                stroke([(5-k//2,7-n),(7,6),(5-k//2,7+n)], mid)
                stroke([(9,5),(11,7),(9,9)])
            elif row == 1:
                stroke([(7-n,7),(7,7-n),(7+n,7),(7,7+n),(7-n,7)], mid)
                stroke([(7,5),(9,7),(7,9)])
            elif row == 2:
                for x,y in [(4,8),(8,5),(10,9)]:
                    d.ellipse((x-1,y-1-k//2,x+1+k//2,y+1), fill=mid, outline=INK)
                    d.point((x,y-1), fill=light)
            elif row == 3:
                stroke([(3,10),(6,9),(8+k,6)], mid)
                stroke([(7,10),(10,9),(12,7)])
                d.point((8,6-k), fill=light)
            elif row == 4:
                stroke([(3,10),(6,9),(9+k,4)])
                stroke([(5,7),(7,9)], mid)
            elif row == 5:
                stroke([(5,4-k//2),(8,5),(10,7),(9,9),(5,10+k//2)], mid)
                stroke([(8,5),(10,7),(9,9)])
            elif row == 6:
                stroke([(4,10+k//2),(7,7),(9,3)], mid)
                stroke([(7,11),(9,8),(11,5-k//2)])
            elif row == 7:
                stroke([(8,2),(5,7),(9,6),(6,10+k)])
            elif row == 8:
                stroke([(4,4),(9,4),(11,7),(9,10),(4,10)], mid)
                stroke([(6,7),(9+k//2,7)])
            elif row == 9:
                stroke([(4,8),(4,5),(7,3),(10,5)], mid)
                stroke([(10,6),(10,9),(7,11),(5,10)])
                d.point((7,7),fill=light)
            else:
                stroke([(2,10),(5,8),(6+k//2,5)], mid)
                stroke([(8,11),(10,10),(12,8)])
            sheet.paste(tile, (k*cell,row*cell))
    sheet.resize((sheet.width*2,sheet.height*2),Image.Resampling.NEAREST).save(SPRITES.parent/"vfx"/"enemy_cast_marks.png")
