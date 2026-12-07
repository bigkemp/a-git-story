const { chromium, devices } = require("/opt/node-tools/node_modules/playwright-core");
(async () => {
  const browser = await chromium.launch({ executablePath: "/opt/pw-browsers/chromium-1243/chrome-linux64/chrome",
    args: ["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist", "--autoplay-policy=no-user-gesture-required"] });
  const ctx = await browser.newContext({ viewport: { width: 412, height: 892 }, deviceScaleFactor: 1, isMobile: true, hasTouch: true,
    userAgent: "Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0 Mobile Safari/537.36" });
  const page = await ctx.newPage();
  const logs = [];
  page.on("console", m => logs.push(m.type() + ": " + m.text().slice(0, 300)));
  page.on("pageerror", e => logs.push("PAGEERROR: " + String(e).slice(0, 300)));
  await page.goto("http://127.0.0.1:8099/index.html");
  const tap = async (x, y) => { await page.touchscreen.tap(x, y); };
  await page.waitForTimeout(45000);
  await page.screenshot({ path: "/tmp/smoke/1_title.png" });
  // PLAY button sits at the middle of the screen in portrait
  await page.screenshot({ path: "/tmp/smoke/1_title.png" });
  // portrait base is 240 wide: 1 unit = 412/240 px
  const k = 412 / 240, H = 892 / k;
  const T = (x, y) => tap(x * k, y * k);
  await T(120, H * 0.5 + 2 + 32 + 13);   // PLAY TOGETHER
  await page.waitForTimeout(2500);
  await page.screenshot({ path: "/tmp/smoke/2_party.png" });
  await T(120, 150 + 13);                // HOST A PARTY
  await page.waitForTimeout(2500);
  await T(120, 150 + 13);                // NEW INVITE
  await page.waitForTimeout(4500);
  await page.screenshot({ path: "/tmp/smoke/3_invite.png" });
  const clip = await page.evaluate(() => navigator.clipboard ? "has clipboard api" : "no clipboard api");
  logs.push("clipboard: " + clip);
  console.log(logs.slice(0, 60).join("\n"));
  await browser.close();
})();
