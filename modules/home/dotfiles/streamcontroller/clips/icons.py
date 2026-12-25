"""Key images, drawn with Pillow so no image files are needed.

White on transparent like the other keys. "History" symbol: a circular
arrow running back in time around clock hands. Struck through while the
replay buffer is off. While saving, a white arc turns around a smaller one.
"""

import math

from PIL import Image, ImageDraw

SIZE = 144  # drawn large, the app scales it down to the key
WHITE = (255, 255, 255, 255)
CLEAR = (0, 0, 0, 0)
SPINNER_FRAMES = 12


def _history(draw, c, r, line):
    """Circular arrow (open at the left) with an arrow head, plus clock hands."""
    box = [c - r, c - r, c + r, c + r]
    draw.arc(box, start=-150, end=165, fill=WHITE, width=line)
    # arrow head at the open end (angle 165 deg, pointing back = upwards)
    a = math.radians(165)
    tip = (c + r * math.cos(a), c + r * math.sin(a))
    h = line * 1.25
    draw.polygon([(tip[0] - h, tip[1] - h * 0.2), (tip[0] + h, tip[1] - h * 0.2),
                  (tip[0], tip[1] + h * 1.1)], fill=WHITE)
    # clock hands: up and down-right
    draw.line([(c, c - r * 0.55), (c, c), (c + r * 0.42, c + r * 0.3)],
              fill=WHITE, width=line, joint="curve")


def idle(running: bool) -> Image.Image:
    img = Image.new("RGBA", (SIZE, SIZE), CLEAR)
    _history(ImageDraw.Draw(img), SIZE / 2, 48, 11)
    if not running:
        a, b = (26, 26), (SIZE - 26, SIZE - 26)
        cut = Image.new("L", (SIZE, SIZE), 0)
        ImageDraw.Draw(cut).line([a, b], fill=255, width=33)
        img.paste(CLEAR, mask=cut)
        ImageDraw.Draw(img).line([a, b], fill=WHITE, width=11)
    return img


def spinner(frame: int) -> Image.Image:
    img = Image.new("RGBA", (SIZE, SIZE), CLEAR)
    draw = ImageDraw.Draw(img)
    _history(draw, SIZE / 2, 32, 8)
    margin = 12
    box = [margin, margin, SIZE - margin, SIZE - margin]
    draw.ellipse(box, outline=(255, 255, 255, 50), width=9)
    start = frame * (360 / SPINNER_FRAMES) - 90
    draw.arc(box, start=start, end=start + 100, fill=WHITE, width=9)
    return img


def spinner_frames() -> list:
    return [spinner(i) for i in range(SPINNER_FRAMES)]
