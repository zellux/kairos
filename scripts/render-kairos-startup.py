#!/usr/bin/env python3
"""Render the pre-Android native waiting page from the canonical vector mark.

Requires Pillow and the accepted Android product's NotoSerif-Regular.ttf.
The font is a build input only; no font or full-screen bitmap is added to Android.
"""
import argparse
import importlib.util
import sys
from pathlib import Path
import xml.etree.ElementTree as ET
from PIL import Image, ImageDraw, ImageFont

SCRIPT_DIR = Path(__file__).resolve().parent
ROOT = SCRIPT_DIR.parent
PROGRESS_TOP, PROGRESS_BOTTOM = 760, 1080
spec = importlib.util.spec_from_file_location('kairos_assets', SCRIPT_DIR / 'render-kairos-assets.py')
sys.dont_write_bytecode = True
assets = importlib.util.module_from_spec(spec)
spec.loader.exec_module(assets)


def render(font, step=0, width=1272, height=1696):
    if step not in (0, 1, 2):
        raise ValueError('Unknown startup milestone')
    scale = 2
    image = Image.new('RGB', (width * scale, height * scale), 'white')
    draw = ImageDraw.Draw(image)
    source = ET.parse(ROOT / 'branding/kairos-logo.svg').getroot()
    # Match the Android startup mark's 200px drawable viewport.
    for path in source.findall('{' + assets.SVG_NS + '}path'):
        draw.polygon([((width / 2 - 100 + x * 200 / 96) * scale,
                       (int(height * .25) - 100 + y * 200 / 96) * scale)
                      for x, y in assets.polygon(path.attrib['d'])], fill=path.attrib['fill'])
    def text(value, y, size, face=None):
        face = ImageFont.truetype(str(font), size * scale) if face else ImageFont.load_default(size=size * scale)
        draw.text((width * scale / 2, y * scale), value, fill='black', font=face, anchor='ms')
    text('Kairos', height * .38, 76, font)
    text(('Starting Kairos', 'Preparing your apps', 'Opening your library')[step], height * .49, 32)
    left, right, top = width * .22, width * .78, height * .53
    draw.rounded_rectangle((left*scale, top*scale, right*scale, (top+16)*scale), radius=8*scale,
                           outline='black', width=2*scale)
    draw.rounded_rectangle(((left+4)*scale, (top+4)*scale,
                            (left+4+(right-left-8)*(step+.5)/3)*scale, (top+12)*scale), radius=4*scale, fill='black')
    for index, label in enumerate(('Start', 'Prepare', 'Open')):
        x, y = left + (right-left)*index/2, height*.58
        draw.ellipse(((x-5)*scale,(y-5)*scale,(x+5)*scale,(y+5)*scale), outline='black',
                     fill='black' if index < step else None, width=(3 if index==step else 2)*scale)
        face = ImageFont.load_default(size=22*scale)
        draw.text((x*scale,(y+36)*scale),label,font=face,fill='black',anchor='ms')
    text('Preparing your reading space', height * .72, 26)
    return image.resize((width,height), Image.Resampling.LANCZOS)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--font', type=Path, required=True)
    parser.add_argument('--width', type=int, default=1272)
    parser.add_argument('--height', type=int, default=1696)
    parser.add_argument('--out-dir', type=Path, default=ROOT / 'branding')
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    args.out_dir.mkdir(parents=True, exist_ok=True)
    exports = [('kairos-startup.png', render(args.font, 0, args.width, args.height))]
    for step, name in ((1, 'prepare'), (2, 'open')):
        image = render(args.font, step, args.width, args.height)
        exports.append(('kairos-startup-' + name + '.png',
                        image.crop((0, PROGRESS_TOP, image.width, PROGRESS_BOTTOM))))
    for name, image in exports:
        path = args.out_dir / name
        if args.check:
            actual = Image.open(path).convert('RGB')
            if actual.size != image.size or actual.tobytes() != image.tobytes():
                raise SystemExit('Stale native startup asset: ' + name)
        else:
            image.save(path)
    print(f'NATIVE_STARTUP_ASSET_PASS full page and two {args.width}x{PROGRESS_BOTTOM - PROGRESS_TOP} RGB milestone bands')


if __name__ == '__main__':
    main()
