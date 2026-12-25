#!/usr/bin/env python3
"""Writes the README pictures: logo and animated hero as SVG, in a light and a dark variant.
Usage: make-pictures.py OUT_DIR [FREEZE_SECONDS]   (FREEZE pauses the animation at that time, for looking at single frames)
       --icon=DIR also writes the two layers of the app icon, e.g. --icon=App/Resources/AppIcon.icon/Assets"""
import math, sys

ICON = next((a[7:] for a in sys.argv[1:] if a.startswith("--icon=")), None)
ARGS = [a for a in sys.argv[1:] if not a.startswith("--icon=")]
OUT = ARGS[0]
FREEZE = float(ARGS[1]) if len(ARGS) > 1 else None
T = 12.0  # seconds per loop

THEMES = {
    "light": dict(pad="#ECECEC", padStroke="#D4D4D8", field="#FFFFFF", fieldStroke="#E4E4E7", fill="#CFE4FF",
                  ink="#1D1D1F", soft="#6E6E73", accent="#007AFF", key="#FFFFFF", keyStroke="#D1D1D6",
                  keyShade="#C7C7CC", hud="#F5F5F7", hudStroke="#D9D9DE", track="#D9D9DE", flash="#007AFF"),
    "dark": dict(pad="#2C2C2E", padStroke="#48484A", field="#5E5E62", fieldStroke="#6C6C70", fill="#3D6FA8",
                 ink="#F5F5F7", soft="#A1A1A6", accent="#0A84FF", key="#3A3A3C", keyStroke="#5A5A5E",
                 keyShade="#1C1C1E", hud="#2C2C2E", hudStroke="#48484A", track="#4A4A4E", flash="#0A84FF"),
}

def keyframes(name, prop, points, fmt):
    """points: [(seconds, value)], linear between them; held before the first and after the last."""
    pts = sorted(points)
    if pts[0][0] > 0: pts.insert(0, (0, pts[0][1]))
    if pts[-1][0] < T: pts.append((T, pts[-1][1]))
    body = " ".join(f"{t / T * 100:.3f}% {{ {prop}: {fmt(v)}; }}" for t, v in pts)
    return f"@keyframes {name} {{ {body} }}"

def ease(t0, t1, v0, v1, steps=10):
    """Points of an ease-in-out move from v0 to v1."""
    out = []
    for i in range(steps + 1):
        u = i / steps
        e = 0.5 - 0.5 * math.cos(math.pi * u)
        if isinstance(v0, tuple): out.append((t0 + (t1 - t0) * u, tuple(a + (b - a) * e for a, b in zip(v0, v1))))
        else: out.append((t0 + (t1 - t0) * u, v0 + (v1 - v0) * e))
    return out

# Geometry of the trackpad picture
PX, PY, PW, PH = 270, 36, 340, 220          # pad
G, TOPH, SIDEW = 8, 44, 52                    # gap, height of the top fields, width of the side fields
topY = PY + G
topW = (PW - 4 * G) / 3
topX = [PX + G + i * (topW + G) for i in range(3)]
sideY = topY + TOPH + G
sideH = PH - TOPH - 3 * G
leftX, rightX = PX + G, PX + PW - G - SIDEW
def level_y(v): return sideY + sideH * (1 - v)   # finger height for a level

def command_path(cx, cy, s, r):
    x1, x2, y1, y2 = cx - s, cx + s, cy - s, cy + s
    return (f"M{x1},{y2 + r} L{x1},{y1 - r} A{r},{r} 0 1 0 {x1 - r},{y1} L{x2 + r},{y1} A{r},{r} 0 1 0 {x2},{y1 - r} "
            f"L{x2},{y2 + r} A{r},{r} 0 1 0 {x2 + r},{y2} L{x1 - r},{y2} A{r},{r} 0 1 0 {x1},{y2 + r} Z")

