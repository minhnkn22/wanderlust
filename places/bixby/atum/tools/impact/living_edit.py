"""Assemble an uncut take and a two-angle breakdown from the Mercado captures."""
import argparse
import subprocess
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.io import wavfile
from scipy.signal import resample_poly

from proof_edit import FPS, SAMPLES, font, image, read, sound_for, timing

MINT, AMBER, WHITE, FAINT = '#74e4ca', '#ffc472', '#faf8f0', '#a5bac7'
CUTS = [('Mercado', 0, 540, 1), ('Glancing hit', 20, 47, 3),
        ('The window and the cold case', 48, 107, 2),
        ('Reversing on a flat', 133, 199, 2),
        ('Two drums and a failed support', 304, 389, 3)]


def verify(root):
    a, b = [read(root / view) for view in ('chase', 'road')]
    if len(a['frames']) != 540 or len(b['frames']) != 540:
        raise ValueError('Incomplete take')
    for key in ('t', 'x', 'z', 'speed', 'traction', 'phase', 'glass', 'flat', 'collapsed', 'secondary'):
        if not np.allclose([r[key] for r in a['frames']], [r[key] for r in b['frames']], atol=.001, rtol=0):
            raise ValueError(f'Takes diverged at {key}')
    for key in ('impact', 'glass', 'short', 'reverse', 'blast', 'collapse', 'secondary', 'return', 'park'):
        if abs(timing(a, key) - timing(b, key)) > .001:
            raise ValueError(f'Mismatched {key}')
    return a


def headline(row, data):
    for key, caption in [('park', 'Back at the market'), ('secondary', 'Second drum ruptures'),
                         ('collapse', 'Support gives way'), ('blast', 'First drum ruptures'),
                         ('reverse', 'Reversing on a flat'), ('short', 'Electrical short'),
                         ('glass', 'Window breaks'), ('impact', 'Glancing hit')]:
        if row['t'] >= timing(data, key):
            return caption
    return 'Approach'


def chart(root, data, cut, index):
    title, first, end, repeat = cut
    row = data['frames'][index]
    frame = Image.new('RGB', (1536, 608), '#0a151f')
    pen = ImageDraw.Draw(frame)

    def label(x, y, text, size, fill=WHITE, style='bold', anchor='lm'):
        pen.text((x, y), text, font=font(size, style), fill=fill, anchor=anchor)

    replay = repeat != 1
    accent = AMBER if replay else MINT
    label(25, 36, 'ATUM', 32, MINT)
    label(146, 37, 'MERCADO   /   7.0', 20, FAINT, 'mono')
    label(768, 36, title if replay else headline(row, data), 31, WHITE, 'bold', 'mm')
    label(1355, 37, f'REPLAY  1/{repeat}×' if replay else 'FULL SPEED', 20, accent, 'mono', 'rm')
    label(1510, 37, f"{row['t']:05.2f} s", 22, WHITE, 'mono', 'rm')
    for side, camera in enumerate(('chase', 'road')):
        frame.paste(image(root / camera, index), (768*side, 73))
    pen.rectangle((766, 73, 769, 504), '#0a151f')
    speed = round(row['speed'] * 3.6)
    label(26, 552, f'{speed:03d}', 38, WHITE, 'mono')
    label(110, 554, 'km/h', 21, FAINT)
    label(191, 552, 'REV' if row['reverse'] else 'FWD' if speed else 'STOP', 22, MINT, 'mono')
    power = row['traction']
    tone = MINT if power > .92 else AMBER
    label(312, 552, f'Drive   {power:.0%}', 25, tone)
    pen.rectangle((482, 547, 609, 556), '#334653')
    pen.rectangle((482, 547, 482+round(127*power), 556), tone)
    label(658, 552, 'Flat tyre' if row['flat'] else 'Tyres OK', 24, tone)
    label(875, 552, f"Broken panes   {row['glass']} / 6", 24)
    label(1185, 552, f"Fires   {row['fires']}", 24)
    label(1510, 552, 'Bay down' if row['collapsed'] else 'Bay standing', 24,
          AMBER if row['collapsed'] else MINT, 'bold', 'rm')
    pen.rectangle((26, 591, 1510, 594), '#334653')
    pen.rectangle((26, 591, 26+1484*(index+1-first)/(end-first), 594), accent)
    return frame


