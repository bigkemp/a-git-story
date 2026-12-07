const { chromium } = require("/opt/node-tools/node_modules/playwright-core");
(async () => {
  const browser = await chromium.launch({ executablePath: "/opt/pw-browsers/chromium-1243/chrome-linux64/chrome",
    args: ["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"] });
  const mk = async (tag) => {
    const ctx = await browser.newContext({ viewport: { width: 412, height: 892 }, isMobile: true, hasTouch: true,
      permissions: ["clipboard-read", "clipboard-write"] });
    await ctx.grantPermissions(["clipboard-read", "clipboard-write"], { origin: "http://127.0.0.1:8099" });
    const page = await ctx.newPage();
    page.on("console", m => { const t = m.text(); if (!t.includes("GPU stall")) console.log(tag, m.type(), t.slice(0, 200)); });
    page.on("pageerror", e => console.log(tag, "PAGEERROR", String(e).slice(0, 200)));
    await page.goto("http://127.0.0.1:8099/index.html");
    return page;
  };
  const A = await mk("A"), B = await mk("B");
  await A.waitForTimeout(40000);
  const k = 412 / 240, H = 892 / k;
  const T = (p, x, y) => p.touchscreen.tap(x * k, y * k);
  for (const p of [A, B]) { await T(p, 120, H * 0.5 + 2 + 32 + 13); }
  await A.waitForTimeout(2500);
  await T(A, 120, 163); await A.waitForTimeout(2000);   // host
  await T(A, 120, 163); await A.waitForTimeout(5000);   // new invite
  await A.bringToFront();
  const invite = await A.evaluate(() => navigator.clipboard.readText());
  console.log("invite length", invite.length, invite.slice(0, 20));
  B.once("dialog", d => d.accept(invite));
  await B.bringToFront();
  await T(B, 120, 163 + 32); await B.waitForTimeout(5000);  // join with invite -> prompt
  const answer = await B.evaluate(() => navigator.clipboard.readText());
  console.log("answer length", answer.length, answer.slice(0, 20));
  A.once("dialog", d => d.accept(answer));
  await A.bringToFront();
  await T(A, 120, 163 + 32); await A.waitForTimeout(8000);  // add answer -> prompt
  await A.screenshot({ path: "/tmp/smoke/rtcA.png" });
  await B.screenshot({ path: "/tmp/smoke/rtcB.png" });
  await T(A, 120, 163 + 4 * 32); await T(B, 120, 163 + 3 * 32);
  await A.waitForTimeout(1500);
  await T(A, 31, 98); await T(B, 31, 98);
  for (let i = 0; i < 6; i++) { await A.waitForTimeout(1500); await T(A, 120, H * 0.8); await T(B, 120, H * 0.8); }
  await A.waitForTimeout(3000);
  // B walks right a little: hold the left stick to the right
  await B.bringToFront();
  await A.screenshot({ path: "/tmp/smoke/rtcA_level.png" });
  await B.screenshot({ path: "/tmp/smoke/rtcB_level.png" });
  await browser.close();
})();
