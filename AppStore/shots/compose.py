"""App Store screenshots (iPhone 6.9", 1320x2868): one headline on white, the real app in a phone drawn
to the PhoneMockup proportions. Inputs: raw/ (simulator captures, `-demo`) and cut/ (widgets cut from the
`-widgets auto -galleryBG` gallery). Run: python3 compose.py  ->  out/NN.png (headless Chrome)."""
import os, subprocess
from PIL import Image

S = os.path.dirname(os.path.abspath(__file__))
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
W, H = 1320, 2868                      # canvas = screen capture size
PW = 1020                              # phone width on the canvas
band, bezel = max(PW * .007, 1), PW * .02
SW = PW - 2 * (band + bezel); SH = SW * H / W; SR = SW * .141; OR = SR + bezel + band
PH = SH + 2 * (band + bezel); TOP = 620

def bg_of(raw):
    return "#%02x%02x%02x" % Image.open(os.path.join(S, "raw", raw)).convert("RGB").getpixel((40, 230))

def status(ink):
    """iOS status bar in screen pixels (3x): 9:41 on the left, signal / wifi / battery on the right."""
    return f'''<div class="sb" style="color:{ink}"><span class="t">9:41</span>
<svg class="ic" viewBox="0 0 262 40" fill="{ink}"><rect x="0" y="26" width="12" height="14" rx="3"/><rect x="18" y="19" width="12" height="21" rx="3"/>
<rect x="36" y="11" width="12" height="29" rx="3"/><rect x="54" y="2" width="12" height="38" rx="3"/>
<path transform="translate(14 0)" d="M104 38 l-8-9 a12 12 0 0 1 16 0z M104 20 a26 26 0 0 1 19 8 l5-6 a34 34 0 0 0-48 0 l5 6 a26 26 0 0 1 19-8z M104 4 a42 42 0 0 1 30 12 l5-6 a50 50 0 0 0-70 0 l5 6 a42 42 0 0 1 30-12z"/>
<rect x="184" y="4" width="66" height="34" rx="10" fill="none" stroke="{ink}" stroke-width="3" opacity=".45"/><rect x="189" y="9" width="56" height="24" rx="6"/>
<rect x="254" y="15" width="5" height="12" rx="2.5" opacity=".45"/></svg></div>'''

def capture(raw, ink="#141412"):
    return (f'<img src="raw/{raw}" style="position:absolute;inset:0;width:{W}px;height:{H}px">'
            f'<div style="position:absolute;left:0;top:0;width:{W}px;height:180px;background:{bg_of(raw)}"></div>' + status(ink))

def widget(name, x, y):  # cut cards carry a 12 px margin
    return f'<img src="cut/{name}.png" style="position:absolute;left:{x-12}px;top:{y-12}px">'

def home(wall, items, ink="#141412"):
    search = ('<div style="position:absolute;left:50%;top:2610px;transform:translateX(-50%);padding:22px 52px;border-radius:60px;'
              f'background:rgba(255,255,255,.35);backdrop-filter:blur(20px);font:500 46px system-ui;color:{ink};opacity:.8">⌕ Search</div>')
    return f'<div style="position:absolute;inset:0;background:{wall}"></div>' + "".join(items) + search + status(ink)

def phone(screen):
    x = (W - PW) / 2
    return f'''<div class="ph" style="left:{x}px;top:{TOP}px;width:{PW}px;height:{PH}px;border-radius:{OR}px">
<i class="k" style="left:-5px;top:{PH*.19}px;height:{PH*.055}px"></i><i class="k" style="left:-5px;top:{PH*.265}px;height:{PH*.09}px"></i>
<i class="k" style="left:-5px;top:{PH*.375}px;height:{PH*.09}px"></i><i class="k" style="right:-5px;top:{PH*.30}px;height:{PH*.15}px"></i>
<div class="bz" style="inset:{band}px;border-radius:{SR+bezel}px"></div>
<div class="sc" style="left:{band+bezel}px;top:{band+bezel}px;width:{SW}px;height:{SH}px;border-radius:{SR}px">
<div style="position:absolute;left:0;top:0;width:{W}px;height:{H}px;transform:scale({SW/W});transform-origin:0 0">{screen}
<div style="position:absolute;left:50%;top:{W*.025}px;width:{W*.286}px;height:{W*.084}px;margin-left:{-W*.143}px;border-radius:99px;background:#000"></div></div></div></div>'''

M = 114; G = 84  # widget column x and the gap between widget rows (3x)
WALL = "linear-gradient(180deg,#c9c6c1,#96928b)"
LIGHT = "linear-gradient(180deg,#eeebe6,#d3cec6)"
SHOTS = [
    ("Every day,<br>one dot.", capture("today.png")),
    ("Check it off from<br>your Home Screen.", home(WALL, [
        widget("small-wall", M, 220), widget("small-streak", M + 582, 220),
        widget("med-habit", M, 220 + 510 + G), widget("med-check", M, 220 + 2 * (510 + G)), widget("med-inbox", M, 220 + 3 * (510 + G))])),
    ("Plain words<br>on your wallpaper.", home(LIGHT, [
        widget("plain", M, 220), widget("small-wall", M, 220 + 510 + G), widget("small-streak", M + 582, 220 + 510 + G),
        widget("med-check", M, 220 + 2 * (510 + G)), widget("med-habit", M, 220 + 3 * (510 + G))])),
    ("Every habit,<br>its whole story.", capture("detail.png")),
    ("Everything else<br>in one Inbox.", capture("inbox.png")),
    ("Easy on the eyes,<br>day and night.", capture("today-dark.png", ink="#f2f2f0")),
]

CSS = f"""body{{margin:0}} .shot{{width:{W}px;height:{H}px;position:relative;overflow:hidden;background:#fff}}
h1{{position:absolute;left:80px;right:80px;top:250px;margin:0;text-align:center;font:700 118px/1.08 system-ui;letter-spacing:-.025em;color:#141412}}
.ph{{position:absolute;background:linear-gradient(135deg,#e2e2e4,#a9a9ae 50%,#cfcfd2);box-shadow:0 0 0 1.5px rgba(255,255,255,.7) inset,0 60px 120px rgba(0,0,0,.16),0 10px 30px rgba(0,0,0,.08)}}
.k{{position:absolute;width:8px;border-radius:4px;background:#b4b4b8}} .bz{{position:absolute;background:#000}} .sc{{position:absolute;overflow:hidden;background:#fff}}
.sb{{position:absolute;left:0;right:0;top:0;height:180px}} .sb .t{{position:absolute;left:150px;top:62px;font:600 52px system-ui;letter-spacing:-.01em}}
.sb .ic{{position:absolute;right:140px;top:72px;width:262px;height:40px}}"""

if __name__ == "__main__":
    os.makedirs(os.path.join(S, "out"), exist_ok=True)
    for i, (title, screen) in enumerate(SHOTS, 1):
        html = os.path.join(S, f"out/{i:02}.html")
        open(html, "w").write(f'<!doctype html><meta charset=utf-8><style>{CSS}</style><base href="file://{S}/">'
                              f'<div class="shot"><h1>{title}</h1>{phone(screen)}</div>')
        subprocess.run([CHROME, "--headless=new", "--hide-scrollbars", "--force-device-scale-factor=1", f"--window-size={W},{H}",
                        f"--screenshot={S}/out/{i:02}.png", html], capture_output=True)
        print(f"out/{i:02}.png")
