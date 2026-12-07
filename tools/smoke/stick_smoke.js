const { chromium } = require("/opt/node-tools/node_modules/playwright-core");
(async () => {
  const browser = await chromium.launch({ executablePath: "/opt/pw-browsers/chromium-1243/chrome-linux64/chrome",
    args: ["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"] });
  const ctx = await browser.newContext({ viewport: { width: 412, height: 892 }, isMobile: true, hasTouch: true });
  const page = await ctx.newPage();
  page.on("console", m => { const t = m.text(); if (m.type() === "error" || t.includes("SCRIPT") || t.includes("[touch]") || t.includes("[dbg]")) console.log(m.type(), t.slice(0, 200)); });
  page.on("pageerror", e => console.log("PAGEERROR", String(e).slice(0, 200)));
  await page.goto("http://127.0.0.1:8099/index.html");
  await page.waitForTimeout(40000);
  const cdp = await ctx.newCDPSession(page);
  const k = 412 / 240, H = 892 / k;
  const T = (x, y) => page.touchscreen.tap(x * k, y * k);
  const touch = (type, x, y) => cdp.send("Input.dispatchTouchEvent", { type, touchPoints: type === "touchEnd" ? [] : [{ x: x * k, y: y * k, id: 1 }] });
  const hold = async (dx, ms) => {
    await touch("touchStart", 50, H * 0.55); await page.waitForTimeout(60);
    for (let i = 1; i <= 5; i++) { await touch("touchMove", 50 + dx * i / 5, H * 0.55); await page.waitForTimeout(30); }
    await page.waitForTimeout(ms); if (!globalThis.shotStick) { globalThis.shotStick = 1; await page.screenshot({ path: "/tmp/smoke/p1b_stick.png" }); } await touch("touchEnd", 0, 0);
  };
  await T(120, H * 0.5 + 7);          // PLAY
  await page.waitForTimeout(1500);
  await T(31, 98);                      // chapter 1
  for (let i = 0; i < 5; i++) { await page.waitForTimeout(1500); await T(120, H * 0.8); }
  await page.waitForTimeout(2500);
  await page.screenshot({ path: "/tmp/smoke/p1_level.png" });
  await T(200, H * 0.4); await page.waitForTimeout(80); await page.screenshot({ path: "/tmp/smoke/p1c_ripple.png" }); await page.waitForTimeout(800);
  await hold(40, 500);                 // walk right to the >_ post
  await page.waitForTimeout(2500);
  await page.screenshot({ path: "/tmp/smoke/p2_post.png" });
  await page.touchscreen.tap(47, 822); await page.waitForTimeout(1200);
  await page.screenshot({ path: "/tmp/smoke/p3_git.png" });
  await page.touchscreen.tap(47, 781); await page.waitForTimeout(1000);
  await page.touchscreen.tap(195, 862); await page.waitForTimeout(1200);
  await page.screenshot({ path: "/tmp/smoke/p4_run.png" });
  await page.waitForTimeout(3000);
  await page.screenshot({ path: "/tmp/smoke/p5_after.png" });
  await browser.close();
})();
