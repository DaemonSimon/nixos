"""Key images, drawn with Pillow so no image files are needed.

White on transparent like the other keys. The Bluetooth rune sits in the
middle; while connecting, a white arc turns around it.
"""

from PIL import Image, ImageDraw

SIZE = 144  # drawn large, the app scales it down to the key
WHITE = (255, 255, 255, 255)
DIM = (255, 255, 255, 110)   # not connected: same icon, just fainter
SPINNER_FRAMES = 12


def _rune(draw: ImageDraw.ImageDraw, color, scale: float = 1.0) -> None:
    c = SIZE / 2
    h = 34 * scale          # half height
    w = 17 * scale          # half width of the arrow heads
    top, bottom = (c, c - h), (c, c + h)
    width = max(4, round(7 * scale))
    draw.line([(c - w, c - h / 2), (c + w, c + h / 2), bottom, top,
               (c + w, c - h / 2), (c - w, c + h / 2)],
              fill=color, width=width, joint="curve")


def idle(connected: bool) -> Image.Image:
    img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    _rune(ImageDraw.Draw(img), WHITE if connected else DIM)
    return img


def spinner(frame: int) -> Image.Image:
    img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    _rune(draw, WHITE, scale=0.72)
    margin = 22
    box = [margin, margin, SIZE - margin, SIZE - margin]
    draw.ellipse(box, outline=(255, 255, 255, 50), width=8)
    start = frame * (360 / SPINNER_FRAMES) - 90
    draw.arc(box, start=start, end=start + 100, fill=WHITE, width=8)
    return img


def spinner_frames() -> list:
    return [spinner(i) for i in range(SPINNER_FRAMES)]
