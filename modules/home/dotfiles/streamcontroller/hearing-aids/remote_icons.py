"""Key images of the hearing aids menu, drawn with Pillow.

White on transparent like the other keys; things that cannot be used right
now (no answer from the phone yet) are drawn dimmed.
"""

import os

from PIL import Image, ImageDraw, ImageFont

SIZE = 144
WHITE = (255, 255, 255, 255)
DIM = (255, 255, 255, 90)
CLEAR = (0, 0, 0, 0)
SPINNER_FRAMES = 12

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
    """Loudspeaker, s = scale (1 = about 80 px wide)."""
    body = [(cx - 38 * s, cy - 13 * s), (cx - 20 * s, cy - 13 * s), (cx + 2 * s, cy - 33 * s),
            (cx + 2 * s, cy + 33 * s), (cx - 20 * s, cy + 13 * s), (cx - 38 * s, cy + 13 * s)]
    draw.polygon(body, fill=fill)
    if waves:
        for r in (16, 30):
            box = [cx + 6 * s - r * s, cy - r * s, cx + 6 * s + r * s, cy + r * s]
            draw.arc(box, start=-50, end=50, fill=fill, width=max(4, round(7 * s)))


# -- keys --------------------------------------------------------------------

def back():
    img, draw = _new()
    c = SIZE / 2
    draw.line([(c + 30, c), (c - 30, c)], fill=WHITE, width=11)
    draw.line([(c - 8, c - 26), (c - 34, c), (c - 8, c + 26)], fill=WHITE, width=11, joint="curve")
    return img


def plus_minus(sign: str, usable: bool, caption: str = ""):
    img, draw = _new()
    fill = WHITE if usable else DIM
    c, h = SIZE / 2, 30
    y = c - 8 if caption else c
    draw.line([(c - h, y), (c + h, y)], fill=fill, width=12)
    if sign == "+":
        draw.line([(c, y - h), (c, y + h)], fill=fill, width=12)
    if caption:
        _text(draw, (c, SIZE - 22), caption, 22, fill)
    return img


def arrow(direction: str, usable: bool, caption: str):
    """Balance step: arrow left (surroundings) or right (media)."""
    img, draw = _new()
    fill = WHITE if usable else DIM
    c, y = SIZE / 2, SIZE / 2 - 10
    d = -1 if direction == "left" else 1
    draw.line([(c - 30 * d, y), (c + 28 * d, y)], fill=fill, width=11)
    draw.line([(c + 6 * d, y - 24), (c + 32 * d, y), (c + 6 * d, y + 24)], fill=fill,
              width=11, joint="curve")
    _text(draw, (c, SIZE - 22), caption, 22, fill)
    return img


def _bar(draw, value, y, fill):
    """Horizontal slider with 11 ticks, knob at value (None = unknown)."""
    x0, x1 = 20, SIZE - 20
    draw.line([(x0, y), (x1, y)], fill=DIM, width=6)
    for i in range(11):
        x = x0 + (x1 - x0) * i / 10
        draw.line([(x, y - 9), (x, y - 5)], fill=DIM, width=2)
    if value is not None:
        x = x0 + (x1 - x0) * value / 10
        draw.line([(x0, y), (x, y)], fill=fill, width=6)
        draw.ellipse([x - 9, y - 9, x + 9, y + 9], fill=fill)


def side_value(letter: str, value, muted: bool):
    """Volume of one side: letter, value relative to the audiologist's 5, bar."""
    img, draw = _new()
    fill = WHITE if value is not None else DIM
    _text(draw, (SIZE / 2, 30), letter, 30, fill)
    if value is None:
        number = "-"
    elif value == 5:
        number = "0"
    else:
        number = f"{value - 5:+d}"
    _text(draw, (SIZE / 2, 72), number, 40, fill)
    _bar(draw, value, 116, fill)
    if muted:
        _strike(img)
    return img


def balance_value(value):
    img, draw = _new()
    fill = WHITE if value is not None else DIM
    _text(draw, (SIZE / 2, 28), "Balance", 22, fill)
    _text(draw, (SIZE / 2, 68), "-" if value is None else str(value), 40, fill)
    _bar(draw, value, 112, fill)
    _text(draw, (24, 132), "U", 16, DIM)
    _text(draw, (SIZE - 24, 132), "M", 16, DIM)
    return img


def mute(caption: str, muted: bool, usable: bool):
    img, draw = _new()
    fill = WHITE if usable else DIM
    _speaker(draw, SIZE / 2 - 4, SIZE / 2 - 12, 1.0, fill, waves=not muted)
    if muted:
        _strike(img, fill)
    _text(draw, (SIZE / 2, SIZE - 20), caption, 22, fill)
    return img


def phone_app():
    """'Open the app on the PC': phone outline with a slider inside."""
    img, draw = _new()
    c = SIZE / 2
    draw.rounded_rectangle([c - 26, 16, c + 26, 112], radius=10, outline=WHITE, width=7)
    draw.line([(c - 12, 64), (c + 12, 64)], fill=WHITE, width=5)
    draw.ellipse([c - 2 - 7, 57, c - 2 + 7, 71], fill=WHITE)
    _text(draw, (c, SIZE - 18), "App", 22)
    return img


def menu():
    """Main page key: three sliders (the hearing aids' settings)."""
    img, draw = _new()
    for y, knob in [(40, 0.35), (72, 0.65), (104, 0.5)]:
        x0, x1 = 22, SIZE - 22
        draw.line([(x0, y), (x1, y)], fill=WHITE, width=8)
        x = x0 + (x1 - x0) * knob
        draw.ellipse([x - 13, y - 13, x + 13, y + 13], fill=WHITE)
        draw.ellipse([x - 6, y - 6, x + 6, y + 6], fill=CLEAR)
    return img


def wrap(text: str, width: int = 11) -> list:
    lines, line = [], ""
    for word in text.split():
        if line and len(line) + 1 + len(word) > width:
            lines.append(line)
            line = word
        else:
            line = f"{line} {word}".strip()
    if line:
        lines.append(line)
    return lines


def status_ok():
    img, draw = _new()
    draw.line([(36, 74), (62, 100), (110, 46)], fill=WHITE, width=13, joint="curve")
    return img


def status_error(reason: str, hint: str):
    """What is wrong and what to do, as text on the key."""
    img, draw = _new()
    _text(draw, (SIZE / 2, 22), reason, 24)
    lines = wrap(hint)[:5]
    for i, line in enumerate(lines):
        _text(draw, (SIZE / 2, 52 + i * 21), line, 17)
    return img


def spinner(frame: int):
    img, draw = _new()
    margin = 24
    box = [margin, margin, SIZE - margin, SIZE - margin]
    draw.ellipse(box, outline=(255, 255, 255, 50), width=10)
    start = frame * (360 / SPINNER_FRAMES) - 90
    draw.arc(box, start=start, end=start + 100, fill=WHITE, width=10)
    return img


def spinner_frames() -> list:
    return [spinner(i) for i in range(SPINNER_FRAMES)]
