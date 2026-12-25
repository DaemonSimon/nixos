"""Key images, drawn with Pillow so no image files are needed.

White on transparent like the other keys. Deafen = headphones, Mute =
microphone; while that one is on, the symbol is struck through (same look
as the hearing aids key). Faint when Vesktop / the bridge is not reachable.
"""

from PIL import Image, ImageDraw

SIZE = 144  # drawn large, the app scales it down to the key
CLEAR = (0, 0, 0, 0)
LINE = 11   # stroke width


def _color(available: bool):
    return (255, 255, 255, 255 if available else 110)


def _strike(img: Image.Image, color) -> None:
    """Diagonal stroke with a transparent gap around it."""
    a, b = (30, 30), (SIZE - 30, SIZE - 30)
    cut = Image.new("L", (SIZE, SIZE), 0)
    ImageDraw.Draw(cut).line([a, b], fill=255, width=LINE * 3)
    img.paste(CLEAR, mask=cut)
    ImageDraw.Draw(img).line([a, b], fill=color, width=LINE)


def headphones(deafened: bool, available: bool = True) -> Image.Image:
    img = Image.new("RGBA", (SIZE, SIZE), CLEAR)
    draw = ImageDraw.Draw(img)
    color = _color(available)
    # head band: upper half circle, running down into the ear cups
    draw.arc([28, 26, 116, 114], start=180, end=360, fill=color, width=LINE)
    draw.line([(33, 70), (33, 92)], fill=color, width=LINE)
    draw.line([(111, 70), (111, 92)], fill=color, width=LINE)
    # ear cups
    draw.rounded_rectangle([28, 78, 52, 118], radius=9, fill=color)
    draw.rounded_rectangle([92, 78, 116, 118], radius=9, fill=color)
    if deafened:
        _strike(img, color)
    return img


def microphone(muted: bool, available: bool = True) -> Image.Image:
    img = Image.new("RGBA", (SIZE, SIZE), CLEAR)
    draw = ImageDraw.Draw(img)
    color = _color(available)
    draw.rounded_rectangle([56, 22, 88, 84], radius=16, fill=color)   # capsule
    draw.arc([40, 44, 104, 100], start=0, end=180, fill=color, width=LINE)
    draw.line([(72, 100), (72, 120)], fill=color, width=LINE)          # stem
    draw.line([(54, 122), (90, 122)], fill=color, width=LINE)          # foot
    if muted:
        _strike(img, color)
    return img
