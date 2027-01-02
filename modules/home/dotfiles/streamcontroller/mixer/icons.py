"""Key images of the volume menu, drawn with Pillow.

Same look as the hearing aids menu (hearing-aids/remote_icons.py): white on
transparent, dimmed when the app is not there.
"""

import os

from PIL import Image, ImageDraw, ImageFont

SIZE = 144
WHITE = (255, 255, 255, 255)
DIM = (255, 255, 255, 90)
CLEAR = (0, 0, 0, 0)

_FONTS = ["/run/host/fonts/DejaVuSans-Bold.ttf", "/usr/share/fonts/dejavu/DejaVuSans-Bold.ttf"]


def font(size: int):
    for path in _FONTS:
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default(size=size)


def _new():
    img = Image.new("RGBA", (SIZE, SIZE), CLEAR)
    return img, ImageDraw.Draw(img)


def _text(draw, xy, text, size, fill=WHITE):
    draw.text(xy, text, font=font(size), fill=fill, anchor="mm")


def _strike(img, fill=WHITE):
    a, b = (28, 28), (SIZE - 28, SIZE - 28)
    cut = Image.new("L", (SIZE, SIZE), 0)
    ImageDraw.Draw(cut).line([a, b], fill=255, width=30)
    img.paste(CLEAR, mask=cut)
    ImageDraw.Draw(img).line([a, b], fill=fill, width=10)


def _speaker(draw, cx, cy, s, fill, waves=True):
    body = [(cx - 38 * s, cy - 13 * s), (cx - 20 * s, cy - 13 * s), (cx + 2 * s, cy - 33 * s),
            (cx + 2 * s, cy + 33 * s), (cx - 20 * s, cy + 13 * s), (cx - 38 * s, cy + 13 * s)]
    draw.polygon(body, fill=fill)
    if waves:
        for r in (16, 30):
            box = [cx + 6 * s - r * s, cy - r * s, cx + 6 * s + r * s, cy + r * s]
            draw.arc(box, start=-50, end=50, fill=fill, width=max(4, round(7 * s)))


def back():
    img, draw = _new()
    c = SIZE / 2
    draw.line([(c + 30, c), (c - 30, c)], fill=WHITE, width=11)
    draw.line([(c - 8, c - 26), (c - 34, c), (c - 8, c + 26)], fill=WHITE, width=11, joint="curve")
    return img


def plus_minus(sign: str, usable: bool):
    img, draw = _new()
    fill = WHITE if usable else DIM
    c, h = SIZE / 2, 30
    draw.line([(c - h, c), (c + h, c)], fill=fill, width=12)
    if sign == "+":
        draw.line([(c, c - h), (c, c + h)], fill=fill, width=12)
    return img


def value(caption: str, value, top: int, muted: bool):
    """App name, percent, bar from 0 to top (Discord goes to 200 %)."""
    img, draw = _new()
    fill = WHITE if value is not None else DIM
    _text(draw, (SIZE / 2, 26), caption, 22, fill)
    _text(draw, (SIZE / 2, 70), "aus" if value is None else f"{value}%", 38, fill)
    x0, x1, y = 20, SIZE - 20, 114
    draw.line([(x0, y), (x1, y)], fill=DIM, width=6)
    if top > 100:                                  # mark "normal" (100 %)
        x = x0 + (x1 - x0) * 100 / top
        draw.line([(x, y - 11), (x, y - 5)], fill=DIM, width=3)
    if value is not None:
        x = x0 + (x1 - x0) * min(value, top) / top
        draw.line([(x0, y), (x, y)], fill=fill, width=6)
        draw.ellipse([x - 9, y - 9, x + 9, y + 9], fill=fill)
    if muted:
        _strike(img)
    return img


def mute(caption: str, muted: bool, usable: bool):
    img, draw = _new()
    fill = WHITE if usable else DIM
    _speaker(draw, SIZE / 2 - 4, SIZE / 2 - 12, 1.0, fill, waves=not muted)
    if muted:
        _strike(img, fill)
    _text(draw, (SIZE / 2, SIZE - 20), caption, 22, fill)
    return img


def blank():
    return _new()[0]


def next_page(page: int, pages: int):
    """Arrow right and "1/2"; dimmed when everything fits on one page."""
    img, draw = _new()
    fill = WHITE if pages > 1 else DIM
    c, y = SIZE / 2, SIZE / 2 - 14
    draw.line([(c - 30, y), (c + 28, y)], fill=fill, width=11)
    draw.line([(c + 6, y - 24), (c + 32, y), (c + 6, y + 24)], fill=fill, width=11, joint="curve")
    _text(draw, (c, SIZE - 26), f"{page + 1}/{pages}", 26, fill)
    return img


def menu():
    """Main page key: three vertical faders (a mixing desk)."""
    img, draw = _new()
    for x, knob in [(40, 0.35), (72, 0.7), (104, 0.5)]:
        y0, y1 = 22, SIZE - 22
        draw.line([(x, y0), (x, y1)], fill=WHITE, width=8)
        y = y1 - (y1 - y0) * knob
        draw.rounded_rectangle([x - 15, y - 9, x + 15, y + 9], radius=4, fill=WHITE)
        draw.line([(x - 9, y), (x + 9, y)], fill=CLEAR, width=3)
    return img
