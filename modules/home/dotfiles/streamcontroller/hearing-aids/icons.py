"""Key images, drawn with Pillow so no image files are needed.

White on transparent like the other keys, modelled on the Material Design
icons in Nerd Fonts: connected = Bluetooth rune with a dot on each side
(bluetooth-connect), not connected = rune struck through (bluetooth-off).
While connecting, a white arc turns around a smaller rune.
"""

from PIL import Image, ImageDraw

SIZE = 144  # drawn large, the app scales it down to the key
WHITE = (255, 255, 255, 255)
CLEAR = (0, 0, 0, 0)
SPINNER_FRAMES = 12


def _rune(draw: ImageDraw.ImageDraw, scale: float = 1.0) -> None:
    c = SIZE / 2
    h = 34 * scale          # half height
    w = 17 * scale          # half width of the arrow heads
    top, bottom = (c, c - h), (c, c + h)
    draw.line([(c - w, c - h / 2), (c + w, c + h / 2), bottom, top,
               (c + w, c - h / 2), (c - w, c + h / 2)],
              fill=WHITE, width=max(4, round(7 * scale)), joint="curve")


def idle(connected: bool) -> Image.Image:
    img = Image.new("RGBA", (SIZE, SIZE), CLEAR)
    draw = ImageDraw.Draw(img)
    scale = 1.35
    _rune(draw, scale)
    c = SIZE / 2
    if connected:
        r = 5 * scale
        for x in (c - 28 * scale, c + 28 * scale):
            draw.ellipse([x - r, c - r, x + r, c + r], fill=WHITE)
    else:
        # cut a gap around the slash first, so it reads as a separate stroke
        a, b = (c - 32 * scale, c - 32 * scale), (c + 32 * scale, c + 32 * scale)
        cut = Image.new("L", (SIZE, SIZE), 0)
        ImageDraw.Draw(cut).line([a, b], fill=255, width=round(20 * scale))
        img.paste(CLEAR, mask=cut)
        draw.line([a, b], fill=WHITE, width=round(7 * scale))
    return img


def spinner(frame: int) -> Image.Image:
    img = Image.new("RGBA", (SIZE, SIZE), CLEAR)
    draw = ImageDraw.Draw(img)
    _rune(draw, scale=0.95)
    margin = 12
    box = [margin, margin, SIZE - margin, SIZE - margin]
    draw.ellipse(box, outline=(255, 255, 255, 50), width=9)
    start = frame * (360 / SPINNER_FRAMES) - 90
    draw.arc(box, start=start, end=start + 100, fill=WHITE, width=9)
    return img


def spinner_frames() -> list:
    return [spinner(i) for i in range(SPINNER_FRAMES)]
