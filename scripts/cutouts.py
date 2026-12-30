"""Makes the bird's-eye plants for the garden bed from our own photos: keeps whole leaves inside a rough circle.
Run: python3 -I scripts/cutouts.py Art/photos OUT"""
import sys, numpy as np
from PIL import Image, ImageFilter
from skimage.segmentation import slic
from skimage import color, measure
from scipy import ndimage as nd
src, out = sys.argv[1], sys.argv[2]
# name: (photo, centre x, centre y, radius as part of the shorter side, how much soil to drop: 0 none .. 1 strict)
P = {
 'tomato': ('tomato-seedling', .5,.5,.47,.35), 'cherry-tomato': ('tomato-seedling', .62,.45,.44,.35), 'bell-pepper': ('top-bell-pepper', .56,.17,.30,.9), 'hot-pepper': ('hot-pepper', .45,.55,.45,.2),
 'cucumber': ('cucumber', .80,.74,.44,.05), 'zucchini': ('zucchini', .55,.55,.47,.3), 'bush-beans': ('bush-beans-young', .52,.60,.47,.12), 'peas': ('peas', .62,.3,.42,.3),
 'leaf-lettuce': ('leaf-lettuce', .52,.52,.5,.8), 'spinach': ('spinach', .5,.5,.40,.1), 'kale': ('kale', .5,.48,.46,.2), 'broccoli': ('top-broccoli', .5,.5,.42,.95), 'cabbage': ('cabbage', .68,.72,.33,.9),
 'carrot': ('carrot', .5,.62,.36,.2), 'radish': ('radish', .5,.5,.46,0), 'basil': ('basil', .5,.45,.46,.4), 'strawberry': ('strawberry-young', .5,.5,.48,.4), 'marigold': ('marigold', .5,.5,.45,.4),
 'cilantro': ('cilantro', .5,.5,.48,.2), 'parsley': ('parsley', .55,.3,.4,.6), 'mint': ('mint', .5,.25,.4,.4), 'chives': ('chives', .5,.5,.46,.05), 'zinnia': ('zinnia', .5,.5,.47,.2), 'eggplant': ('eggplant', .5,.5,.46,.05),
 'sweet-potato': ('sweet-potato', .42,.62,.38,.05), 'pumpkin': ('pumpkin', .55,.52,.48,.12), 'watermelon': ('watermelon', .45,.5,.46,.05), 'nasturtium': ('nasturtium', .45,.45,.48,.1), 'beet': ('beet', .5,.45,.44,0), 'onion': ('onion', .52,.55,.45,0), 'garlic': ('garlic', .52,.80,.30,0), 'corn': ('corn', .4,.5,.46,0), 'okra': ('okra', .55,.52,.33,0), 'potato': ('potato', .4,.55,.42,0), 'sunflower': ('sunflower', .54,.38,.44,.05), 'blueberry': ('blueberry', .5,.5,.45,.12), 'raspberry': ('raspberry', .5,.5,.46,.1),
 'rosemary': ('rosemary', .6,.45,.42,.15), 'thyme': ('thyme', .55,.4,.36,.3), 'dill': ('dill', .5,.5,.46,.05), 'lavender': ('lavender', .5,.5,.46,.1), 'coneflower': ('coneflower', .5,.5,.46,.1), 'curry-leaf': ('curry-leaf', .5,.45,.46,.2),
 'seedling': ('top-seedling', .5,.5,.5,.9),
}
def cut(name, spec, size=420):
    f, cx, cy, r, strict = spec
    im = Image.open(f'{src}/{f}.jpg').convert('RGB'); W, H = im.size; R = r*min(W, H)
    m = int(R*1.35); x, y = cx*W, cy*H
    pad = Image.new('RGB', (2*m, 2*m), (60, 45, 35)); pad.paste(im, (int(m-x), int(m-y)))
    inside = np.zeros((2*m, 2*m), bool); a, b = int(m-x), int(m-y); inside[max(0,b):b+H, max(0,a):a+W] = True
    k = 700/(2*m); pad = pad.resize((700, 700), Image.LANCZOS); inside = np.array(Image.fromarray(inside).resize((700, 700)))
    A = np.asarray(pad)/255.; hsv = color.rgb2hsv(A); R2 = R*k
    seg = slic(A, n_segments=900, compactness=9, sigma=1, start_label=0)
    n = seg.max()+1; idx = np.arange(n); yy, xx = np.mgrid[:700, :700]
    c = np.array(nd.center_of_mass(np.ones_like(seg), seg, idx)); mean = lambda q: nd.mean(q, seg, idx)
    h, s, v = mean(hsv[..., 0]), mean(hsv[..., 1]), mean(hsv[..., 2]); red = mean(A[..., 0]); gr = mean(A[..., 1]); bl = mean(A[..., 2])
    green = (gr > red*1.02) & (gr > bl*1.05); bright = ((s > .55) & (v > .45))
    d = np.hypot(c[:, 0]-350, c[:, 1]-350); rng = np.random.default_rng(3); ang = np.arctan2(c[:, 0]-350, c[:, 1]-350)
    edge = R2*(.93+.06*np.sin(3*ang+1)+.05*np.sin(5*ang+2)+.03*np.sin(9*ang))
    keep = (d < edge) & (mean(inside.astype(float)) > .98)
    if strict > .15: keep &= (green | bright) & (v > .10+.12*strict)
    M = keep[seg]
    if strict > .5:  # pixel-true edge against soil
        g = (A[..., 1] > A[..., 0]*1.0) & (A[..., 1] > A[..., 2]*1.0) | ((hsv[..., 1] > .6) & (hsv[..., 2] > .5)); M &= nd.binary_opening(g, iterations=1)
    M = nd.binary_fill_holes(nd.binary_closing(M, iterations=2)) if strict < .8 else nd.binary_closing(M, iterations=1)
    lab = measure.label(M); 
    if lab.max() > 0: sizes = np.bincount(lab.ravel()); sizes[0] = 0; M = np.isin(lab, np.where(sizes > max(400, sizes.max()*.06))[0])
    if strict == 0:
        dd = np.hypot(yy-350, xx-350)/R2; al = Image.fromarray((np.clip((1.0-dd)/.16, 0, 1)*255).astype('uint8'))
    else: al = Image.fromarray((M*255).astype('uint8')).filter(ImageFilter.GaussianBlur(1.1)).point(lambda p: max(0, min(255, int((p-90)*1.9))))
    o = pad.convert('RGBA'); o.putalpha(al); bb = al.getbbox(); 
    if not bb: print('empty', name); return
    w = max(bb[2]-bb[0], bb[3]-bb[1]); sq = Image.new('RGBA', (w, w)); sq.paste(o.crop(bb), ((w-(bb[2]-bb[0]))//2, (w-(bb[3]-bb[1]))//2)); sq.resize((size, size), Image.LANCZOS).save(f'{out}/top-{name}.webp', quality=88, method=6)
if __name__ == '__main__':
    from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor() as e: list(e.map(cut, P, P.values()))
