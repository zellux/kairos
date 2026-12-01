#!/usr/bin/env python3
"""Export the canonical color SVG to Android vector and Kindle assets.

Requires Pillow 10.1+ only for the native PNG export and bundled caption font. The Android app uses a vector,
so no full-screen raster asset is decoded for its header or starting window.
"""
import argparse
import hashlib
import io
from pathlib import Path
import re
import xml.etree.ElementTree as ET
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
SVG_NS = 'http://www.w3.org/2000/svg'
ANDROID_NS = 'http://schemas.android.com/apk/res/android'
ET.register_namespace('android', ANDROID_NS)


def polygon(data):
    """Flatten the absolute M/L/H/V/Q/Z subset used by the canonical logo."""
    tokens = re.findall(r'[A-Za-z]|[-+]?(?:\d*\.\d+|\d+)', data)
    arity = {'M': 2, 'L': 2, 'H': 1, 'V': 1, 'Q': 4, 'Z': 0}
    points = []
    current = (0.0, 0.0)
    start = current
    index = 0
    while index < len(tokens):
        command = tokens[index]
        if command not in arity:
            raise ValueError('Unsupported logo path command: ' + command)
        size = arity[command]
        values = list(map(float, tokens[index + 1:index + 1 + size]))
        if len(values) != size:
            raise ValueError('Truncated logo path')
        index += size + 1
        if command in ('M', 'L'):
            current = (values[0], values[1])
            if command == 'M':
                start = current
        elif command == 'H':
            current = (values[0], current[1])
        elif command == 'V':
            current = (current[0], values[0])
        elif command == 'Z':
            current = start
        elif command == 'Q':
            before = current
            for sample in range(1, 25):
                t = sample / 24.0
                current = tuple((1-t)**2 * before[axis] +
                                2*(1-t)*t * values[axis] + t*t * values[axis+2]
                                for axis in (0, 1))
                points.append(current)
            continue
        points.append(current)
    return points


def exports():
    source = ET.parse(ROOT / 'branding/kairos-logo.svg').getroot()
    if source.attrib.get('viewBox') != '0 0 96 96':
        raise ValueError('Unexpected logo viewport')
    paths = []
    for element in source.findall('{' + SVG_NS + '}path'):
        color = element.attrib['fill']
        if color not in ('#4E6078', '#B38539', '#FFFFFF'):
            raise ValueError('Logo must use the accepted slate/gold palette')
        paths.append((color, element.attrib['d']))
    if not paths:
        raise ValueError('Empty logo')

    vector = ET.Element('vector', {
        '{' + ANDROID_NS + '}width': '96dp',
        '{' + ANDROID_NS + '}height': '96dp',
        '{' + ANDROID_NS + '}viewportWidth': '96',
        '{' + ANDROID_NS + '}viewportHeight': '96',
    })
    # Match the installed KOReader cover's 938:1432 aspect and optical layout.
    # Half resolution preserves that ratio exactly without its larger bitmap.
    width, height, supersample = 469, 716, 4
    icon = ET.Element('svg', {'xmlns': SVG_NS, 'width': str(width), 'height': str(height),
                             'viewBox': '0 0 %d %d' % (width, height)})
    ET.SubElement(icon, 'rect', {'width': str(width), 'height': str(height), 'fill': 'white'})
    # Fit the threshold uniformly within KOReader's illustration footprint.
    # Keep the accepted canvas, illustration center and caption baseline.
    scale = min(277 / 66, 340 / 84)
    offset_x = width / 2 - 48 * scale
    offset_y = 319.5 - 48 * scale
    group = ET.SubElement(icon, 'g', {
        'transform': 'translate(%.6f %.6f) scale(%.6f)' % (offset_x, offset_y, scale)})
    image = Image.new('RGB', (width * supersample, height * supersample), 'white')
    draw = ImageDraw.Draw(image)
    for color, data in paths:
        ET.SubElement(vector, 'path', {'{' + ANDROID_NS + '}fillColor': color,
                                      '{' + ANDROID_NS + '}pathData': data})
        ET.SubElement(group, 'path', {'fill': color, 'd': data})
        draw.polygon([((x * scale + offset_x) * supersample, (y * scale + offset_y) * supersample)
                      for x, y in polygon(data)], fill=color)
    caption = ET.SubElement(icon, 'text', {'x': str(width / 2), 'y': '566', 'text-anchor': 'middle',
                                         'font-family': 'sans-serif', 'font-size': '63',
                                         'fill': '#4E6078'})
    caption.text = 'Kairos'
    # Pillow's bundled scalable font avoids a platform-specific font lookup.
    draw.text((width * supersample / 2, 566 * supersample), 'Kairos', font=ImageFont.load_default(size=63 * supersample),
              fill='#4E6078', anchor='ms')
    ET.indent(vector, space='    ')
    ET.indent(icon, space='  ')
    png = io.BytesIO()
    image.resize((width, height), Image.Resampling.LANCZOS).save(png, format='PNG')
    # Kindle's Library caches a cover by its path. Change that path whenever
    # the exported PNG changes, rather than reusing a stale native thumbnail.
    native_icon = 'kairos-icon-' + hashlib.sha256(png.getvalue()).hexdigest()[:16] + '.png'
    entry = ROOT / 'host/scriptlet/Kairos.sh'
    script, replacements = re.subn(
        r'^# Icon: /mnt/us/android/kairos-icon(?:-[0-9a-f]{16})?\.png$',
        '# Icon: /mnt/us/android/' + native_icon, entry.read_text(), flags=re.MULTILINE)
    if replacements != 1:
        raise ValueError('Expected one owned Kairos icon reference')
    return {
        ROOT / 'device/wereader/kindle/launcher/res/drawable/kairos_logo.xml':
            ET.tostring(vector, encoding='utf-8', xml_declaration=True) + b'\n',
        ROOT / 'host/scriptlet/kairos-icon.svg': ET.tostring(icon, encoding='utf-8') + b'\n',
        ROOT / 'host/scriptlet/kairos-icon.png': png.getvalue(),
        entry: script.encode('utf-8'),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    for path, data in exports().items():
        if args.check:
            if path.suffix == '.png':
                actual = Image.open(path).convert('RGB')
                expected = Image.open(io.BytesIO(data)).convert('RGB')
                if actual.size != expected.size or actual.tobytes() != expected.tobytes():
                    raise SystemExit('Stale logo export: ' + str(path))
            elif path.read_bytes() != data:
                raise SystemExit('Stale logo export: ' + str(path))
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
    print('KAIROS_ASSETS_VERIFIED' if args.check else 'KAIROS_ASSETS_EXPORTED')


if __name__ == '__main__':
    main()
