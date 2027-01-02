"""Joining a window that scrolls: the long picture must be the page, pixel by pixel."""
from pathlib import Path
import sys
import unittest

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'scripts'))
from scroll_capture import Stitcher, movement  # noqa: E402

WIDTH, VIEW = 640, 480


def page(height, seed=1, gap=(4, 60)):
    """Paragraphs of uneven lines over a plain background, with some pictures between them."""
    chance = np.random.default_rng(seed)
    image = Image.new('RGB', (WIDTH, height), (250, 250, 247))
    draw = ImageDraw.Draw(image)
    top = 20
    while top < height:
        if chance.random() < .12:
            tall = int(chance.integers(40, 160))
            block = chance.integers(0, 255, (tall // 8 + 1, 30, 3), np.uint8)
            image.paste(Image.fromarray(block).resize((240, tall)), (30, top))
            top += tall + 12
            continue
        for _ in range(int(chance.integers(1, 6))):
            left = 30
            for _ in range(int(chance.integers(3, 12))):
                long = int(chance.integers(8, 60))
                if left + long > WIDTH - 60:
                    break
                draw.rectangle((left, top, left + long, top + 8), fill=(40, 40, 50))
                left += long + 7
            top += 16
        top += int(chance.integers(*gap))
    return np.array(image)


def view(document, top, header=0, footer=0, sidebar=0, scrollbar=False):
    """What a window shows of a page that is scrolled to a place."""
    frame = document[top:top + VIEW].copy()
    for rows, seed in ((slice(0, header), 50), (slice(VIEW - footer, VIEW), 51)):
        if rows.stop > rows.start:
            frame[rows] = page(200, seed)[20:20 + rows.stop - rows.start] // 2
    if sidebar:
        frame[header:VIEW - footer, :sidebar] = page(VIEW, 52)[header:VIEW - footer, :sidebar] // 3
    if scrollbar:
        thumb = int(top / len(document) * VIEW)
        frame[:, -8:] = 230
        frame[thumb:thumb + 60, -8:] = 120
    return frame


class ScrollCaptureTests(unittest.TestCase):
    def join(self, document, stops, **looks):
        stitcher = Stitcher(view(document, stops[0], **looks))
        states = [stitcher.add(view(document, stop, **looks)) for stop in stops[1:]]
        return stitcher, states

    def test_joins_a_page_exactly(self):
        for seed in range(6):
            document = page(5000, seed)
            stops = [0, 3, 40, 41, 180, 420, 740, 1070, 1075, 1400, 1711]
            stitcher, states = self.join(document, stops)
            self.assertNotIn('lost', states)
            np.testing.assert_array_equal(stitcher.finish(), document[:1711 + VIEW])

    def test_never_joins_in_the_wrong_place(self):
        for seed in range(3):
            document = page(5000, seed)
            for jump in (60, 330, 400, 445):
                found = [movement(view(document, top), view(document, top + jump)) for top in range(0, 4000, 311)]
                self.assertTrue(all(each is None or each[0] == jump for each in found))
                # Up to two thirds of the window at once it is always sure.
                if jump <= 330:
                    self.assertNotIn(None, found)

    def test_what_stays_still_goes_in_once(self):
        document = page(4000, 7)
        stitcher, states = self.join(document, [0, 90, 260, 500, 780, 1000], header=56, footer=40)
        self.assertNotIn('lost', states)
        joined = stitcher.finish()
        self.assertEqual(len(joined), 1000 + VIEW)
        np.testing.assert_array_equal(joined[:56], view(document, 0, header=56)[:56])
        np.testing.assert_array_equal(joined[56:-40], document[56:1000 + VIEW - 40])
        np.testing.assert_array_equal(joined[-40:], view(document, 1000, footer=40)[-40:])

    def test_going_back_up_adds_nothing(self):
        document = page(4000, 3)
        stitcher, states = self.join(document, [200, 400, 620, 500, 260, 30, 310, 650, 900])
        self.assertNotIn('lost', states)
        np.testing.assert_array_equal(stitcher.finish(), document[200:900 + VIEW])

    def test_ending_above_the_lowest_place_keeps_it_all(self):
        document = page(4000, 3)
        for footer in (0, 40):
            stitcher, _ = self.join(document, [0, 200, 420, 300], footer=footer)
            joined = stitcher.finish()
            np.testing.assert_array_equal(joined[:420 + VIEW - 60], document[:420 + VIEW - 60])
            if footer:
                np.testing.assert_array_equal(joined[-footer:], view(document, 0, footer=footer)[-footer:])
            self.assertLess(abs(len(joined) - 420 - VIEW), 16)

    def test_too_fast_stops_until_it_is_seen_again(self):
        document = page(6000, 9)
        stitcher, states = self.join(document, [0, 100, 1500, 1700, 300, 600])
        self.assertEqual(states, ['moved', 'lost', 'lost', 'moved', 'moved'])
        np.testing.assert_array_equal(stitcher.finish(), document[:600 + VIEW])

    def test_scrollbar_and_sidebar_do_not_confuse_it(self):
        document = page(4000, 4)
        stitcher, states = self.join(document, [0, 120, 300, 520, 800], scrollbar=True, sidebar=120)
        self.assertNotIn('lost', states)
        joined = stitcher.finish()
        self.assertEqual(len(joined), 800 + VIEW)
        np.testing.assert_array_equal(joined[:, 120:-8], document[:800 + VIEW, 120:-8])

    def test_something_that_changes_by_itself_is_not_scrolling(self):
        document = page(2000, 5)
        frame = view(document, 300)
        blink = frame.copy()
        blink[200:214, 100:102] = 0
        video = frame.copy()
        video[100:250, 300:500] = np.random.default_rng(1).integers(0, 255, (150, 200, 3))
        stitcher = Stitcher(frame)
        self.assertEqual(stitcher.add(blink), 'still')
        self.assertNotEqual(stitcher.add(video), 'moved')
        self.assertEqual(len(stitcher.finish()), VIEW)

    def test_a_title_bar_that_changes_with_the_focus(self):
        document = page(4000, 6)

        def focused(top, colour):
            frame = view(document, top)
            frame[:90] = colour
            frame[30:50, 40:300] = 255 - colour
            return frame
        # By itself, before the first move and after it, and at the same time as the page.
        for looks in (((0, 30), (0, 90), (120, 90), (300, 90), (300, 30), (500, 30)), ((0, 30), (120, 90), (300, 90), (420, 30), (600, 90))):
            stitcher = Stitcher(focused(*looks[0]))
            states = [stitcher.add(focused(*look)) for look in looks[1:]]
            self.assertNotIn('lost', states)
            np.testing.assert_array_equal(stitcher.finish()[90:], document[90:looks[-1][0] + VIEW])

    def test_what_floats_over_the_page_goes_in_once(self):
        document = page(4000, 8)

        def chat(top):
            frame = view(document, top, header=40)
            frame[400:450, 560:610] = (220, 60, 40)
            return frame
        for stops in ((0, 60, 200, 420, 700, 1000), (0, 300, 310, 620, 900), (0, 320, 640, 960)):
            stitcher = Stitcher(chat(stops[0]))
            self.assertNotIn('lost', [stitcher.add(chat(stop)) for stop in stops[1:]])
            joined = stitcher.finish()
            self.assertEqual(len(joined), stops[-1] + VIEW)
            np.testing.assert_array_equal(joined[40:, :560], document[40:stops[-1] + VIEW, :560])
            self.assertEqual(int((joined == (220, 60, 40)).all(2).sum()), 50 * 50)

    def test_blank_places_are_not_evidence(self):
        document = np.full((4000, WIDTH, 3), 250, np.uint8)
        document[300:320, 50:400] = 30
        document[2000:2020, 50:300] = 30
        # The only thing in sight left: nothing tells how far it went.
        self.assertIsNone(movement(view(document, 0), view(document, 1700)))

    def test_has_a_limit(self):
        document = page(4000, 2)
        stitcher = Stitcher(view(document, 0), limit=1200)
        for stop in range(0, 2000, 150):
            stitcher.add(view(document, stop))
        self.assertTrue(stitcher.full)
        np.testing.assert_array_equal(stitcher.finish(), document[:1200])

    def test_without_scrolling_it_is_the_window(self):
        document = page(1000, 2)
        stitcher, _ = self.join(document, [10, 10])
        np.testing.assert_array_equal(stitcher.finish(), document[10:10 + VIEW])


if __name__ == '__main__':
    unittest.main()