def edit(root, dest):
    data = verify(root)
    rate, source = sound_for(root / 'chase')
    if rate != FPS*SAMPLES or len(source) != SAMPLES*540:
        raise ValueError('Mismatched audio clock')
    encode = ['-c:v', 'libx264', '-threads', '3', '-crf', '16', '-preset', 'veryfast',
              '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-b:a', '192k', '-movflags', '+faststart']
    ff = ['ffmpeg', '-v', 'error', '-y']
    subprocess.run(ff + ['-framerate', str(FPS), '-i', str(root/'chase'/'%04d.jpg'),
                         '-i', str(root/'chase'/'mix.wav'), '-frames:v', '540',
                         *encode, str(dest/'Atum-7-Uncut.mp4')], check=True)
    samples = []
    chapters = [';FFMETADATA1']
    offset = 0
    for title, first, end, repeat in CUTS:
        part = source[first*SAMPLES:end*SAMPLES].astype(float)
        if repeat > 1:
            part = resample_poly(part, repeat, 1, axis=0)
            part[:960] *= np.linspace(0, 1, 960)[:, None]
            part[-2400:] *= np.linspace(1, 0, 2400)[:, None]
        samples.append(part)
        last = offset + (end-first)*repeat
        chapters.extend(['[CHAPTER]', f'TIMEBASE=1/{FPS}', f'START={offset}', f'END={last}', f'title={title}'])
        offset = last
    meta = root/'review.ffmeta'
    meta.write_text('\n'.join(chapters)+'\n')
    soundtrack = root/'review.wav'
    wavfile.write(soundtrack, rate, np.clip(np.vstack(samples), -29000, 29000).astype('<i2'))
    args = ff + ['-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', '1536x608', '-framerate', str(FPS),
                 '-i', '-', '-i', str(soundtrack), '-i', str(meta), '-map', '0:v', '-map', '1:a',
                 '-map_chapters', '2', *encode, str(dest/'Atum-7-Review.mp4')]
    with subprocess.Popen(args, stdin=subprocess.PIPE) as child:
        for cut in CUTS:
            for i in range(cut[1], cut[2]):
                raw = chart(root, data, cut, i).tobytes()
                for _ in range(cut[3]):
                    child.stdin.write(raw)
    if child.returncode:
        raise RuntimeError('Review encode failed')



def braking(root, dest):
    # First vary starting speed, then hold it fixed and change only the inputs.
    pairs = [('brake100', 'brake120', 'Same brakes, different speeds'),
             ('brake120', 'chase', 'Same speed, different braking')]
    n = 156
    clips = []
    for left, right, _ in pairs:
        for folder in (left, right):
            rows = read(root / folder)['frames'][:n]
            if len(rows) != n or any(abs(row['t'] - (i + 1)/FPS) > .001 for i, row in enumerate(rows)):
                raise ValueError('Mismatched braking clocks')
            if folder.startswith('brake') and (rows[-1]['fires'] or rows[-1]['glass'] != int(folder == 'brake120')
                                               or any(row['brake'] != 1 for row in rows)):
                raise ValueError('Incorrect brake response')
        rate, pcm = sound_for(root / right)
        clip = pcm[:n*SAMPLES].astype(float)
        clip[-2400:] *= np.linspace(1, 0, 2400)[:, None]
        clips.append(clip)
    wavfile.write(root/'brakes.wav', rate, np.vstack(clips).astype('<i2'))
    args = ['ffmpeg', '-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', '1536x608',
            '-framerate', str(FPS), '-i', '-', '-i', str(root/'brakes.wav'),
            '-c:v', 'libx264', '-threads', '3', '-crf', '16', '-preset', 'veryfast', '-pix_fmt', 'yuv420p',
            '-c:a', 'aac', '-b:a', '192k', '-movflags', '+faststart', str(dest/'Atum-7-Brakes.mp4')]
    labels = {'brake100': '100 km/h   ·   Full brake', 'brake120': '120 km/h   ·   Full brake',
              'chase': '120 km/h   ·   Later braking'}
    with subprocess.Popen(args, stdin=subprocess.PIPE) as child:
        for left, right, title in pairs:
            for i in range(n):
                frame = Image.new('RGB', (1536, 608), '#0a151f')
                pen = ImageDraw.Draw(frame)
                pen.text((25, 36), 'ATUM   /   7.0', font=font(28), fill=MINT, anchor='lm')
                pen.text((768, 36), title, font=font(31), fill=WHITE, anchor='mm')
                pen.text((1510, 37), f'{(i+1)/FPS:.2f} s', font=font(22, 'mono'), fill=FAINT, anchor='rm')
                for j, folder in enumerate([left, right]):
                    row = read(root / folder)['frames'][i]
                    frame.paste(image(root / folder, i), (768*j, 73))
                    x = 768*j+25
                    pen.text((x, 548), labels[folder], font=font(25), fill=AMBER if j else MINT, anchor='lm')
                    speed = round(row['speed']*3.6)
                    pen.text((x+395, 548), f'{speed:03d} km/h', font=font(23, 'mono'), fill=WHITE, anchor='mm')
                    caption = 'Fire' if row['fires'] else 'Broken glass' if row['glass'] else 'Glass intact'
                    pen.text((x+718, 548), caption, font=font(25), fill=AMBER if row['glass'] else FAINT, anchor='rm')
                pen.rectangle((766, 73, 769, 576), '#0a151f')
                pen.rectangle((26, 591, 1510, 594), '#334653')
                pen.rectangle((26, 591, 26+1484*(i+1)/n, 594), MINT)
                child.stdin.write(frame.tobytes())
    if child.returncode:
        raise RuntimeError('Brake encode failed')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('root', type=Path)
    parser.add_argument('output', type=Path)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    edit(args.root, args.output)
    braking(args.root, args.output)
