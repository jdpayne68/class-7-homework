"""Pixelate+blur OCR boxes. Usage: blur.py ocr.jsonl out_root  (writes out_root/<date>/<name>.png, keeps originals)."""
import json, sys, os
from PIL import Image, ImageFilter
out_root = sys.argv[2]; report = []
for line in open(sys.argv[1]):
    d = json.loads(line); src = d['file']
    date = src.split('/class7/')[1].split('/')[0]
    dst_dir = os.path.join(out_root, date); os.makedirs(dst_dir, exist_ok=True)
    im = Image.open(src).convert('RGB')
    for x, y, w, h in d['boxes']:
        pad = max(3, h // 4)
        box = (max(0, x), max(0, y - pad), min(im.width, x + w + pad), min(im.height, y + h + pad))
        region = im.crop(box)
        small = region.resize((max(1, region.width // 12), max(1, region.height // 12)), Image.NEAREST)
        region = small.resize(region.size, Image.NEAREST).filter(ImageFilter.GaussianBlur(radius=max(2, h // 6)))
        im.paste(region, box)
    im.save(os.path.join(dst_dir, os.path.basename(src)))
    report.append((os.path.basename(src), len(d['boxes'])))
print(json.dumps(report))
