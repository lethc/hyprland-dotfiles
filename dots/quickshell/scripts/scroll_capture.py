#!/usr/bin/env python3
"""Joins a window into one long picture while its person scrolls it.

It looks at the window again and again, finds how far its contents moved since the last time and adds
the rows that came in from below. What stays still over them, such as the header of a page or its
footer, goes in once. Every line of its output is JSON with how it goes; `finish` in its input ends it.
"""
import json
import os
from pathlib import Path
import select
import subprocess
import sys
import time

import numpy as np

# Taller than this is of little use, and too much for other programs to open.
LIMIT = 30000
# How unlike two places may be and still be the same, against how much there is to compare.
TOLERANCE = .12


def signature(frame, bins):
    """Each row in a few numbers: the mean light of its stretches."""
    light = frame @ np.array([.299, .587, .114], np.float32)
    size = max(1, light.shape[1] // bins)
    columns = light.shape[1] // size
    return light[:, :columns * size].reshape(light.shape[0], columns, size).mean(2)


def costs(before, after, offsets, least, cap=None):
    """For each offset, how different what overlaps is, for the detail that there is in it."""
    rows = len(before)
    detail = [np.abs(np.diff(part, axis=0, prepend=part[:1])).mean(1) for part in (before, after)]
    total = [np.concatenate(([0], np.cumsum(part))) for part in detail]
    marked = np.concatenate(([0], np.cumsum(detail[1] > .3)))
    found = np.full(len(offsets), np.inf, np.float32)
    for index, offset in enumerate(offsets):
        size = rows - abs(offset)
        if size < least:
            continue
        old, new = max(0, offset), max(0, -offset)
        # Two blank places always look alike: that says nothing.
        if marked[new + size] - marked[new] < 5:
            continue
        unlike = np.abs(before[old:old + size] - after[new:new + size])
        if cap:
            np.minimum(unlike, cap, out=unlike)
        known = (total[0][old + size] - total[0][old] + total[1][new + size] - total[1][new]) / 2
        found[index] = unlike.mean(1).sum() / max(known, 1e-3)
    return found


def align(before, after):
    """The offset that makes a stretch of rows fit another, or None."""
    size = len(before)
    least = max(16, int(size * .07))
    if size <= least:
        return None
    groups = max(1, before.shape[1] // 12)
    coarse = [part[:, :part.shape[1] // groups * groups].reshape(size, -1, groups).mean(2) for part in (before, after)]
    offsets = np.arange(least - size, size - least + 1)
    first_look = costs(*coarse, offsets, least)
    # In its place, it is something in the page that changed, and not the page.
    candidates = np.unique(np.concatenate((offsets[np.argsort(first_look)[:16]], [0])))
    second_look = costs(before, after, candidates, least, 40)
    lowest = second_look.min()
    if not lowest < TOLERANCE:
        return None
    # Of several that fit as well, as in a list of equal lines, the nearest one.
    fits = candidates[second_look <= lowest + .004]
    return int(fits[np.argmin(np.abs(fits))])


def movement(before, after, known=None):
    """How far down the contents went between two frames, and the last row that moved: (offset, end).

    None when it cannot be told: it went too far, or it is another page. `known` are the rows that
    were already seen to move, the first and the end.
    """
    fine = [signature(frame, 64) for frame in (before, after)]
    changed = np.abs(fine[0] - fine[1]) > 1.5
    # What is fixed at a side does not count, nor something small that changes by itself.
    often = changed.sum(0)
    columns = often >= max(1, often.max() * .1)
    rows = np.flatnonzero(changed[:, columns].any(1))
    if not len(rows):
        return 0, len(before)
    first, end = int(rows[0]), int(rows[-1]) + 1
    quarter = (end - first) // 4
    # A title bar changes its colour with the focus, and a status bar its text: without them it may fit.
    for top, bottom in ((first, end), (first + quarter, end), (first, end - quarter)):
        offset = align(*(part[top:bottom, columns] for part in fine))
        if offset is not None:
            return offset, bottom
    # Where most of what is written is as it was, something in it changed, and it did not scroll.
    written = np.maximum(*(np.abs(np.diff(part, axis=0, prepend=part[:1])).mean(1) for part in fine)) > .3
    if known:
        written[:known[0]] = written[known[1]:] = False
    if written[rows].sum() < written.sum() * (.15 if known else .4):
        return 0, len(before)
    return None


def floating(before, after, offset):
    """The first row, in the lower half, of something that floats over the page; or the height."""
    rows = len(after)
    if offset <= 0 or offset >= rows:
        return rows
    place = np.arange(rows // 2, rows - offset) if rows // 2 < rows - offset else np.arange(0)
    low = slice(rows // 2, rows)
    # It is where it was, and not where the page would have taken it.
    still = np.abs(after[low].astype(np.int16) - before[low]).max(2) <= 2
    covered = np.zeros(rows - rows // 2, bool)
    if len(place):
        shifted = np.abs(after[place].astype(np.int16) - before[place + offset]).max(2) > 24
        covered[:len(place)] = (still[:len(place)] & shifted).sum(1) >= 8
    # The last rows are new and have nothing to be compared with, but what floats in them was also
    # there before, over something that is somewhere else now.
    past = np.arange(max(rows // 2, offset), rows)
    if len(past):
        left = np.abs(before[past].astype(np.int16) - after[past - offset]).max(2) > 24
        covered[past - rows // 2] |= (still[past - rows // 2] & left).sum(1) >= 8
    found = np.flatnonzero(covered)
    return rows // 2 + int(found[0]) if len(found) else rows


class Stitcher:
    def __init__(self, frame, limit=LIMIT):
        self.limit = limit
        self.last = frame
        # Where the last frame is in the long picture, and up to where that one is made.
        self.top = 0
        self.end = 0
        # The rows over a footer, as far down as anything was seen to move.
        self.floor = 0
        self.roof = len(frame)
        self.picture = np.empty((max(4096, 2 * len(frame)), *frame.shape[1:]), np.uint8)

    @property
    def height(self):
        return self.end if self.end else len(self.last)

    @property
    def full(self):
        return self.end >= self.limit

    def write(self, frame, top, end):
        """Adds the rows of a frame that go after the last one, up to its row `end`."""
        reach = min(self.limit, top + end)
        if reach <= self.end:
            return
        if reach > len(self.picture):
            self.picture = np.concatenate((self.picture, np.empty((max(len(self.picture), reach - len(self.picture)), *self.picture.shape[1:]), np.uint8)))
        self.picture[self.end:reach] = frame[self.end - top:reach - top]
        self.end = reach

    def add(self, frame):
        """Takes another look at the window: "still", "moved" or "lost"."""
        if frame.shape != self.last.shape:
            return 'lost'
        if np.array_equal(frame, self.last):
            return 'still'
        found = movement(self.last, frame, (self.roof, self.floor) if self.end else None)
        if found is None:
            return 'lost'
        offset, end = found
        if offset:
            self.roof = min(self.roof, int(np.argmax((self.last != frame).any((1, 2)))))
            # What floats at the bottom would be repeated: the rows are taken once they are over it.
            end = min(end, floating(self.last, frame, offset) - 1)
            self.floor = max(self.floor, end)
            # That these rows move is known now, and the last frame has some that were not taken.
            self.write(self.last, self.top, max(end, min(len(frame), offset + self.roof)))
            self.top += offset
            self.write(frame, self.top, end)
        self.last = frame
        return 'moved' if offset else 'still'

    def finish(self):
        """The long picture, with what was under the rows that moved."""
        if not self.end:
            return self.last
        # After going back up, all that is left to add is the footer.
        rest = min(self.floor, self.end - self.top)
        return np.concatenate((self.picture[:self.end], self.last[rest:]))[:self.limit]


def look(window, box):
    """The part of a window, without anything that is over it."""
    data = subprocess.run(['grim', '-t', 'ppm', '-T', window, '-'], check=True, timeout=5, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL).stdout
    _, size, _, pixels = data.split(b'\n', 3)
    width, height = map(int, size.split())
    left, top, across, down = box
    return np.frombuffer(pixels, np.uint8, width * height * 3).reshape(height, width, 3)[top:top + down, left:left + across]


def say(**what):
    print(json.dumps(what), flush=True)


def preview(stitcher, folder, number):
    """The end of the picture, small, for its person to see what is being joined."""
    from PIL import Image
    made = stitcher.picture[:stitcher.end] if stitcher.end else stitcher.last
    tail = made[-int(made.shape[1] * 2.4):]
    scale = max(1, made.shape[1] // 220)
    file = folder / f'preview-{number % 4}.ppm'
    Image.fromarray(tail).reduce(scale).save(file)
    return str(file)


def main():
    from PIL import Image
    import screenshot
    job = json.loads(sys.argv[1])
    folder = screenshot.inside(job['folder'])
    try:
        stitcher = Stitcher(look(job['window'], job['box']))
    except Exception as problem:
        say(error=str(problem))
        return 1
    number, state = 0, 'still'
    say(state=state, height=stitcher.height, preview=preview(stitcher, folder, number))
    while True:
        started = time.monotonic()
        try:
            seen = stitcher.add(look(job['window'], job['box']))
        except (subprocess.SubprocessError, ValueError):
            # The window was closed: what there is of it is kept.
            break
        if stitcher.full:
            seen = 'full'
        if seen == 'moved':
            number += 1
            say(state=seen, height=stitcher.height, preview=preview(stitcher, folder, number))
        elif seen != state:
            say(state=seen, height=stitcher.height)
        state = seen
        # About twenty looks in a second, and less work while nothing moves.
        rest = max(.005, (.05 if state == 'moved' else .07) - (time.monotonic() - started))
        if select.select([sys.stdin], [], [], rest)[0]:
            order = sys.stdin.readline().strip()
            if order == 'finish':
                break
            return 0
    say(done=True, **screenshot.tiles(Image.fromarray(stitcher.finish()), folder))
    return 0


if __name__ == '__main__':
    sys.exit(main())
