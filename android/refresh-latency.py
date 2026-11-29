#!/usr/bin/env python3
"""Estimate touch-to-driver submission latency from foreground logcat.

Reads `logcat -v threadtime` written by android-refresh-bench.sh runs and
prints, per refresh configuration and per injected tap, when the first and
last updates were submitted and how that time split between the app,
SurfaceFlinger composition and the gralloc/hwtcon post.

    android/refresh-latency.py logcat.txt --verified-samples reviewed.txt

Only reviewed sample IDs enter aggregate comparisons. Capture repaints and
small status-bar damage never count as page-turn response frames.
Full refresh waits inside post; damage returns after submission. Compare
submission times, never interpret an earlier post return as panel completion.
"""
import argparse
import re
import statistics
import sys

LINE = re.compile(r'^(\d\d-\d\d) (\d\d):(\d\d):(\d\d\.\d+)\s+\d+\s+\d+ \w (\S+?)\s*: (.*)$')
FRAME = re.compile(r'kindle frame n=\d+ policy=(\w+) gap_ms=\S+ wait_prev_ms=(\S+) diff_ms=(\S+) '
                   r'rect=(\d+),(\d+) (\d+)x(\d+) area=(\S+)% wf=(\d+) mode=\d+ send_ms=(\S+) '
                   r'wait_ms=(\S+) total_ms=(\S+) rc=(-?\d+)')
COMPOSE = re.compile(r'kindle compose dirty=\S+ (\d+)x(\d+) compose_ms=(\S+) swap_ms=(\S+)')
CLEANUP = re.compile(r'kindle cleanup (\S+) rect=\S+ (\d+)x(\d+) wf=(\d+)')
WAVEFORMS = {1: 'DU', 14: 'GCC16', 15: 'GLRC16'}


def seconds(h, m, s):
    return int(h) * 3600 + int(m) * 60 + float(s)


def parse(path):
    events = []
    seen = set()
    paths = path if isinstance(path, (list, tuple)) else [path]

    def lines():
        for source in paths:
            with open(source, errors='replace') as f:
                yield from f

    for raw in lines():
        # Per-sample snapshots overlap. Each original log line should
        # enter the timing model once, even when retained in many files.
        if raw in seen:
            continue
        m = LINE.match(raw.rstrip('\n'))
        if not m:
            continue
        t = seconds(m.group(2), m.group(3), m.group(4))
        tag, msg = m.group(5), m.group(6)
        if tag == 'KindleBench':
            events.append((t, 'bench', msg))
        elif tag == 'KindleNativeInput' and msg.startswith('native down '):
            events.append((t, 'down', msg))
        elif tag == 'KindleNativeInput' and msg.startswith('native up accepted=0'):
            events.append((t, 'failed', msg))
        elif 'injectMotionEvent' in msg and 'ACTION_DOWN' in msg:
            events.append((t, 'down', msg))
        elif 'Input event injection from pid' in msg and 'failed' in msg:
            events.append((t, 'failed', msg))
        elif msg.startswith('ANR in '):
            events.append((t, 'anr', msg))
        elif (f := FRAME.search(msg)):
            events.append((t, 'frame', f))
        elif (c := COMPOSE.search(msg)):
            events.append((t, 'compose', c))
        elif (c := CLEANUP.search(msg)):
            events.append((t, 'cleanup', c))
        else:
            continue
        # Only lines retained as timing events need overlap deduplication.
        # Keeping every unrelated Android log line makes large diagnostics
        # consume memory in proportion to all logcat traffic.
        seen.add(raw)
    events.sort(key=lambda e: e[0])
    return events


