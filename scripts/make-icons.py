#!/usr/bin/env python3
"""Every icon of the phone app, from the desktop's own icon (a clock floating on a wave).

    python3 -I scripts/make-icons.py assets/brand/source.png .

The source is the desktop's `app/icons/source.png`: a 1024 px canvas, the rounded tile inside it with
transparent corners, a vertical blue-to-teal gradient and the white glyph. Each platform wants
something else from it, so the tile is taken apart once:

- the gradient, fitted per channel as a linear function of x and y on the tile's background pixels
  (mean error under one step), so it can be drawn full-bleed or on a larger canvas;
- the glyph as white with an alpha, solved from `pixel = a * white + (1 - a) * gradient`.

Then:
- iOS: the AppIcon set in Xcode's single-size form with Apple's three appearances (asked 1405/09/17:
  "match the icon follow the apple design: when it's dark mode, go to dark mode, or it's glass, change
  it to glass"): the tile full-bleed and opaque (iOS draws the corners); dark, the glyph in the tile's
  gradient on transparency (iOS lays its own dark backing under it); tinted, the white glyph on black
  (iOS tints it by its gray, and iOS 26 makes its clear, glass look from these). And the launch image;
- Android: the adaptive icon (gradient background, glyph foreground, the same glyph as the themed
  monochrome layer: Android's tinted icon), its night variant (a dark backing and the glyph in the
  gradient, for launchers that follow dark mode), the legacy square icon for API 24-25, and the
  notification's white glyph;
- the app itself: `assets/brand/icon.png`, the full-bleed tile its mark draws (`ShenavarMark`);
- the skin-matched icons (asked 1405/09/17), from `scripts/skin-icons.json`: per skin, the same glyph on that skin's
  gradient (Christmas's with a Santa Claus hat). iOS: an alternate `AppIcon-<skin>` set (any, dark, tinted), listed in the project's
  `ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES`; Android 8+: an adaptive icon `ic_launcher_<skin>` (a gradient
  shape behind the glyph) and an `activity-alias` per skin in the manifest, between the `skin icons` markers.

Needs Pillow and NumPy.
"""

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

TILE = (79, 945)  # the tile's bounds in the 1024 px source, both axes
GLYPH = (235, 787, 225, 826)  # the clock and the wave: x0, x1, y0, y1 in the source


def load(path):
    src = np.asarray(Image.open(path).convert("RGBA")).astype(np.float64)
    if src.shape[:2] != (1024, 1024):
        sys.exit(f"{path}: expected 1024x1024, got {src.shape[1]}x{src.shape[0]}")
    return src


def fit_gradient(src):
    """Coefficients c such that rgb(x, y) = c[0] + c[1] x + c[2] y, from the tile's background."""
    rgb, a = src[..., :3], src[..., 3]
    ys, xs = np.mgrid[0:1024, 0:1024]
    bg = (a == 255) & (rgb.min(axis=2) < 190)
    design = np.stack([np.ones(bg.sum()), xs[bg], ys[bg]], 1)
    coef, *_ = np.linalg.lstsq(design, rgb[bg], rcond=None)
    return coef


def gradient(coef, size, lo, hi):
    """The gradient over the source square [lo, hi) on both axes, drawn at `size` px."""
    t = lo + (np.arange(size) + 0.5) * (hi - lo) / size
    ys, xs = np.meshgrid(t, t, indexing="ij")
    rgb = coef[0] + xs[..., None] * coef[1] + ys[..., None] * coef[2]
    return np.clip(rgb, 0, 255)


def glyph_alpha(src, coef):
    """The white glyph's coverage over the whole source, 0..1."""
    rgb, a = src[..., :3], src[..., 3] / 255.0
    bg = gradient(coef, 1024, 0, 1024)
    cov = (rgb - bg) / np.maximum(255 - bg, 1)
    # The wave is white at 91% (alpha 233 in the source); drawn alone it would look gray, so the
    # coverage is scaled to make the glyph's strongest pixels fully white.
    cov = np.clip(cov.mean(axis=2) * a / 0.915, 0, 1)
    # Only around the glyph: the tile also has a hairline highlight inside its rounded edge.
    mask = np.zeros_like(cov)
    x0, x1, y0, y1 = GLYPH
    mask[y0 - 10 : y1 + 10, x0 - 10 : x1 + 10] = 1
    return cov * mask