def speaker(cx, cy, k=1.0):
    return (f'<g transform="translate({cx},{cy}) scale({k})"><path d="M-9,-3.5 h4.5 l5.5,-5 v17 l-5.5,-5 h-4.5 z" fill="currentColor"/>'
            f'<path d="M4.5,-4.5 a6,6 0 0 1 0,9 M7.5,-8 a11,11 0 0 1 0,16" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"/></g>')

def sun(cx, cy, k=1.0):
    rays = "".join(f'<line x1="{7.5 * math.cos(a):.2f}" y1="{7.5 * math.sin(a):.2f}" x2="{10.5 * math.cos(a):.2f}" y2="{10.5 * math.sin(a):.2f}"/>'
                   for a in [i * math.pi / 4 for i in range(8)])
    return (f'<g transform="translate({cx},{cy}) scale({k})"><circle r="4.6" fill="currentColor"/>'
            f'<g stroke="currentColor" stroke-width="1.8" stroke-linecap="round">{rays}</g></g>')

def media(cx, cy, kind, k=1.0):
    if kind == "prev": d = '<rect x="-8" y="-7" width="3" height="14" rx="1"/><path d="M8,-7 v14 l-11,-7 z"/>'
    elif kind == "next": d = '<rect x="5" y="-7" width="3" height="14" rx="1"/><path d="M-8,-7 v14 l11,-7 z"/>'
    else: d = '<path d="M-11,-7 v14 l10,-7 z"/><rect x="2" y="-7" width="3.4" height="14" rx="1"/><rect x="7.6" y="-7" width="3.4" height="14" rx="1"/>'
    return f'<g transform="translate({cx},{cy}) scale({k})" fill="currentColor">{d}</g>'

