// Paste into Chrome DevTools Console on https://amvfeed.com/games/pepelnoe-koltso/
// to inspect live WebGL2 draw calls, GLSL shaders, textures, and frame timings.
(function () {
  if (window.__pkSpector) {
    window.__pkSpector.displayUI();
    return;
  }
  const s = document.createElement("script");
  s.src = "https://cdn.jsdelivr.net/npm/spectorjs@0.9.33/dist/spector.bundle.js";
  s.onload = function () {
    const spector = new window.SPECTOR.Spector();
    spector.displayUI();
    window.__pkSpector = spector;
    console.log("[SpectorJS] UI ready — click the red record button to capture 1 WebGL2 frame.");
  };
  document.head.appendChild(s);
})();
