"""Key images, drawn with Pillow so no image files are needed.

White on transparent like the other keys; struck through while muted.
Full mute = plain microphone. Discord mute = small microphone in a speech
bubble ("voice chat"), so the two keys can be told apart at a glance.
"""

from PIL import Image, ImageDraw

SIZE = 144  # drawn large, the app scales it down to the key
WHITE = (255, 255, 255, 255)
CLEAR = (0, 0, 0, 0)
LINE = 11   # stroke width


def _strike(img: Image.Image) -> None:
    """Diagonal stroke with a transparent gap around it."""
    a, b = (30, 30), (SIZE - 30, SIZE - 30)
    cut = Image.new("L", (SIZE, SIZE), 0)
    ImageDraw.Draw(cut).line([a, b], fill=255, width=LINE * 3)
    img.paste(CLEAR, mask=cut)
    ImageDraw.Draw(img).line([a, b], fill=WHITE, width=LINE)


def _mic(draw, cx, top, s, line):
    """Microphone with its top at `top`, `s` = scale (1.0 = 100 px tall)."""
    draw.rounded_rectangle([cx - 16 * s, top, cx + 16 * s, top + 62 * s],
                           radius=16 * s, fill=WHITE)
    draw.arc([cx - 32 * s, top + 22 * s, cx + 32 * s, top + 78 * s],
             start=0, end=180, fill=WHITE, width=line)
    draw.line([(cx, top + 78 * s), (cx, top + 98 * s)], fill=WHITE, width=line)
    draw.line([(cx - 18 * s, top + 100 * s), (cx + 18 * s, top + 100 * s)],
              fill=WHITE, width=line)


def full_mute(muted: bool) -> Image.Image:
    img = Image.new("RGBA", (SIZE, SIZE), CLEAR)
    _mic(ImageDraw.Draw(img), SIZE / 2, 22, 1.0, LINE)
    if muted:
        _strike(img)
    return img


def discord_mute(muted: bool) -> Image.Image:
    img = Image.new("RGBA", (SIZE, SIZE), CLEAR)
    draw = ImageDraw.Draw(img)
    # speech bubble with a tail bottom left
    draw.rounded_rectangle([18, 22, 126, 108], radius=22, outline=WHITE, width=9)
    draw.polygon([(34, 100), (34, 128), (62, 104)], fill=WHITE)
    _mic(draw, SIZE / 2, 34, 0.58, 7)
    if muted:
        _strike(img)
    return img