def to_img(rgb, alpha=None):
    rgb = np.clip(np.rint(rgb), 0, 255).astype(np.uint8)
    if alpha is None:
        return Image.fromarray(rgb, "RGB")
    a = np.clip(np.rint(alpha * 255), 0, 255).astype(np.uint8)
    return Image.fromarray(np.dstack([rgb, a]), "RGBA")


def full_bleed(src, coef, alpha):
    """The tile, square and opaque: the gradient over the tile's bounds with the glyph on it."""
    lo, hi = TILE
    bg = gradient(coef, 1024, lo, hi)
    a = np.asarray(Image.fromarray((alpha[lo:hi, lo:hi] * 255).astype(np.uint8)).resize((1024, 1024), Image.LANCZOS))
    a = a.astype(np.float64)[..., None] / 255.0
    return to_img(bg * (1 - a) + 255 * a)


def glyph_on(canvas_px, tile_px, alpha):
    """The white glyph alone on a transparent canvas, the tile scaled to `tile_px`, centered."""
    lo, hi = TILE
    a = Image.fromarray((alpha[lo:hi, lo:hi] * 255).astype(np.uint8)).resize((tile_px, tile_px), Image.LANCZOS)
    out = Image.new("L", (canvas_px, canvas_px), 0)
    off = (canvas_px - tile_px) // 2
    out.paste(a, (off, off))
    white = Image.new("RGB", (canvas_px, canvas_px), (255, 255, 255))
    white.putalpha(out)
    return white


def colored(canvas_px, tile_px, alpha, coef, lift=0.12):
    """The glyph alone in the tile's own gradient (a little lighter, to read on a dark backing),
    on a transparent canvas, the tile scaled to `tile_px`, centered."""
    lo, hi = TILE
    a = Image.fromarray((alpha[lo:hi, lo:hi] * 255).astype(np.uint8)).resize((tile_px, tile_px), Image.LANCZOS)
    out = Image.new("L", (canvas_px, canvas_px), 0)
    off = (canvas_px - tile_px) // 2
    out.paste(a, (off, off))
    # The gradient over the canvas as the tile spans it: past the tile's bounds by the same ratio.
    pad = (hi - lo) * (canvas_px / tile_px - 1) / 2
    rgb = gradient(coef, canvas_px, lo - pad, hi + pad)
    rgb = rgb + (255 - rgb) * lift
    img = to_img(rgb)
    img.putalpha(out)
    return img


def dark_backing(px):
    """Android's night background: near-black, a touch lighter at the top, as iOS's dark icons."""
    t = (np.arange(px) + 0.5)[:, None, None] / px
    top, bottom = np.array([44, 44, 48]), np.array([12, 12, 14])
    rgb = top * (1 - t) + bottom * t
    return to_img(np.broadcast_to(rgb, (px, px, 3)))


def rounded(img, radius_ratio=0.2237):
    """`img` with iOS-like rounded corners (transparent outside), for the launch image."""
    n = img.size[0]
    big = 4 * n
    yy, xx = np.mgrid[0:big, 0:big] + 0.5
    r = radius_ratio * big
    # A superellipse-ish corner: exponent 5 reads close to Apple's continuous corner.
    def inside(c):
        d = np.maximum(np.abs(c - big / 2) - (big / 2 - r), 0) / r
        return d
    dx, dy = inside(xx), inside(yy)
    m = ((dx**5 + dy**5) <= 1).astype(np.uint8) * 255
    mask = Image.fromarray(m).resize((n, n), Image.LANCZOS)
    out = img.convert("RGBA")
    out.putalpha(mask)
    return out


def hex_rgb(h):
    return np.array([int(h[i : i + 2], 16) for i in (0, 2, 4)], dtype=np.float64)


