#!/usr/bin/env python3
"""Losslessly encode a HAL P6 capture as PNG, using only the standard library."""
import argparse
import binascii
import os
from pathlib import Path
import struct
import tempfile
import zlib


def chunk(kind, data):
    return struct.pack('>I', len(data)) + kind + data + struct.pack('>I', binascii.crc32(kind + data))


def convert(source, output):
    with source.open('rb') as image:
        if image.readline(64) != b'P6\n':
            raise ValueError('expected HAL P6 header')
        width, height = map(int, image.readline(64).split())
        if not (0 < width <= 8192 and 0 < height <= 8192):
            raise ValueError('invalid dimensions')
        if image.readline(64) != b'255\n':
            raise ValueError('expected RGB8 samples')
        temporary = None
        try:
            # Stream rows and compressed blocks; never retain a second complete
            # RGB image or filtered image. Publish only a complete private PNG.
            with tempfile.NamedTemporaryFile(dir=output.parent, prefix=output.name + '.',
                                             suffix='.tmp', delete=False) as encoded:
                temporary = Path(encoded.name)
                encoded.write(b'\x89PNG\r\n\x1a\n')
                encoded.write(chunk(b'IHDR', struct.pack('>IIBBBBB', width, height, 8, 2, 0, 0, 0)))
                compressor = zlib.compressobj(6)
                for _ in range(height):
                    row = image.read(width * 3)
                    if len(row) != width * 3:
                        raise ValueError('wrong pixel payload length')
                    block = compressor.compress(b'\0' + row)
                    if block:
                        encoded.write(chunk(b'IDAT', block))
                if image.read(1):
                    raise ValueError('wrong pixel payload length')
                block = compressor.flush()
                if block:
                    encoded.write(chunk(b'IDAT', block))
                encoded.write(chunk(b'IEND', b''))
            os.replace(temporary, output)
        finally:
            if temporary is not None:
                temporary.unlink(missing_ok=True)
    return width, height


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('input', type=Path)
    parser.add_argument('output', type=Path)
    args = parser.parse_args()
    width, height = convert(args.input, args.output)
    print(f'PNG_CAPTURE {width}x{height}')


if __name__ == '__main__':
    main()
