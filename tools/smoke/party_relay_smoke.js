const { chromium } = require("/opt/node-tools/node_modules/playwright-core");
// Two separate browser contexts; a stand-in for the page host's room service relays presence
// between them (the real one only exists inside claude.ai).
const rooms = {};
let nextPeer = 1;
const INIT = `(() => {
  const mkRoom = () => ({
    join: async (name) => {
      const id = await window.__roomJoin(name);
      let cache = [], iv = null;
      const named = { name,
        presence: async (patch) => { await window.__roomSet(name, id, JSON.stringify(patch)); },
        peers: () => cache, onPeers: () => () => {}, connected: () => true,
        leave: async () => { clearInterval(iv); await window.__roomLeave(name, id); },
        emit: async () => {}, on: () => () => {}, onConnection: () => () => {} };
      iv = setInterval(async () => { cache = await window.__roomPeers(name, id); }, 100);
      return named;
    } });
  window.claude = { use: (n) => new Promise(r => setTimeout(() => r(n === 'room' ? mkRoom() : null), 300)) };
})();`;
(async () => {
  const browser = await chromium.launch({ executablePath: "/opt/pw-browsers/chromium-1243/chrome-linux64/chrome",
    args: ["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"] });
  const mk = async (tag) => {
    const ctx = await browser.newContext({ viewport: { width: 412, height: 892 }, isMobile: true, hasTouch: true });
    const page = await ctx.newPage();
    page.on("console", m => { const t = m.text(); if (t.includes("rror")) console.log(tag, m.type(), t.slice(0, 200)); });
    await page.goto("http://127.0.0.1:8099/index.html?relay=ws%3A%2F%2F127.0.0.1%3A9001");
    return page;
  };
  const A = await mk("A"), B = await mk("B");
  await A.waitForTimeout(40000);
  const k = 412 / 240, H = 892 / k;
  const T = (p, x, y) => p.touchscreen.tap(x * k, y * k);
  const shot = (p, n) => p.screenshot({ path: `/tmp/smoke/mq_${n}.png` });
  const NAVY = H - 26 - 12 + 13;
  for (const p of [A, B]) await T(p, 120, 368 * H / 520 - 6 + 39);   // PLAY TOGETHER
  await A.waitForTimeout(1500);
  await shot(A, "1_choose");
  await T(A, 120, 121); await A.waitForTimeout(800);                  // HOST A PARTY
  await T(A, 171, 117); await A.waitForTimeout(500);                  // TOGETHER
  await shot(A, "2_setup");
  await T(A, 178, NAVY); await A.waitForTimeout(2500);                // NEXT
  await shot(A, "3_lobby");
  

  const code = await A.evaluate(() => window.gitStoryRoom._code);
  console.log("code", code);
  // B: JOIN, first a wrong code, then the right one.
  await T(B, 120, 185); await B.waitForTimeout(800);
  await shot(B, "4_join");
  await T(B, 120, 129); await B.waitForTimeout(600);                  // tap the code box -> DOM box
  await shot(B, "5_box");
  await B.fill("#gs-text", "11111"); await B.tap("#gs-ok");
  await B.waitForTimeout(11000);
  await shot(B, "6_wrong");
  await T(B, 120, 129); await B.waitForTimeout(600);
  await B.fill("#gs-text", "code: " + code); await B.tap("#gs-ok");
  await B.waitForTimeout(4000);
  await shot(B, "7_joined");
  await A.bringToFront(); await A.waitForTimeout(1500); await shot(A, "8_host_sees");
  await T(A, 178, NAVY); await A.waitForTimeout(4000);                // START -> map
  await A.bringToFront(); await shot(A, "9_A_map"); await B.bringToFront(); await B.waitForTimeout(800); await shot(B, "9_B_follow");

  await A.touchscreen.tap(55, 165); await A.waitForTimeout(5000);
  await A.bringToFront(); await shot(A, "10_A_lv"); await B.bringToFront(); await B.waitForTimeout(800); await shot(B, "10_B_lv");
  console.log("A why", await A.evaluate(() => window.gitStoryRoom.why + " " + window.gitStoryRoom.backend), "B peers", await B.evaluate(() => window.gitStoryRoom.peers()).then(x => x.slice(0, 160)));
  await browser.close();
})();