def vertical(px, top, bottom):
    t = (np.arange(px) + 0.5)[:, None, None] / px
    return np.broadcast_to(top * (1 - t) + bottom * t, (px, px, 3)).copy()


def glyph_mask(alpha, px):
    lo, hi = TILE
    a = Image.fromarray((alpha[lo:hi, lo:hi] * 255).astype(np.uint8)).resize((px, px), Image.LANCZOS)
    return np.asarray(a).astype(np.float64)[..., None] / 255.0


def skin_tile(alpha, icon, px=1024):
    """A skin's icon, square and opaque: its gradient with the glyph in its color."""
    a = glyph_mask(alpha, px)
    bg = vertical(px, hex_rgb(icon["top"]), hex_rgb(icon["bottom"]))
    return to_img(bg * (1 - a) + hex_rgb(icon["glyph"]) * a)


def skin_dark(alpha, icon, px=1024):
    """iOS's dark appearance for a skin's icon: the glyph alone, in the skin's gradient a little lighter (or in
    its own color when the tile is dark already), on transparency."""
    top, bottom = hex_rgb(icon["top"]), hex_rgb(icon["bottom"])
    if ((top + bottom) / 2).mean() < 64:
        rgb = np.broadcast_to(hex_rgb(icon["glyph"]), (px, px, 3)).copy()
    else:
        rgb = vertical(px, top, bottom)
        rgb = rgb + (255 - rgb) * 0.12
    img = to_img(rgb)
    img.putalpha(Image.fromarray((glyph_mask(alpha, px)[..., 0] * 255).astype(np.uint8)))
    return img


def bezier(p0, c1, c2, p1, n=48):
    """A cubic segment's points after its start."""
    out = []
    for i in range(1, n + 1):
        t = i / n
        u = 1 - t
        out.append(
            (
                u**3 * p0[0] + 3 * u * u * t * c1[0] + 3 * u * t * t * c2[0] + t**3 * p1[0],
                u**3 * p0[1] + 3 * u * u * t * c1[1] + 3 * u * t * t * c2[1] + t**3 * p1[1],
            )
        )
    return out


