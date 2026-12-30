"""Draws the app icon: a seedling coming up, sun behind it. Run: python3 scripts/icon.py"""
from PIL import Image, ImageDraw
import math, json, os
S = 4096
def bez(p0, p1, p2, p3, n=80): return [tuple((1-t)**3*a+3*(1-t)**2*t*b+3*(1-t)*t*t*c+t**3*d for a, b, c, d in zip(p0, p1, p2, p3)) for t in [i/n for i in range(n+1)]]
def draw(bg, leaf, leaf2, sun, soil, tint=False):
    im = Image.new('RGBA', (S, S), bg); d = ImageDraw.Draw(im)
    def P(x, y): return (x*S, y*S)
    d.ellipse([*P(.335, .13), *P(.665, .46)], fill=sun)
    d.rectangle([0, S*.79, S, S], fill=soil)
    # stem
    st = bez(P(.5, .82), P(.5, .7), P(.495, .6), P(.5, .47)); [d.ellipse([x-S*.022, y-S*.022, x+S*.022, y+S*.022], fill=leaf) for x, y in bez(P(.5, .82), P(.5, .7), P(.497, .6), P(.5, .52), 900)]
    for s, c, k in ((-1, leaf, 1.0), (1, leaf2, .9)):
        b = (.5, .555 if s < 0 else .525); tip = (.5+s*.335*k, .33 if s < 0 else .30)
        up = bez(P(*b), P(b[0]+s*.05, b[1]-.19), P(tip[0]-s*.14, tip[1]-.07), P(*tip)); dn = bez(P(*tip), P(tip[0]+s*.0, tip[1]+.15), P(b[0]+s*.17, b[1]+.06), P(*b))
        d.polygon(up+dn, fill=c)
    return im.resize((1024, 1024), Image.LANCZOS)
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
for app, watch in (('Garden', False), ('GardenWatch', True)):
    o = f'{root}/{app}/Assets.xcassets/AppIcon.appiconset'; os.makedirs(o, exist_ok=True)
    draw('#137A38', '#FFFFFF', '#FFFFFF', '#FF9A1F', '#0B0F0C').convert('RGB').save(f'{o}/icon.png')
    im = [{'filename': 'icon.png', 'idiom': 'universal', 'platform': 'watchos' if watch else 'ios', 'size': '1024x1024'}]
    if not watch:
        draw('#07110B', '#35C964', '#35C964', '#FF9F2E', '#000000').convert('RGB').save(f'{o}/icon-dark.png'); draw('#000000', '#FFFFFF', '#FFFFFF', '#8A8A8A', '#222222').convert('L').convert('RGB').save(f'{o}/icon-tinted.png')
        im += [{'appearances': [{'appearance': 'luminosity', 'value': v}], 'filename': f'icon-{v}.png', 'idiom': 'universal', 'platform': 'ios', 'size': '1024x1024'} for v in ('dark', 'tinted')]
    json.dump({'images': im, 'info': {'author': 'xcode', 'version': 1}}, open(f'{o}/Contents.json', 'w'), indent=1)
    json.dump({'info': {'author': 'xcode', 'version': 1}}, open(f'{root}/{app}/Assets.xcassets/Contents.json', 'w'))