def hero(theme):
    c = THEMES[theme]
    # Timeline -------------------------------------------------------------------------------------------------
    key_down, key_up = 0.7, 10.9
    vol = ease(1.7, 3.2, 0.35, 0.86) + ease(3.4, 4.5, 0.86, 0.35)                     # right edge
    bri = ease(5.7, 7.0, 0.70, 0.28) + ease(7.2, 8.1, 0.28, 0.70)                     # left edge
    fx_r, fx_l = rightX + SIDEW / 2, leftX + SIDEW / 2
    tapX, tapY = topX[1] + topW / 2, topY + TOPH / 2
    finger_pos = ([(1.2, (fx_r, level_y(0.35)))] + [(t, (fx_r, level_y(v))) for t, v in vol] + [(4.9, (fx_r, level_y(0.35)))]
                  + [(5.2, (fx_l, level_y(0.70)))] + [(t, (fx_l, level_y(v))) for t, v in bri] + [(8.5, (fx_l, level_y(0.70)))]
                  + [(8.8, (tapX, tapY)), (T, (tapX, tapY))])
    # Jumps between the three places happen while the finger is invisible.
    finger_op = [(0, 0), (1.2, 0), (1.45, 1), (4.6, 1), (4.85, 0), (5.2, 0), (5.45, 1), (8.2, 1), (8.45, 0),
                 (9.0, 0), (9.12, 1), (9.42, 1), (9.6, 0)]
    finger_scale = [(0, 1), (9.0, 1), (9.12, 0.82), (9.42, 0.82), (9.6, 1)]
    hud_vol = [(0, 0), (1.6, 0), (1.85, 1), (5.2, 1), (5.4, 0)]
    hud_bri = [(0, 0), (5.4, 0), (5.6, 1), (8.7, 1), (8.95, 0)]
    hud_box = [(0, 0), (1.6, 0), (1.85, 1), (8.7, 1), (8.95, 0), (9.42, 0), (9.6, 1), (10.9, 1), (11.3, 0)]
    hud_tap = [(0, 0), (9.42, 0), (9.6, 1), (10.9, 1), (11.3, 0)]
    flash = [(0, 0), (9.1, 0), (9.2, 0.55), (9.45, 0.55), (10.0, 0)]
    key_y = [(0, 0), (key_down, 0), (key_down + 0.12, 4), (key_up, 4), (key_up + 0.12, 0)]
    key_glow = [(0, 0), (key_down, 0), (key_down + 0.12, 1), (key_up, 1), (key_up + 0.12, 0)]
    hint = [(0, 0.35), (key_down, 0.35), (key_down + 0.2, 1), (key_up, 1), (key_up + 0.2, 0.35)]

    num = lambda v: f"{v:.3f}"
    css = [
        keyframes("fingerPos", "transform", finger_pos, lambda p: f"translate({p[0]:.1f}px,{p[1]:.1f}px)"),
        keyframes("fingerOp", "opacity", finger_op, num),
        keyframes("fingerScale", "transform", finger_scale, lambda v: f"scale({v:.2f})"),
        keyframes("vol", "transform", [(0, 0.35)] + vol, lambda v: f"scaleY({v:.3f})"),
        keyframes("volBar", "transform", [(0, 0.35)] + vol, lambda v: f"scaleX({v:.3f})"),
        keyframes("bri", "transform", [(0, 0.70)] + bri, lambda v: f"scaleY({v:.3f})"),
        keyframes("briBar", "transform", [(0, 0.70)] + bri, lambda v: f"scaleX({v:.3f})"),
        keyframes("hudVol", "opacity", hud_vol, num), keyframes("hudBri", "opacity", hud_bri, num),
        keyframes("hudTap", "opacity", hud_tap, num), keyframes("hudBox", "opacity", hud_box, num), keyframes("flash", "opacity", flash, num),
        keyframes("keyY", "transform", key_y, lambda v: f"translateY({v:.1f}px)"),
        keyframes("keyGlow", "opacity", key_glow, num), keyframes("hint", "opacity", hint, num),
    ]
    play = f"animation-play-state: paused; animation-delay: -{FREEZE}s;" if FREEZE is not None else ""
    def anim(name): return f"animation: {name} {T}s linear infinite; {play}"
    style = f"""
    text {{ font-family: -apple-system, BlinkMacSystemFont, "SF Pro Text", "Segoe UI", Helvetica, Arial, sans-serif; }}
    .cap {{ font-size: 15px; fill: {c['soft']}; }}
    .scaleY {{ transform-box: fill-box; transform-origin: 50% 100%; }}
    .scaleX {{ transform-box: fill-box; transform-origin: 0% 50%; }}
    #finger {{ {anim('fingerPos')} }}
    #fingerIn {{ {anim('fingerOp')} }}
    #fingerDot {{ transform-box: fill-box; transform-origin: 50% 50%; {anim('fingerScale')} }}
    #volFill {{ {anim('vol')} }} #volBar {{ {anim('volBar')} }}
    #briFill {{ {anim('bri')} }} #briBar {{ {anim('briBar')} }}
    #hudVol {{ {anim('hudVol')} }} #hudBri {{ {anim('hudBri')} }} #hudTap {{ {anim('hudTap')} }}
    #flash {{ {anim('flash')} }} #hudBox {{ {anim('hudBox')} }}
    #key {{ {anim('keyY')} }} #keyGlow {{ {anim('keyGlow')} }} #hint {{ {anim('hint')} }}
    {' '.join(css)}
    @media (prefers-reduced-motion: reduce) {{ * {{ animation: none !important; }} }}
    """
    # Without animation the picture shows the middle of a volume slide.
    still_v = 0.62
    def field(x, y, w, h, extra=""):
        return f'<rect x="{x:.1f}" y="{y}" width="{w:.1f}" height="{h}" rx="9" fill="{c["field"]}" stroke="{c["fieldStroke"]}" {extra}/>'
    def slider(x, fid, level):
        clip = f"clip{fid}"
        return (f'<clipPath id="{clip}"><rect x="{x}" y="{sideY}" width="{SIDEW}" height="{sideH}" rx="9"/></clipPath>'
                + field(x, sideY, SIDEW, sideH)
                + f'<g clip-path="url(#{clip})"><rect id="{fid}" class="scaleY" x="{x}" y="{sideY}" width="{SIDEW}" height="{sideH}" fill="{c["fill"]}" style="transform: scaleY({level})"/></g>')
    HX, HY, HW, HH = 660, 118, 196, 56        # on-screen display
    def hud_bar(bid, level):
        return (f'<rect x="{HX + 52}" y="{HY + HH / 2 - 3}" width="{HW - 70}" height="6" rx="3" fill="{c["track"]}"/>'
                f'<rect id="{bid}" class="scaleX" x="{HX + 52}" y="{HY + HH / 2 - 3}" width="{HW - 70}" height="6" rx="3" fill="{c["ink"]}" style="transform: scaleX({level})"/>')
    KX, KY, KS = 82, 98, 96                    # key cap
    svg = f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 880 330" width="880" height="330" role="img" aria-labelledby="t d">
  <title id="t">How Padglide works</title>
  <desc id="d">A held Command key, a finger sliding on the right edge of a trackpad, and a volume bar that follows. Then the left edge changes the brightness and a tap at the top plays and pauses.</desc>
  <style>{style}</style>

  <!-- key -->
  <rect x="{KX}" y="{KY + 6}" width="{KS}" height="{KS}" rx="20" fill="{c['keyShade']}"/>
  <g id="key" style="transform: translateY(4px)">
    <rect x="{KX}" y="{KY}" width="{KS}" height="{KS}" rx="20" fill="{c['key']}" stroke="{c['keyStroke']}" stroke-width="1.5"/>
    <rect id="keyGlow" x="{KX}" y="{KY}" width="{KS}" height="{KS}" rx="20" fill="none" stroke="{c['accent']}" stroke-width="3"/>
    <path d="{command_path(KX + KS / 2, KY + KS / 2, 9, 9)}" fill="none" stroke="{c['ink']}" stroke-width="4" stroke-linejoin="round"/>
  </g>
  <text class="cap" x="{KX + KS / 2}" y="296" text-anchor="middle">Hold a modifier key</text>

  <!-- trackpad -->
  <rect x="{PX}" y="{PY}" width="{PW}" height="{PH}" rx="18" fill="{c['pad']}" stroke="{c['padStroke']}" stroke-width="1.5"/>
  <g color="{c['ink']}">
    {field(topX[0], topY, topW, TOPH)}{field(topX[1], topY, topW, TOPH)}{field(topX[2], topY, topW, TOPH)}
    <rect id="flash" x="{topX[1]:.1f}" y="{topY}" width="{topW:.1f}" height="{TOPH}" rx="9" fill="{c['flash']}" opacity="0"/>
    {media(topX[0] + topW / 2, topY + TOPH / 2, "prev")}{media(topX[1] + topW / 2, topY + TOPH / 2, "play")}{media(topX[2] + topW / 2, topY + TOPH / 2, "next")}
    {slider(leftX, "briFill", 0.70)}{slider(rightX, "volFill", still_v)}
    {sun(leftX + SIDEW / 2, sideY + sideH - 24)}{speaker(rightX + SIDEW / 2, sideY + sideH - 24)}
  </g>
  <g id="hint" opacity="1"><text x="{PX + PW / 2}" y="{sideY + sideH / 2 + 5}" text-anchor="middle" font-size="14" fill="{c['soft']}">The middle stays free</text></g>
  <g id="finger" style="transform: translate({rightX + SIDEW / 2}px,{level_y(still_v):.1f}px)">
    <g id="fingerIn" opacity="1"><circle id="fingerDot" r="13" fill="{c['accent']}" stroke="#FFFFFF" stroke-width="3"/></g>
  </g>
  <text class="cap" x="{PX + PW / 2}" y="296" text-anchor="middle">Slide or tap at an edge of the trackpad</text>

  <!-- on-screen display -->
  <rect id="hudBox" x="{HX}" y="{HY}" width="{HW}" height="{HH}" rx="16" fill="{c['hud']}" stroke="{c['hudStroke']}" stroke-width="1.5"/>
  <g color="{c['ink']}">
    <g id="hudVol" opacity="1">{speaker(HX + 28, HY + HH / 2, 1.15)}{hud_bar("volBar", still_v)}</g>
    <g id="hudBri" opacity="0">{sun(HX + 28, HY + HH / 2, 1.1)}{hud_bar("briBar", 0.70)}</g>
    <g id="hudTap" opacity="0">{media(HX + 28, HY + HH / 2, "play")}<text x="{HX + 52}" y="{HY + HH / 2 + 5.5}" font-size="16" font-weight="500" fill="{c['ink']}">Play/Pause</text></g>
  </g>
  <text class="cap" x="{HX + HW / 2}" y="296" text-anchor="middle">The action follows</text>
