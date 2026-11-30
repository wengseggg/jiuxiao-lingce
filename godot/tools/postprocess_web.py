#!/usr/bin/env python3
"""Add the phone portrait guard to the Godot Web export.

The game is landscape-first; on a portrait phone the 1600x900 canvas is too
small to use. This overlay asks the player to rotate, while leaving desktop
and landscape untouched. It is intentionally outside the Godot project so a
normal editor export still works; run it from export_web.sh.
"""
from pathlib import Path

HTML = Path(__file__).resolve().parents[1] / "build" / "web" / "index.html"
MARK = "jx-mobile-orientation-guard"

STYLE = """
<style id="jx-mobile-orientation-guard">
html, body { background:#0b1018; }
#jx-rotate-hint { display:none; }
@media (orientation: portrait) and (max-width: 900px) {
  #jx-rotate-hint {
    display:flex; position:fixed; inset:0; z-index:2147483647;
    align-items:center; justify-content:center; flex-direction:column;
    gap:14px; padding:28px; box-sizing:border-box;
    background:radial-gradient(circle at 50% 35%,#16262c,#070b10 70%);
    color:#f3dfb0; font-family:"Noto Sans CJK SC","Microsoft YaHei",sans-serif;
    text-align:center; letter-spacing:.08em;
  }
  #jx-rotate-hint b { font-size:22px; color:#ffe6a1; }
  #jx-rotate-hint span { font-size:13px; color:#9fb1ad; line-height:1.7; }
  #jx-rotate-hint i { font-style:normal; font-size:38px; color:#8fe2a8; }
  #jx-rotate-hint button {
    margin-top:6px; padding:12px 20px; min-height:46px;
    border:1px solid #e8c574; border-radius:8px;
    background:#c9973d; color:#180e05; font:inherit; font-weight:700;
    letter-spacing:.06em;
  }
  #canvas { visibility:hidden !important; }
}
</style>
"""

BODY = """
<div id="jx-rotate-hint">
  <i>↻</i>
  <b>请横屏游玩《九霄灵策》</b>
  <span>手机横屏后即可进入卡组编辑与战斗<br>桌面浏览器可直接使用</span>
  <button id="jx-enter-anyway" type="button">全屏横屏进入</button>
</div>
<script>
(function () {
  const hint = document.getElementById('jx-rotate-hint');
  const button = document.getElementById('jx-enter-anyway');
  const canvas = document.getElementById('canvas');
  function enterGame() {
    if (hint) hint.style.display = 'none';
    if (canvas) canvas.style.visibility = 'visible';
  }
  async function enterFullscreenLandscape() {
    try { await document.documentElement.requestFullscreen(); } catch (e) {}
    try { await screen.orientation.lock('landscape'); } catch (e) {}
    enterGame();
  }
  if (button) button.addEventListener('click', enterFullscreenLandscape);
  if (new URLSearchParams(location.search).get('play') === '1') enterGame();
})();
</script>
"""


def main() -> None:
    if not HTML.exists():
        raise SystemExit(f"missing {HTML}; export the Web preset first")
    html = HTML.read_text(encoding="utf-8")
    if MARK in html:
        print("postprocess: already applied")
        return
    if "</head>" not in html or "</body>" not in html:
        raise SystemExit("unexpected Godot Web shell; cannot inject orientation guard")
    html = html.replace("</head>", STYLE + '<script src="coi-boot.js"></script>' + "</head>", 1)
    html = html.replace("</body>", BODY + "</body>", 1)
    HTML.write_text(html, encoding="utf-8")
    print(f"postprocess: phone guard added -> {HTML}")


if __name__ == "__main__":
    main()
