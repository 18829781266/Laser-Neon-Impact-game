"""Post-process Godot 4.3 Web export index.html for TapTap mobile landscape H5."""
import os, re, shutil

repo = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
build_dir = os.path.join(repo, "build_h5")
index_path = os.path.join(build_dir, "index.html")
bridge_src = os.path.join(repo, "web_shell", "tap_bridge.js")
bridge_dst = os.path.join(build_dir, "tap_bridge.js")

assert os.path.exists(index_path), f"Missing {index_path}"
shutil.copy2(bridge_src, bridge_dst)

with open(index_path, "r", encoding="utf-8") as f:
    html = f.read()

# Lock landscape mobile viewport with viewport-fit=cover, disable pinch zoom
viewport_tag = '<meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no, viewport-fit=cover">'
if '<meta name="viewport"' in html:
    html = re.sub(r'<meta name="viewport"[^>]*>', viewport_tag, html, count=1)
else:
    html = html.replace("<head>", "<head>\n\t" + viewport_tag, 1)

# Mobile safe-area fullscreen CSS + prevent text selection/pull-to-refresh + safe-area inset probe
mobile_css = """<style id="neon-mobile-h5">
html, body {
  margin: 0;
  padding: 0;
  width: 100vw;
  height: 100dvh;
  overflow: hidden;
  background: #0f0a1c;
  touch-action: none;
  -webkit-touch-callout: none;
  -webkit-user-select: none;
  user-select: none;
  overscroll-behavior: none;
}
#canvas {
  display: block;
  width: 100vw !important;
  height: 100dvh !important;
  touch-action: none;
}
#neon-safe-probe {
  position: fixed;
  pointer-events: none;
  visibility: hidden;
  padding: env(safe-area-inset-top, 0px) env(safe-area-inset-right, 0px) env(safe-area-inset-bottom, 0px) env(safe-area-inset-left, 0px);
}
</style>
<script id="neon-safe-area-js">
(function () {
  var _rawDpr = Number(window.devicePixelRatio) || 1;
  // Cap WebGL2 backing-store pixel ratio so dpr=3 phones render crisp ~720p-class instead of 2556x1179+
  try {
    Object.defineProperty(window, "devicePixelRatio", {
      configurable: true,
      get: function () {
        var shortSide = Math.max(1, Math.min(window.innerWidth || 720, window.innerHeight || 720));
        var target = Math.max(1.0, Math.min(1.5, 720 / shortSide));
        return Math.min(_rawDpr, target);
      }
    });
  } catch (e) {}
  var _probe = null;
  function getProbe() {
    if (_probe && _probe.isConnected) return _probe;
    if (!document.body) return null;
    _probe = document.getElementById("neon-safe-probe");
    if (!_probe) {
      _probe = document.createElement("div");
      _probe.id = "neon-safe-probe";
      document.body.appendChild(_probe);
    }
    return _probe;
  }
  globalThis.NeonSafeArea = {
    getRawDpr: function () { return _rawDpr; },
    getInsets: function () {
      var el = getProbe();
      if (!el || typeof getComputedStyle !== "function") return [0, 0, 0, 0];
      var cs = getComputedStyle(el);
      var l = parseFloat(cs.paddingLeft) || 0;
      var r = parseFloat(cs.paddingRight) || 0;
      var t = parseFloat(cs.paddingTop) || 0;
      var b = parseFloat(cs.paddingBottom) || 0;
      return [l, r, t, b];
    }
  };
})();
</script>"""

if 'id="neon-mobile-h5"' in html:
    html = re.sub(
        r'<style id="neon-mobile-h5">.*?</script>',
        mobile_css,
        html,
        count=1,
        flags=re.DOTALL,
    )
else:
    html = html.replace("</head>", mobile_css + '\n<script src="tap_bridge.js"></script>\n</head>', 1)

# Ensure title is Chinese store name
html = re.sub(r"<title>.*?</title>", "<title>霓虹双星：破界</title>", html, count=1, flags=re.DOTALL)

with open(index_path, "w", encoding="utf-8") as f:
    f.write(html)

print("PATCHED", index_path, "and copied tap_bridge.js")
