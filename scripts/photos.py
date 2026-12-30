"""Sizes the chosen photos for the phone. Run: python3 -I scripts/photos.py Art/photos Garden/Resources/Photos"""
import sys, glob, os
from PIL import Image, ImageOps
from concurrent.futures import ProcessPoolExecutor
src, out = sys.argv[1], sys.argv[2]
SKIP = {'problem-wilt', 'welcome-alt', 'space-room'}
def go(f):
    n = os.path.basename(f)
    if n[:-4] in SKIP or n.startswith('top-'): return
    im = ImageOps.exif_transpose(Image.open(f)).convert('RGB'); w, h = im.size; k = min(1, 1290 / max(w, h) if w >= h else 1290 / h)
    if k < 1: im = im.resize((round(w*k), round(h*k)), Image.LANCZOS)
    im.save(f'{out}/{n}', quality=80, optimize=True, progressive=True)
if __name__ == '__main__':
    with ProcessPoolExecutor() as e: list(e.map(go, glob.glob(src + '/*.jpg')))
