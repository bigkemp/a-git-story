const { chromium } = require("/opt/node-tools/node_modules/playwright-core");
(async () => {
  const browser = await chromium.launch({ executablePath: "/opt/pw-browsers/chromium-1243/chrome-linux64/chrome",
    args: ["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"] });
  for (const [tag, vp, mob] of [["phone", { width: 412, height: 892 }, true], ["desk", { width: 1280, height: 720 }, false]]) {
    const ctx = await browser.newContext({ viewport: vp, isMobile: mob, hasTouch: mob });
    const page = await ctx.newPage();
    const cdp = await ctx.newCDPSession(page);
    await cdp.send("Network.enable");
    // About 2.5 MB/s: the ~31 MB download takes over 10 seconds.
    await cdp.send("Network.emulateNetworkConditions", { offline: false, latency: 80, downloadThroughput: 2.5e6, uploadThroughput: 1e6 });
    await page.goto("http://127.0.0.1:8099/index.html");
    let prev = -1, backs = 0, maxJump = 0; const samples = [];
    const t0 = Date.now();
    for (let i = 0; i < 400; i++) {
      const st = await page.evaluate(() => { const p = window.bootProgress; const b = document.getElementById('boot'); return p ? [p.shown, p.target, p.text, b.className] : null; });
      if (st) {
        if (st[0] < prev - 1e-9) backs++;
        if (prev >= 0) maxJump = Math.max(maxJump, st[0] - prev);
        prev = st[0];
        if (i % 20 === 0) samples.push(((Date.now() - t0) / 1000).toFixed(1) + "s " + (st[0] * 100).toFixed(1) + "% " + st[2]);
        if ([20, 60, 120].includes(i)) await page.screenshot({ path: `/tmp/smoke/ld_${tag}_${i}.png` });
        if (st[3].includes("gone")) { samples.push("gone at " + ((Date.now() - t0) / 1000).toFixed(1) + "s"); break; }
      }
      await page.waitForTimeout(100);
    }
    console.log(tag, "backwards steps:", backs, "largest step per 100ms:", (maxJump * 100).toFixed(1) + "%");
    console.log(samples.join("\n"));
    await ctx.close();
  }
  await browser.close();
})();
