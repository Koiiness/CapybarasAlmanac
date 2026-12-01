#!/usr/bin/env python3
"""Builds the Capybaras' Almanac brand SVGs from icon.svg, and renders PNG previews.

Run on a Mac:  python3 branding/source/build.py
Needs only Xcode's command line tools (swiftc). Text is converted to outlines with
CoreText (Georgia, which ships with macOS and Windows), so the SVGs need no fonts.
Edit the words, sizes and colours below, then run it again.
"""
import os, re, subprocess, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.dirname(HERE)
PNG = os.path.join(OUT, "png")
BIN = os.path.join(tempfile.gettempdir(), "capybaras-almanac-brand-tools")

# Palette (see brand-guide.md)
INK = "#3B2414"        # Ink Brown
PARCH = "#F6E7C1"      # Parchment
GOLD = "#E2B04A"       # Almanac Gold
GOLD_DEEP = "#9C6B22"  # Old Gold (gold that reads on light backgrounds)
GOLD_HI = "#F5D27A"    # Gilt Highlight
TEAL_HI = "#2E6A75"
TEAL = "#1E4650"       # Dusk Teal
TEAL_DEEP = "#143039"  # Deep Teal

TAGLINE = "Your next step, without the grind."
FEATURES = ["Next up", "Gear", "Bags", "Gold", "Professions", "Talents"]
CAP = 0.692  # Georgia Bold cap height, in em


def tool(name):
    os.makedirs(BIN, exist_ok=True)
    exe = os.path.join(BIN, name)
    src = os.path.join(HERE, name + ".swift")
    if not os.path.exists(exe) or os.path.getmtime(exe) < os.path.getmtime(src):
        subprocess.run(["swiftc", "-O", src, "-o", exe], check=True)
    return exe


def outline(text, font, size, tracking=0):
    out = subprocess.run([tool("outline"), font, str(size), str(tracking), text],
                         check=True, capture_output=True, text=True).stdout.split("\n")
    return float(out[0]), out[1]


def text(s, x, y, size, fill, font="Georgia-Bold", tracking=0, anchor="start", opacity=None):
    """Outlined text. Returns (svg, width). y is the baseline."""
    w, d = outline(s, font, size, tracking)
    if anchor == "middle":
        x -= w / 2
    elif anchor == "end":
        x -= w
    op = f' opacity="{opacity}"' if opacity is not None else ""
    return f'<path transform="translate({x:.1f} {y:.1f})" fill="{fill}"{op} d="{d}"/>', w


def almanac_line(x0, x1, baseline, size, color, rule, tracking=None):
    """'ALMANAC' centred between x0 and x1, with gilt rules either side ending in a diamond."""
    tracking = size * 0.44 if tracking is None else tracking
    w, _ = outline("ALMANAC", "Georgia-Bold", size, tracking)
    cx = (x0 + x1) / 2
    svg, _ = text("ALMANAC", cx, baseline, size, color, tracking=tracking, anchor="middle")
    ry = baseline - size * CAP / 2
    gap = size * 0.55
    d = size * 0.16
    a, b = cx - w / 2 - gap, cx + w / 2 + gap
    parts = [svg]
    if a - x0 > size:
        parts.append(
            f'<g fill="{rule}">'
            f'<rect x="{x0:.1f}" y="{ry - 1.5:.1f}" width="{a - x0 - d:.1f}" height="3" rx="1.5"/>'
            f'<rect x="{b + d:.1f}" y="{ry - 1.5:.1f}" width="{x1 - b - d:.1f}" height="3" rx="1.5"/>'
            f'<path d="M{a - d:.1f} {ry:.1f}L{a:.1f} {ry - d:.1f}L{a + d:.1f} {ry:.1f}L{a:.1f} {ry + d:.1f}Z'
            f'M{b - d:.1f} {ry:.1f}L{b:.1f} {ry - d:.1f}L{b + d:.1f} {ry:.1f}L{b:.1f} {ry + d:.1f}Z"/></g>')
    return "".join(parts)


# ---- the icon art, reused everywhere ----
ICON = open(os.path.join(OUT, "icon.svg")).read()
DEFS = re.search(r"<defs>(.*?)</defs>", ICON, re.S).group(1)
FRAME = re.search(r"<!-- Frame -->(.*?)<!-- ART -->", ICON, re.S).group(1)
ART = re.search(r"<!-- ART -->(.*?)<!-- /ART -->", ICON, re.S).group(1)


def framed_icon(x, y, size):
    s = size / 400
    return f'<g transform="translate({x:.1f} {y:.1f}) scale({s:.4f})">{FRAME}{ART}</g>'


def svg(w, h, title, body, defs=""):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}" role="img">\n'
            f'  <title>{title}</title>\n  <defs>{DEFS}{defs}</defs>\n  {body}\n</svg>\n')