def hat_layer(hat, px, gray=False):
    """Christmas's Santa Claus hat (asked 1405/09/21) over a `px` tile, on transparency: the red body
    edged in fur white, the fur brim and the pompom, from `skin-icons.json`'s 512 grid (the in-app
    preview, `MarkPainter`, draws the same path). `gray`: for iOS's tinted icon, the body a mid gray."""
    ss = 4
    k = px * ss / 512
    img = Image.new("RGBA", (px * ss, px * ss), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    fur = tuple(int(c) for c in hex_rgb(hat["fur"])) + (255,)
    red = (128, 128, 128, 255) if gray else tuple(int(c) for c in hex_rgb(hat["red"])) + (255,)
    start = hat["body"][0]
    body, cur = [tuple(start)], start
    for seg in hat["body"][1:]:
        body += bezier(cur, seg[0:2], seg[2:4], seg[4:6])
        cur = seg[4:6]
    body = [(x * k, y * k) for x, y in body]
    d.polygon(body, fill=red)
    d.line(body + body[:2], fill=fur, width=max(1, round(hat["edge"] * k)), joint="curve")
    cx, cy, w, h, deg = hat["brim"]
    r, a = h / 2, np.radians(deg)
    ring = []
    for ox, a0 in ((w / 2 - r, -np.pi / 2), (-(w / 2 - r), np.pi / 2)):
        for t in np.linspace(0, np.pi, 24):
            ring.append((ox + r * np.cos(a0 + t), r * np.sin(a0 + t)))
    d.polygon(
        [((cx + x * np.cos(a) - y * np.sin(a)) * k, (cy + x * np.sin(a) + y * np.cos(a)) * k) for x, y in ring],
        fill=fur,
    )
    x, y, r = hat["pompom"]
    d.ellipse([(x - r) * k, (y - r) * k, (x + r) * k, (y + r) * k], fill=fur)
    return img.resize((px, px), Image.LANCZOS)


def with_hat(img, icon, gray=False):
    """`img` (a tile, or a glyph on transparency, the tile filling it) with the skin's hat, if it has one."""
    if "hat" not in icon:
        return img
    out = img.convert("RGBA")
    out.alpha_composite(hat_layer(icon["hat"], img.size[0], gray))
    return out.convert(img.mode) if img.mode in ("RGB", "L") else out


def colored_glyph(canvas_px, tile_px, alpha, color):
    """The glyph alone in one color on a transparent canvas (Android's foreground for a non-white glyph)."""
    g = glyph_on(canvas_px, tile_px, alpha)
    solid = Image.new("RGB", g.size, tuple(int(c) for c in hex_rgb(color)))
    solid.putalpha(g.getchannel("A"))
    return solid


def replace_between(text, start, end, body):
    i, j = text.index(start), text.index(end)
    return text[: i + len(start)] + body + text[j:]


DENSITIES = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    src_path, root = Path(sys.argv[1]), Path(sys.argv[2])
    src = load(src_path)
    coef = fit_gradient(src)
    alpha = glyph_alpha(src, coef)
    tile = full_bleed(src, coef, alpha)
    written = []

    def save(img, rel):
        p = root / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        img.save(p, optimize=True)
        written.append(rel)

    # The app's own mark.
    save(tile.resize((512, 512), Image.LANCZOS), "assets/brand/icon.png")

    # iOS: one 1024 px image per appearance; Xcode makes the other sizes.
    iconset = root / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    for old in iconset.glob("Icon-App-*.png"):
        old.unlink()
    rel = iconset.relative_to(root)
    save(tile, f"{rel}/AppIcon.png")
    save(colored(1024, 1024, alpha, coef), f"{rel}/AppIcon-Dark.png")
    tinted = glyph_on(1024, 1024, alpha)
    black = Image.new("RGB", (1024, 1024), (0, 0, 0))
    black.paste(tinted, (0, 0), tinted)
    save(black.convert("L"), f"{rel}/AppIcon-Tinted.png")

    def entry(name, look=None):
        e = {"filename": name, "idiom": "universal", "platform": "ios", "size": "1024x1024"}
        if look:
            e["appearances"] = [{"appearance": "luminosity", "value": look}]
        return e

    contents = {
        "images": [entry("AppIcon.png"), entry("AppIcon-Dark.png", "dark"), entry("AppIcon-Tinted.png", "tinted")],
        "info": {"author": "xcode", "version": 1},
    }
    (iconset / "Contents.json").write_text(json.dumps(contents, indent=2) + "\n")
    written.append(f"{rel}/Contents.json")
    # The launch image: the mark at 96 pt, rounded, centered by the storyboard; in dark mode the
    # dark icon on its backing, as the home screen showed it.
    launch = "ios/Runner/Assets.xcassets/LaunchImage.imageset"
    dark_tile = dark_backing(1024)
    glyph = colored(1024, 1024, alpha, coef)
    dark_tile.paste(glyph, (0, 0), glyph)
    images = []
    for scale in (1, 2, 3):
        suffix = "" if scale == 1 else f"@{scale}x"
        save(rounded(tile.resize((96 * scale, 96 * scale), Image.LANCZOS)), f"{launch}/LaunchImage{suffix}.png")
        save(rounded(dark_tile.resize((96 * scale, 96 * scale), Image.LANCZOS)), f"{launch}/LaunchImage-Dark{suffix}.png")
        images.append({"idiom": "universal", "filename": f"LaunchImage{suffix}.png", "scale": f"{scale}x"})
        images.append(
            {
                "idiom": "universal",
                "filename": f"LaunchImage-Dark{suffix}.png",
                "scale": f"{scale}x",
                "appearances": [{"appearance": "luminosity", "value": "dark"}],
            }
        )
    (root / launch / "Contents.json").write_text(
        json.dumps({"images": images, "info": {"author": "xcode", "version": 1}}, indent=2) + "\n"
    )

    # Android. Adaptive layers are 108 dp; the mask shows the middle 72 dp, so the tile is drawn at
    # 72 dp (the glyph's farthest point is then 32.7 dp from the center, inside the 33 dp safe circle).
    res = "android/app/src/main/res"
    for name, k in DENSITIES.items():
        canvas, tile_px = round(108 * k), round(72 * k)
        lo, hi = TILE
        # The background spans 108 dp, so the gradient runs past the tile's bounds by the same ratio.
        pad = (hi - lo) * (108 / 72 - 1) / 2
        save(to_img(gradient(coef, canvas, lo - pad, hi + pad)), f"{res}/mipmap-{name}/ic_launcher_background.png")
        save(glyph_on(canvas, tile_px, alpha), f"{res}/mipmap-{name}/ic_launcher_foreground.png")
        save(dark_backing(canvas), f"{res}/mipmap-{name}/ic_launcher_background_night.png")
        save(colored(canvas, tile_px, alpha, coef), f"{res}/mipmap-{name}/ic_launcher_foreground_night.png")
        # Legacy (API 24-25): the desktop's rounded tile as it is, 48 dp.
        legacy = Image.fromarray(src.astype(np.uint8), "RGBA").resize((round(48 * k),) * 2, Image.LANCZOS)
        save(legacy, f"{res}/mipmap-{name}/ic_launcher.png")
        # The launch screen's mark before Android 12 (later ones draw the adaptive icon themselves).
        save(rounded(tile.resize((round(96 * k),) * 2, Image.LANCZOS)), f"{res}/drawable-{name}/launch_mark.png")
        save(
            rounded(dark_tile.resize((round(96 * k),) * 2, Image.LANCZOS)),
            f"{res}/drawable-night-{name}/launch_mark.png",
        )
        # The notification's small icon: the glyph alone, white, 21 dp tall on a 24 dp canvas (the
        # glyph is 601 of the tile's 866 px, so the tile is drawn larger than the canvas and cropped).
        save(glyph_on(round(24 * k), round(21 * k * 866 / 601), alpha), f"{res}/drawable-{name}/ic_stat_shenavar.png")
    adaptive = (
        '<?xml version="1.0" encoding="utf-8"?>\n'
        "<!-- Made by scripts/make-icons.py from assets/brand/source.png (the desktop's icon). -->\n"
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@mipmap/ic_launcher_background"/>\n'
        '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
        '    <monochrome android:drawable="@mipmap/ic_launcher_foreground"/>\n'
        "</adaptive-icon>\n"
    )
    p = root / res / "mipmap-anydpi-v26/ic_launcher.xml"
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(adaptive)
    written.append(str(p.relative_to(root)))
    # Dark mode: the night backing and the colored glyph; themed icons keep the white glyph.
    night = adaptive.replace("@mipmap/ic_launcher_background\"", "@mipmap/ic_launcher_background_night\"").replace(
        '<foreground android:drawable="@mipmap/ic_launcher_foreground"/>',
        '<foreground android:drawable="@mipmap/ic_launcher_foreground_night"/>',
    )
    p = root / res / "mipmap-night-anydpi-v26/ic_launcher.xml"
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(night)
    written.append(str(p.relative_to(root)))

    # The skin-matched icons.
    icons = json.loads((root / "scripts/skin-icons.json").read_text())["icons"]
    tinted_img = black.convert("L")
    for old in (root / "ios/Runner/Assets.xcassets").glob("AppIcon-*.appiconset"):
        for f in old.iterdir():
            f.unlink()
        old.rmdir()
    for old in (root / res).glob("*/ic_launcher_foreground_*.png"):
        if old.stem != "ic_launcher_foreground_night":  # the main icon's own
            old.unlink()
    for old in (root / res).glob("*/ic_launcher_bg_*.xml"):
        old.unlink()
    for old in (root / res / "mipmap-anydpi-v26").glob("ic_launcher_*.xml"):
        old.unlink()
    aliases, names, fallback = [], [], []
    for icon in icons:
        sid = icon["id"]
        rel = f"ios/Runner/Assets.xcassets/AppIcon-{sid}.appiconset"
        save(with_hat(skin_tile(alpha, icon), icon), f"{rel}/AppIcon.png")
        save(with_hat(skin_dark(alpha, icon), icon), f"{rel}/AppIcon-Dark.png")
        save(with_hat(tinted_img, icon, gray=True), f"{rel}/AppIcon-Tinted.png")
        (root / rel / "Contents.json").write_text(json.dumps(contents, indent=2) + "\n")
        names.append(f"AppIcon-{sid}")
        # Android: the gradient as a shape behind the glyph (white, or the skin's color).
        bg = (
            '<?xml version="1.0" encoding="utf-8"?>\n'
            "<!-- Made by scripts/make-icons.py from scripts/skin-icons.json. -->\n"
            '<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="rectangle">\n'
            f'    <gradient android:angle="270" android:startColor="#FF{icon["top"]}" android:endColor="#FF{icon["bottom"]}"/>\n'
            "</shape>\n"
        )
        p = root / res / f"drawable/ic_launcher_bg_{sid}.xml"
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(bg)
        fg = "@mipmap/ic_launcher_foreground"
        if icon["glyph"].upper() != "FFFFFF" or "hat" in icon:
            fg = f"@mipmap/ic_launcher_foreground_{sid}"
            for name, k in DENSITIES.items():
                canvas, tile_px = round(108 * k), round(72 * k)
                img = colored_glyph(canvas, tile_px, alpha, icon["glyph"])
                if "hat" in icon:
                    off = (canvas - tile_px) // 2
                    img.alpha_composite(hat_layer(icon["hat"], tile_px), (off, off))
                save(img, f"{res}/mipmap-{name}/ic_launcher_foreground_{sid}.png")
        p = root / res / f"mipmap-anydpi-v26/ic_launcher_{sid}.xml"
        p.write_text(
            '<?xml version="1.0" encoding="utf-8"?>\n'
            "<!-- Made by scripts/make-icons.py from scripts/skin-icons.json. -->\n"
            '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
            f'    <background android:drawable="@drawable/ic_launcher_bg_{sid}"/>\n'
            f'    <foreground android:drawable="{fg}"/>\n'
            '    <monochrome android:drawable="@mipmap/ic_launcher_foreground"/>\n'
            "</adaptive-icon>\n"
        )
        fallback.append(f'    <item name="ic_launcher_{sid}" type="mipmap">@mipmap/ic_launcher</item>\n')
        aliases.append(
            f'        <activity-alias android:name=".Icon_{sid}" android:targetActivity=".MainActivity"\n'
            f'            android:enabled="false" android:exported="true" android:icon="@mipmap/ic_launcher_{sid}">\n'
            "            <intent-filter>\n"
            '                <action android:name="android.intent.action.MAIN"/>\n'
            '                <category android:name="android.intent.category.LAUNCHER"/>\n'
            "            </intent-filter>\n"
            "        </activity-alias>\n"
        )
    # Before Android 8 there are no adaptive icons: each skin's name stands for the main icon (the app
    # doesn't offer the choice there).
    p = root / res / "values/skin_icons.xml"
    p.write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        "<!-- Made by scripts/make-icons.py: below Android 8 a skin's icon is the main one. -->\n"
        "<resources>\n" + "".join(fallback) + "</resources>\n"
    )
    manifest = root / "android/app/src/main/AndroidManifest.xml"
    manifest.write_text(
        replace_between(
            manifest.read_text(),
            "<!-- skin icons: made by scripts/make-icons.py -->\n",
            "        <!-- /skin icons -->",
            "".join(aliases),
        )
    )
    pbx = root / "ios/Runner.xcodeproj/project.pbxproj"
    text = pbx.read_text()
    text = "\n".join(l for l in text.split("\n") if "ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES" not in l)
    text = text.replace(
        "ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;",
        "ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;\n\t\t\t\tASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES = \""
        + " ".join(names)
        + "\";",
    )
    pbx.write_text(text)
    print(f"{len(icons)} skin icons")

    top, bottom = gradient(coef, 2, TILE[0], TILE[1])[[0, 1], 0]
    print(f"gradient: top #{''.join(f'{round(c):02x}' for c in top)} bottom #{''.join(f'{round(c):02x}' for c in bottom)}")
    print(f"{len(written)} files")


if __name__ == "__main__":
    main()
