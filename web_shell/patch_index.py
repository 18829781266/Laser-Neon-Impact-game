"""Post-process Godot 4.3 Web export index.html for TapTap mobile landscape H5."""
import os, re, shutil

repo = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
build_dir = os.path.join(repo, "build_h5")
index_path = os.path.join(build_dir, "index.html")
bridge_src = os.path.join(repo, "web_shell", "tap_bridge.js")
bridge_dst = os.path.join(build_dir, "tap_bridge.js")
poster_src = os.path.join(repo, "web_shell", "loading_poster.jpg")
poster_dst = os.path.join(build_dir, "loading_poster.jpg")

assert os.path.exists(index_path), f"Missing {index_path}"
assert os.path.exists(poster_src), f"Missing {poster_src}"
shutil.copy2(bridge_src, bridge_dst)
shutil.copy2(poster_src, poster_dst)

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
#status {
  position: fixed !important;
  inset: 0 !important;
  z-index: 9999;
  display: block !important;
  background: #0b0718 url("loading_poster.jpg") center 46% / cover no-repeat !important;
  opacity: 1;
  transition: opacity 0.34s ease;
}
#status-splash, #status-progress {
  display: none !important;
}
#status-notice {
  position: fixed !important;
  left: 50%;
  top: 50%;
  transform: translate(-50%, -50%);
  max-width: 82vw;
  background: rgba(18, 10, 32, 0.92) !important;
  border: 1px solid #ff2d8c !important;
}
#neon-loader-hud {
  position: fixed;
  left: 50%;
  bottom: max(12px, calc(env(safe-area-inset-bottom, 0px) + 8px));
  transform: translateX(-50%);
  width: min(68vw, 460px);
  pointer-events: none;
  font-family: "Microsoft YaHei UI", "PingFang SC", system-ui, sans-serif;
}
#neon-loader-meta {
  display: flex;
  justify-content: space-between;
  align-items: baseline;
  margin-bottom: 6px;
  font-size: 11px;
  font-weight: 700;
  letter-spacing: 0.08em;
  color: #d8f6ff;
  text-shadow: 0 1px 6px rgba(0, 0, 0, 0.95), 0 0 8px rgba(16, 236, 255, 0.55);
}
#neon-load-pct {
  color: #ff62b0;
  font-variant-numeric: tabular-nums;
  text-shadow: 0 1px 6px rgba(0, 0, 0, 0.95), 0 0 8px rgba(255, 48, 152, 0.65);
}
#neon-load-track {
  position: relative;
  height: 11px;
  background: rgba(8, 10, 26, 0.86);
  border: 1.5px solid rgba(28, 240, 255, 0.88);
  box-shadow: 0 0 14px rgba(16, 232, 255, 0.38), inset 0 1px 4px rgba(0, 0, 0, 0.85);
  transform: skewX(-18deg);
  overflow: hidden;
}
#neon-load-fill {
  position: relative;
  height: 100%;
  width: 6%;
  background: linear-gradient(90deg, #10ecff 0%, #7d6cff 55%, #ff2b96 100%);
  box-shadow: 0 0 12px rgba(255, 52, 156, 0.72);
  transition: width 0.14s ease-out;
}
#neon-load-fill.indeterminate {
  width: 34% !important;
  animation: neon-slide 1.15s ease-in-out infinite;
}
@keyframes neon-slide {
  0% { transform: translateX(-110%); }
  100% { transform: translateX(310%); }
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

# Inject custom cyberpunk loading bar inside #status
loader_hud = """<div id="neon-loader-hud">
				<div id="neon-loader-meta">
					<span>SYSTEM INITIALIZING // 正在载入战场</span>
					<span id="neon-load-pct">0%</span>
				</div>
				<div id="neon-load-track"><div id="neon-load-fill"></div></div>
			</div>"""
if 'id="neon-loader-hud"' not in html:
    html = html.replace('<div id="status-notice"></div>', loader_hud + '\n\t\t\t<div id="status-notice"></div>', 1)

# Wire Godot progress & fade-out transition into our custom neon loading HUD
if "const neonLoadFill = document.getElementById('neon-load-fill');" not in html:
    html = html.replace(
        "const statusNotice = document.getElementById('status-notice');",
        "const statusNotice = document.getElementById('status-notice');\n\tconst neonLoadFill = document.getElementById('neon-load-fill');\n\tconst neonLoadPct = document.getElementById('neon-load-pct');\n\tconst holdMatch = /[?&]hold_loading=(\\d+)/.exec(location.search);",
        1,
    )
    html = html.replace(
        "statusOverlay.remove();\n\t\t\tinitializing = false;",
        "if (holdMatch) {\n\t\t\t\treturn;\n\t\t\t}\n\t\t\tif (neonLoadFill) { neonLoadFill.classList.remove('indeterminate'); neonLoadFill.style.width = '100%'; }\n\t\t\tif (neonLoadPct) { neonLoadPct.textContent = '100%'; }\n\t\t\tstatusOverlay.style.opacity = '0';\n\t\t\tsetTimeout(() => statusOverlay.remove(), 340);\n\t\t\tinitializing = false;",
        1,
    )
    html = html.replace(
        "statusProgress.value = current;\n\t\t\t\t\tstatusProgress.max = total;",
        "statusProgress.value = current;\n\t\t\t\t\tstatusProgress.max = total;\n\t\t\t\t\tif (!holdMatch && neonLoadFill && neonLoadPct) {\n\t\t\t\t\t\tconst pct = Math.min(100, Math.round((current / total) * 100));\n\t\t\t\t\t\tneonLoadFill.classList.remove('indeterminate');\n\t\t\t\t\t\tneonLoadFill.style.width = Math.max(4, pct) + '%';\n\t\t\t\t\t\tneonLoadPct.textContent = pct + '%';\n\t\t\t\t\t}",
        1,
    )
    html = html.replace(
        "statusProgress.removeAttribute('max');",
        "statusProgress.removeAttribute('max');\n\t\t\t\t\tif (!holdMatch && neonLoadFill && neonLoadPct) {\n\t\t\t\t\t\tneonLoadFill.classList.add('indeterminate');\n\t\t\t\t\t\tneonLoadPct.textContent = '...';\n\t\t\t\t\t}",
        1,
    )
    html = html.replace(
        "setStatusMode('progress');",
        "setStatusMode('progress');\n\t\tif (holdMatch && neonLoadFill && neonLoadPct) {\n\t\t\tconst hpct = Math.max(0, Math.min(100, parseInt(holdMatch[1], 10)));\n\t\t\tneonLoadFill.style.width = hpct + '%';\n\t\t\tneonLoadPct.textContent = hpct + '%';\n\t\t}",
        1,
    )

# Ensure title is Chinese store name
html = re.sub(r"<title>.*?</title>", "<title>霓虹双星：破界</title>", html, count=1, flags=re.DOTALL)

with open(index_path, "w", encoding="utf-8") as f:
    f.write(html)

print("PATCHED", index_path, "copied tap_bridge.js and loading_poster.jpg")