def write(name, content):
    with open(os.path.join(OUT, name), "w") as f:
        f.write(content)


def stars(points, color=GOLD_HI):
    """Four-point sparkles: (x, y, radius, opacity)."""
    out = []
    for x, y, r, o in points:
        k = r * 0.14
        out.append(f'<path fill="{color}" opacity="{o}" d="M{x} {y - r}Q{x + k} {y - k} {x + r} {y}'
                   f'Q{x + k} {y + k} {x} {y + r}Q{x - k} {y + k} {x - r} {y}Q{x - k} {y - k} {x} {y - r}Z"/>')
    return "".join(out)


TITLE = "Capybaras' Almanac"

# ---- icon-round.svg ----
round_body = (
    '<circle cx="200" cy="200" r="196" fill="url(#frame)"/>'
    '<circle cx="200" cy="200" r="180" fill="url(#bg)"/>'
    f'<g transform="translate(200 206) scale(0.82) translate(-200 -214)">{ART}</g>')
write("icon-round.svg", svg(400, 400, TITLE, round_body))

# ---- logos ----
def logo_horizontal(dark):
    c1, c2, rule = (PARCH, GOLD, GOLD) if dark else (INK, GOLD_DEEP, "#C9A04A")
    icon = 240
    x = icon + 40
    l1, w1 = text("Capybaras’", x, 122, 110, c1)
    l2 = almanac_line(x + 4, x + w1 - 2, 204, 46, c2, rule)
    W = round(x + w1 + 12)
    return svg(W, icon, TITLE, framed_icon(0, 0, icon) + l1 + l2)


def logo_stacked(dark):
    c1, c2, rule = (PARCH, GOLD, GOLD) if dark else (INK, GOLD_DEEP, "#C9A04A")
    w1, _ = outline("Capybaras’", "Georgia-Bold", 110)
    W = round(w1 + 40)
    icon = 260
    l1, _ = text("Capybaras’", W / 2, icon + 106, 110, c1, anchor="middle")
    l2 = almanac_line(W / 2 - w1 / 2 + 4, W / 2 + w1 / 2 - 2, icon + 190, 46, c2, rule)
    return svg(W, icon + 210, TITLE, framed_icon(W / 2 - icon / 2, 0, icon) + l1 + l2)


write("logo-horizontal.svg", logo_horizontal(False))
write("logo-horizontal-dark.svg", logo_horizontal(True))
write("logo-stacked.svg", logo_stacked(False))
write("logo-stacked-dark.svg", logo_stacked(True))

# ---- shared scenery for banner and social preview ----
SCENE_DEFS = (
    f'<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{TEAL_DEEP}"/>'
    f'<stop offset="1" stop-color="{TEAL}"/></linearGradient>'
    f'<radialGradient id="glow" cx="50%" cy="50%" r="50%"><stop offset="0" stop-color="{GOLD_HI}" stop-opacity="0.55"/>'
    f'<stop offset="1" stop-color="{GOLD_HI}" stop-opacity="0"/></radialGradient>')


def scene(W, H, hill_top, trail, goal):
    """Sky, two rolling hills, a dotted trail and the guiding star at its end."""
    h1 = hill_top
    back = (f'<path fill="#1A3E47" d="M0 {h1 + 30}C{W * .18} {h1 - 10} {W * .34} {h1 + 10} {W * .5} {h1 + 22}'
            f'C{W * .68} {h1 + 36} {W * .82} {h1 - 18} {W} {h1 + 4}V{H}H0Z"/>')
    front = (f'<path fill="#163540" d="M0 {h1 + 62}C{W * .25} {h1 + 40} {W * .45} {h1 + 78} {W * .62} {h1 + 66}'
             f'C{W * .8} {h1 + 54} {W * .9} {h1 + 40} {W} {h1 + 50}V{H}H0Z"/>')
    trail_svg = (f'<path d="{trail}" fill="none" stroke="{GOLD_HI}" stroke-width="5" stroke-linecap="round" '
                 f'stroke-dasharray="0.1 16" opacity="0.8"/>')
    gx, gy, gr = goal
    goal_svg = (f'<circle cx="{gx}" cy="{gy}" r="{gr * 2.6}" fill="url(#glow)"/>' + stars([(gx, gy, gr, 1)]))
    return f'<rect width="{W}" height="{H}" fill="url(#sky)"/>' + back + front + trail_svg + goal_svg


# ---- banner-curseforge.svg (1200 x 300) ----
W, H = 1200, 300
body = scene(W, H, 196, "M300 292C520 270 700 296 860 250C960 222 1000 160 1058 118", (1072, 104, 26))
body += stars([(840, 52, 9, .7), (930, 96, 6, .5), (1150, 46, 8, .6), (760, 120, 5, .45), (1160, 190, 6, .5),
               (990, 34, 5, .5), (640, 40, 6, .4)])
