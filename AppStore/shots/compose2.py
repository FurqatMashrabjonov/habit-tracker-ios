"""App Store screenshots (iPhone 6.9", 1320x2868): one headline on white, a real simulator capture inside
Apple's iPhone 17 Pro Max bezel (Silver, Apple Design Resources: iOS mock-ups only, never Android).
Inputs: raw2/ (iPhone 17 Pro Max simulator, `-demo`; home screens with large icons, no other apps) and
../bezel/iphone17promax-silver.png (1470x3000, screen hole at 75,66, 1320x2868).
Run: python3 compose2.py  ->  out2/NN.png (headless Chrome)."""
import os, subprocess

S = os.path.dirname(os.path.abspath(__file__))
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
W, H = 1320, 2868                       # canvas = capture size
BEZEL = os.path.join(S, "..", "bezel", "iphone17promax-silver.png")
BW, BH, HX, HY = 1470, 3000, 75, 66     # bezel size and where its screen hole starts
PW = 1060                               # bezel width on the canvas
K = PW / BW
TOP = 650                               # bezel top on the canvas


def bg_of(raw):
    """The capture's colour just under the status bar, to paint over its own clock (it reads 09:41)."""
    out = subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(S, "raw2", raw), "-vf", "crop=1:1:40:200",
                          "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], capture_output=True).stdout
    return "#" + out.hex()


def status(ink):
    """iOS status bar in screen pixels (3x): 9:41 on the left, signal / wifi / battery on the right."""
    return f'''<div class="sb" style="color:{ink}"><span class="t">9:41</span>
<svg class="ic" viewBox="0 0 262 40" fill="{ink}"><rect x="0" y="26" width="12" height="14" rx="3"/><rect x="18" y="19" width="12" height="21" rx="3"/>
<rect x="36" y="11" width="12" height="29" rx="3"/><rect x="54" y="2" width="12" height="38" rx="3"/>
<path transform="translate(14 0)" d="M104 38 l-8-9 a12 12 0 0 1 16 0z M104 20 a26 26 0 0 1 19 8 l5-6 a34 34 0 0 0-48 0 l5 6 a26 26 0 0 1 19-8z M104 4 a42 42 0 0 1 30 12 l5-6 a50 50 0 0 0-70 0 l5 6 a42 42 0 0 1 30-12z"/>
<rect x="184" y="4" width="66" height="34" rx="10" fill="none" stroke="{ink}" stroke-width="3" opacity=".45"/><rect x="189" y="9" width="56" height="24" rx="6"/>
<rect x="254" y="15" width="5" height="12" rx="2.5" opacity=".45"/></svg></div>'''


def screen(raw, ink="#141412"):
    return (f'<img src="raw2/{raw}" style="position:absolute;inset:0;width:{W}px;height:{H}px">'
            f'<div style="position:absolute;left:0;top:0;width:{W}px;height:180px;background:{bg_of(raw)}"></div>' + status(ink))


def phone(inner):
    x = (W - PW) / 2
    return f'''<div style="position:absolute;left:{x}px;top:{TOP}px;width:{PW}px;height:{BH*K}px">
<div style="position:absolute;left:{HX*K}px;top:{HY*K}px;width:{W*K}px;height:{H*K}px;overflow:hidden;border-radius:{60*K*3}px">
<div style="position:absolute;left:0;top:0;width:{W}px;height:{H}px;transform:scale({K});transform-origin:0 0">{inner}</div></div>
<img src="file://{BEZEL}" style="position:absolute;inset:0;width:{PW}px;height:{BH*K}px;filter:drop-shadow(0 50px 70px rgba(0,0,0,.14)) drop-shadow(0 8px 18px rgba(0,0,0,.06))"></div>'''


SHOTS = [
    ("Every day<br>is a dot.", screen("today.png")),
    ("Check it off from<br>your Home Screen.", screen("home1.png")),
    ("Your tasks,<br>in plain words.", screen("home2.png")),
    ("Every habit,<br>its whole story.", screen("detail.png")),
    ("Habits and tasks,<br>one app.", screen("inbox.png")),
    ("Easy on the eyes,<br>day and night.", screen("today-dark.png", ink="#f2f2f0")),
]

CSS = f"""body{{margin:0}} .shot{{width:{W}px;height:{H}px;position:relative;overflow:hidden;background:#fff}}
h1{{position:absolute;left:80px;right:80px;top:250px;margin:0;text-align:center;font:700 118px/1.08 system-ui;letter-spacing:-.025em;color:#141412}}
.sb{{position:absolute;left:0;right:0;top:0;height:180px}} .sb .t{{position:absolute;left:150px;top:62px;font:600 52px system-ui;letter-spacing:-.01em}}
.sb .ic{{position:absolute;right:140px;top:72px;width:262px;height:40px}}"""

if __name__ == "__main__":
    os.makedirs(os.path.join(S, "out2"), exist_ok=True)
    for i, (title, inner) in enumerate(SHOTS, 1):
        html = os.path.join(S, f"out2/{i:02}.html")
        open(html, "w").write(f'<!doctype html><meta charset=utf-8><style>{CSS}</style><base href="file://{S}/">'
                              f'<div class="shot"><h1>{title}</h1>{phone(inner)}</div>')
        subprocess.run([CHROME, "--headless=new", "--hide-scrollbars", "--force-device-scale-factor=1", f"--window-size={W},{H}",
                        "--allow-file-access-from-files", f"--screenshot={S}/out2/{i:02}.png", html], capture_output=True)
        print(f"out2/{i:02}.png")