</svg>
'''
    return svg

# The hand that glides, as an outline like the symbol in the menu bar. Drawn here from lines and arcs: the app's own
# symbol is one of Apple's SF Symbols, which may be used in the interface but not as a logo or in an app icon.
# All in the logo's 160 x 160 units.
HAND = ("M62 85.3 V45.5 A7.5 7.5 0 0 1 77 45.5 V73 A7 7 0 0 1 91 73 V77 A7 7 0 0 1 105 77 V82 A6.5 6.5 0 0 1 118 82 "
        "V104 A26 26 0 0 1 92 130 H88 A26 26 0 0 1 66 117.9 L43.6 83.9 A7.5 7.5 0 0 1 56.4 76.1 Z")
FOLDS = "M77 73 V88 M91 77 V89 M105 82 V90"      # where the three bent fingers meet
GLIDE = "M28 88 A54 54 0 0 1 52 38"               # the way the finger has come
TILT = "translate(4 -3) rotate(-12 80 84)"         # the hand leans to the left, the arc does not
LINE = 6.5

def hand_paths():
    return f'''<g transform="{TILT}"><path d="{HAND}"/><path d="{FOLDS}"/></g>'''

def logo(theme):
    """The hand on a round tile, as the app shows its symbol in the welcome window."""
    c = THEMES[theme]
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 160 160" width="160" height="160" role="img" aria-label="Padglide logo">
  <circle cx="80" cy="80" r="74" fill="{c['pad']}" stroke="{c['padStroke']}" stroke-width="2"/>
  <g fill="none" stroke="{c['ink']}" stroke-width="{LINE}" stroke-linecap="round" stroke-linejoin="round">
    {hand_paths()}
    <path d="{GLIDE}"/>
  </g>
</svg>
'''

def icon_layers():
    """The two layers of the app icon (1024 x 1024): the hand in dark ink, the arc in blue above it."""
    place = 'transform="translate(44 8) scale(6)" fill="none" stroke-linecap="round" stroke-linejoin="round"'
    hand = f'''<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">
  <g {place} stroke="#232326" stroke-width="{LINE}">
    {hand_paths()}
  </g>
</svg>
'''
    glide = f'''<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">
  <g {place} stroke="#1A84FF" stroke-width="{LINE}">
    <path d="{GLIDE}"/>
  </g>
</svg>
'''
    return {"hand.svg": hand, "glide.svg": glide}

for theme in THEMES:
    suffix = "" if theme == "light" else "-dark"
    open(f"{OUT}/hero{suffix}.svg", "w").write(hero(theme))
    open(f"{OUT}/logo{suffix}.svg", "w").write(logo(theme))
if ICON:
    for name, svg in icon_layers().items():
        open(f"{ICON}/{name}", "w").write(svg)
print("written to", OUT, "and", ICON if ICON else "no icon layers")