body += framed_icon(48, 40, 220)
l1, w1 = text("Capybaras’", 300, 120, 96, PARCH)
body += l1 + almanac_line(304, 300 + w1 - 2, 186, 40, GOLD, GOLD)
t, _ = text(TAGLINE, 302, 248, 34, PARCH, font="Georgia-Italic", opacity=0.9)
body += t
write("banner-curseforge.svg", svg(W, H, TITLE + " — " + TAGLINE, body, SCENE_DEFS))

# ---- social-preview.svg (1280 x 640) ----
W, H = 1280, 640
body = scene(W, H, 470, "M70 614C420 602 760 628 1040 606C1120 600 1170 586 1196 570", (1214, 558, 22))
body += stars([(1120, 80, 10, .6), (1200, 150, 6, .5), (60, 70, 8, .5), (420, 60, 6, .4), (980, 50, 6, .45),
               (1220, 300, 7, .5), (60, 380, 6, .4)])
body += framed_icon(90, 130, 340)
x = 480
l1, w1 = text("Capybaras’", x, 262, 124, PARCH)
body += l1 + almanac_line(x + 4, x + w1 - 2, 346, 52, GOLD, GOLD)
t, _ = text(TAGLINE, x + 2, 420, 38, PARCH, font="Georgia-Italic", opacity=0.92)
body += t
# feature chips
cx = x
for f in FEATURES:
    tw, _ = outline(f, "Georgia-Bold", 22)
    pw = tw + 32
    body += (f'<rect x="{cx:.1f}" y="462" width="{pw:.1f}" height="40" rx="20" fill="{TEAL_DEEP}" '
             f'stroke="{GOLD}" stroke-opacity="0.6" stroke-width="2"/>')
    chip, _ = text(f, cx + 16, 489, 22, GOLD_HI, font="Georgia-Bold")
    body += chip
    cx += pw + 12
foot, _ = text("A free addon for World of Warcraft: Forever", x + 2, 558, 24, PARCH, font="Georgia", opacity=0.7)
body += foot
write("social-preview.svg", svg(W, H, TITLE + " — " + TAGLINE, body, SCENE_DEFS))


# ---- palette.svg ----
SWATCHES = [("Almanac Gold", "#E2B04A"), ("Gilt Highlight", "#F5D27A"), ("Old Gold", "#9C6B22"),
            ("Parchment", "#F6E7C1"), ("Parchment Shade", "#E6CC93"), ("Capybara Brown", "#A2643A"),
            ("Capybara Light", "#C48A55"), ("Capybara Dark", "#6E4325"), ("Ink Brown", "#3B2414"),
            ("Dusk Teal", "#1E4650"), ("Deep Teal", "#143039"), ("Teal Glow", "#2E6A75"),
            ("Peach Blush", "#F07F7C"), ("Leaf Green", "#6FA557"), ("Paladin Pink", "#F58CBA")]
cols, cw, ch = 5, 200, 170
W, H = cols * cw + 40, ((len(SWATCHES) + cols - 1) // cols) * ch + 30
body = f'<rect width="{W}" height="{H}" rx="16" fill="#FBF5E6"/>'
for i, (name, hexv) in enumerate(SWATCHES):
    x, y = 20 + (i % cols) * cw, 20 + (i // cols) * ch
    body += f'<rect x="{x + 8}" y="{y}" width="{cw - 16}" height="96" rx="12" fill="{hexv}" stroke="#3B2414" stroke-opacity="0.15" stroke-width="2"/>'
    t1, _ = text(name, x + 10, y + 124, 18, INK)
    t2, _ = text(hexv, x + 10, y + 148, 16, "#6E4325", font="Georgia")
    body += t1 + t2
write("palette.svg", svg(W, H, TITLE + " colour palette", body))


# ---- PNG previews ----
def png(name, out, w, h):
    os.makedirs(PNG, exist_ok=True)
    subprocess.run([tool("svg2png"), os.path.join(OUT, name), os.path.join(PNG, out), str(w), str(h)], check=True)


for s in (400, 64, 32):
    png("icon.svg", f"icon-{s}.png", s, s)
png("icon-round.svg", "icon-round-400.png", 400, 400)
for n in ("logo-horizontal", "logo-horizontal-dark", "logo-stacked", "logo-stacked-dark"):
    m = re.search(r'width="(\d+)" height="(\d+)"', open(os.path.join(OUT, n + ".svg")).read())
    png(n + ".svg", n + ".png", int(m.group(1)) * 2, int(m.group(2)) * 2)
png("banner-curseforge.svg", "banner-curseforge.png", 1200, 300)
png("banner-curseforge.svg", "banner-curseforge@2x.png", 2400, 600)
png("social-preview.svg", "social-preview.png", 1280, 640)
png("palette.svg", "palette.png", W, H)
print("done")