def taps(events):
    config, current = None, None
    for t, kind, payload in events:
        if kind == 'bench':
            if current and payload.startswith('reject '):
                current['failed'] = True
            if current:
                yield current
                current = None
            if payload.startswith('config '):
                config = payload[len('config '):]
            elif payload.startswith('tap '):
                current = {'config': config.strip() if config else None, 'tap': payload[4:].strip(),
                           'mark': t, 'down': None, 'failed': False, 'anr': False,
                           'frames': [], 'composes': [], 'cleanups': [],
                           'sample': (re.search(r'\bsample=(\S+)', payload).group(1)
                                      if re.search(r'\bsample=(\S+)', payload) else None)}
        elif current is None:
            continue
        elif kind == 'down' and current['down'] is None:
            current['down'] = t
        elif kind == 'failed':
            current['failed'] = True
        elif kind == 'anr':
            current['anr'] = True
        elif current['down'] is None:
            # Frames before the injected DOWN belong to the previous tap.
            continue
        elif kind == 'frame':
            current['frames'].append((t, payload))
        elif kind == 'compose':
            current['composes'].append((t, payload))
        elif kind == 'cleanup':
            current['cleanups'].append((t, payload))
    if current:
        yield current


def summarize(tap):
    if tap['down'] is None or tap['failed'] or tap['anr']:
        return None
    start = tap['down']
    # Ignore clocks/status-bar repaints: page-turn latency needs body damage.
    frames = [(t, f) for t, f in tap['frames'] if f.group(13) == '0'
              and int(f.group(6)) >= 600 and int(f.group(7)) >= 400]
    if not frames:
        return None
    first_t, first = frames[0]
    last_t, last = frames[-1]
    total = float(first.group(12))
    compose = [float(c.group(3)) for _, c in tap['composes']]
    first_compose = compose[0] if compose else 0.0
    post_start = first_t - total / 1000
    return {
        'submit_ms': (first_t - start) * 1000 - float(first.group(11)),
        'last_submit_ms': (last_t - start) * 1000 - float(last.group(11)),
        'post_return_ms': (first_t - start) * 1000,
        'frames': len(frames),
        'app_ms': (post_start - start) * 1000 - first_compose,
        'compose_ms': first_compose,
        'compose_sum_ms': sum(compose),
        'wait_prev_ms': float(first.group(2)),
        'diff_ms': float(first.group(3)),
        'wait_ioctl_ms': float(first.group(11)),
        'area': float(first.group(8)),
        'waveform': WAVEFORMS.get(int(first.group(9)), first.group(9)),
        'injected': tap['down'] is not None,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('logcat', nargs='+', help='session log and/or overlapping per-sample snapshots')
    parser.add_argument('--verified-samples', help='file of sample IDs whose before/after pages were reviewed')
    args = parser.parse_args()
    verified = set()
    if args.verified_samples:
        with open(args.verified_samples) as f:
            verified = {line.strip() for line in f if line.strip()}
    rows = {}
    for tap in taps(parse(args.logcat)):
        s = summarize(tap)
        if tap['down'] is None:
            status = 'not injected'
        elif tap['failed'] or tap['anr']:
            status = 'injection failed' + (' (ANR)' if tap['anr'] else '')
        else:
            status = 'no frame'
        print(f"{tap['config']}: tap {tap['tap']}: " +
              (', '.join(f'{k}={v:.0f}' if isinstance(v, float) else f'{k}={v}' for k, v in s.items())
               if s else status) + (' [unreviewed]' if s and tap['sample'] not in verified else ''))
        if s and tap['sample'] in verified:
            rows.setdefault(tap['config'], []).append(s)
    print()
    if not rows:
        print('No verified page-turn samples; no latency comparison reported.')
    for config, values in rows.items():
        med = {k: statistics.median(v[k] for v in values)
               for k in ('submit_ms', 'last_submit_ms', 'app_ms', 'compose_ms', 'diff_ms', 'frames')}
        print(f'{config} (median of {len(values)}): ' + ', '.join(f'{k}={v:.0f}' for k, v in med.items()))
    print('submit_ms measures driver submission; physical panel completion is not measured.')


if __name__ == '__main__':
    main()
