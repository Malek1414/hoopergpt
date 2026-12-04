"""Tile every still in renders/ into renders/contact_sheet.png (needs Pillow)."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

R = Path(__file__).resolve().parent / 'renders'
ORDER = ['hero', 'closeup', 'exploded', 'lineup', 'pole_lift', 'side_geometry', 'v1_concept', 'v1_exploded', '_lens_view']
shots = [R / f'{n}.png' for n in ORDER if (R / f'{n}.png').exists()]
TW, TH, PAD, CAP, COLS = 640, 400, 16, 30, 3
rows = (len(shots) + COLS - 1) // COLS
sheet = Image.new('RGB', (COLS*TW + (COLS+1)*PAD, rows*(TH+CAP) + (rows+1)*PAD), (244, 244, 246))
draw = ImageDraw.Draw(sheet)
try: font = ImageFont.truetype('/System/Library/Fonts/Helvetica.ttc', 20)
except OSError: font = ImageFont.load_default()
for i, p in enumerate(shots):
    im = Image.open(p).convert('RGB'); im.thumbnail((TW, TH))
    x = PAD + (i % COLS)*(TW + PAD); y = PAD + (i // COLS)*(TH + CAP + PAD)
    sheet.paste(im, (x + (TW - im.width)//2, y + (TH - im.height)//2))
    draw.text((x, y + TH + 6), p.stem, fill=(40, 40, 46), font=font)
sheet.save(R / 'contact_sheet.png')
print('contact sheet:', R / 'contact_sheet.png', len(shots), 'shots')
