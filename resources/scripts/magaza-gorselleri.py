#!/usr/bin/env python3
"""Google Play mağaza görsellerini üretir.

- Telefon ekran görüntüleri: resources/design/magaza-ham/<dil>/*.png
  emülatör görüntüleri 1080x1920'lik (9:16) bir zemine ortalanır. Play uzun
  kenarın kısa kenarın en çok iki katı olmasını istiyor; ham görüntüler
  (1080x2400, Medium_Phone_API_37.0) bu oranı aşıyor.
- Öne çıkan görsel: 1024x500, turuncu zeminde beyaz K, KeyKey ve dilin
  kısa açıklaması.

Çıktı: fastlane/metadata/android/<dil>/images/ (phoneScreenshots/,
featureGraphic.png). Pillow gerekir.

Kullanım: python3 resources/scripts/magaza-gorselleri.py   (repo kökünden)
"""

from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[2]
RAW = ROOT / "resources" / "design" / "magaza-ham"
OUT = ROOT / "fastlane" / "metadata" / "android"
FONT = ROOT / "resources" / "assets" / "fonts" / "Figtree-ExtraBold.ttf"

ORANGE = (0xF2, 0x6B, 0x1D)
GROUND = (0xEC, 0xE9, 0xDF)
WHITE = (0xFF, 0xFF, 0xFF)

SHOT_SIZE = (1080, 1920)
SHOT_HEIGHT = 1760
FEATURE_SIZE = (1024, 500)
TAGLINES = {
    "tr-TR": "Hesapsız parola yöneticisi ve 2FA",
    "en-US": "Passwords and 2FA, no account",
}
# lib/app/ui/keykey_logo.dart'taki K yolu (100x100 kutu).
K_PATH = [(24, 14), (40, 14), (40, 44), (68, 14), (88, 14), (57, 47), (90, 86),
          (69, 86), (46, 58), (40, 64), (40, 86), (24, 86)]


def rounded(img: Image.Image, radius: int) -> Image.Image:
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, *img.size), radius, fill=255)
    out = img.convert("RGBA")
    out.putalpha(mask)
    return out


def screenshot(src: Path, dst: Path) -> None:
    shot = Image.open(src).convert("RGB")
    scale = SHOT_HEIGHT / shot.height
    shot = shot.resize((round(shot.width * scale), SHOT_HEIGHT), Image.LANCZOS)
    shot = rounded(shot, 48)
    canvas = Image.new("RGBA", SHOT_SIZE, GROUND + (255,))
    x = (SHOT_SIZE[0] - shot.width) // 2
    y = (SHOT_SIZE[1] - shot.height) // 2
    shadow = Image.new("RGBA", SHOT_SIZE, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle(
        (x, y + 12, x + shot.width, y + shot.height + 12), 48, fill=(0, 0, 0, 60))
    canvas = Image.alpha_composite(canvas, shadow.filter(ImageFilter.GaussianBlur(18)))
    canvas.alpha_composite(shot, (x, y))
    canvas.convert("RGB").save(dst, optimize=True)


def feature(locale: str, dst: Path) -> None:
    img = Image.new("RGB", FEATURE_SIZE, ORANGE)
    draw = ImageDraw.Draw(img)
    size, left, top = 300, 80, 100
    draw.polygon([(left + px * size / 100, top + py * size / 100) for px, py in K_PATH], fill=WHITE)
    title = ImageFont.truetype(str(FONT), 150)
    draw.text((420, 120), "KeyKey", font=title, fill=WHITE)
    # Alt yazı sağdan 48 piksel boşluk kalacak en büyük boyutta.
    room = FEATURE_SIZE[0] - 424 - 48
    points = 54
    while points > 20:
        tagline = ImageFont.truetype(str(FONT), points)
        if draw.textlength(TAGLINES[locale], font=tagline) <= room:
            break
        points -= 2
    draw.text((424, 300), TAGLINES[locale], font=tagline, fill=WHITE)
    img.save(dst, optimize=True)


def main() -> None:
    for locale in TAGLINES:
        images = OUT / locale / "images"
        shots = images / "phoneScreenshots"
        shots.mkdir(parents=True, exist_ok=True)
        for old in shots.glob("*.png"):
            old.unlink()
        sources = sorted((RAW / locale).glob("*.png"), key=lambda p: int(p.stem))
        for src in sources:
            screenshot(src, shots / src.name)
        feature(locale, images / "featureGraphic.png")
        print(f"{locale}: {len(sources)} ekran görüntüsü, öne çıkan görsel")


if __name__ == "__main__":
    main()
