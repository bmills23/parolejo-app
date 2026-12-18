from PIL import Image, ImageDraw
import math
import os

# The repo root, whichever machine this runs on.
APP = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

S = 1024

def star_points(cx, cy, r_outer, r_inner, rotation=-90):
    pts = []
    for i in range(10):
        ang = math.radians(rotation + i * 36)
        r = r_outer if i % 2 == 0 else r_inner
        pts.append((cx + r * math.cos(ang), cy + r * math.sin(ang)))
    return pts

GREEN = (46, 125, 50, 255)        # material green 800-ish, matches app seed
WHITE = (255, 255, 255, 255)

# --- full icon (legacy/store): green rounded square, white bubble, green star
img = Image.new('RGBA', (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
d.rounded_rectangle([0, 0, S, S], radius=180, fill=GREEN)

# speech bubble: white rounded rect + tail
bx0, by0, bx1, by1 = 172, 200, 852, 700
d.rounded_rectangle([bx0, by0, bx1, by1], radius=120, fill=WHITE)
d.polygon([(340, 690), (470, 690), (300, 860)], fill=WHITE)

# verda stelo centered in bubble
cx, cy = (bx0 + bx1) / 2, (by0 + by1) / 2
d.polygon(star_points(cx, cy, 185, 71), fill=GREEN)

img.save(f'{APP}/assets/icon/icon.png')

# --- adaptive foreground: bubble+star on transparent, content within inner 66% safe zone
fg = Image.new('RGBA', (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(fg)
fx0, fy0, fx1, fy1 = 282, 300, 742, 640
d.rounded_rectangle([fx0, fy0, fx1, fy1], radius=80, fill=WHITE)
d.polygon([(395, 632), (485, 632), (370, 748)], fill=WHITE)
cx, cy = (fx0 + fx1) / 2, (fy0 + fy1) / 2
d.polygon(star_points(cx, cy, 125, 48), fill=GREEN)
fg.save(f'{APP}/assets/icon/icon_foreground.png')

# --- monochrome (Android 13 themed icons): same shapes, white only
mono = Image.new('RGBA', (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(mono)
d.rounded_rectangle([fx0, fy0, fx1, fy1], radius=80, fill=WHITE)
d.polygon([(395, 632), (485, 632), (370, 748)], fill=WHITE)
# punch the star out of the bubble so the silhouette reads
star = Image.new('L', (S, S), 0)
ImageDraw.Draw(star).polygon(star_points(cx, cy, 125, 48), fill=255)
mono.putalpha(Image.composite(Image.new('L', (S, S), 0), mono.getchannel('A'), star))
mono.save(f'{APP}/assets/icon/icon_monochrome.png')
print('icons written')
