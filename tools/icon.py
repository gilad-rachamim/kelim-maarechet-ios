"""אייקון: נייר משבצות עם שלושה פסי מרקר. שימוש: python tools/icon.py"""
from pathlib import Path
from PIL import Image, ImageDraw
S = 2
W = 1024 * S
im = Image.new("RGB", (W, W), (253, 252, 246))
d = ImageDraw.Draw(im)
for p in range(0, 1025, 128):
    d.line([(p*S, 0), (p*S, W)], fill=(178, 204, 232), width=5*S)
    d.line([(0, p*S), (W, p*S)], fill=(178, 204, 232), width=5*S)
for x0, y0, x1, col in ((140, 270, 870, (255, 214, 45)), (140, 462, 700, (255, 110, 150)), (140, 654, 800, (70, 196, 120))):
    d.rounded_rectangle([x0*S, y0*S, x1*S, (y0+116)*S], 40*S, fill=col)
d.line([(230*S, 80*S), (230*S, 944*S)], fill=(226, 72, 72), width=12*S)
im.resize((1024, 1024), Image.LANCZOS).save(Path(__file__).resolve().parent.parent / "Assets.xcassets/AppIcon.appiconset/icon.png")
