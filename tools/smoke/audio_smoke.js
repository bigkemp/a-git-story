const { chromium } = require("/opt/node-tools/node_modules/playwright-core");
(async () => {
  const browser = await chromium.launch({ executablePath: "/opt/pw-browsers/chromium-1243/chrome-linux64/chrome",
    args: ["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist", "--autoplay-policy=no-user-gesture-required"] });
  const page = await browser.newPage({ viewport: { width: 960, height: 544 } });
  await page.addInitScript(() => {
    window.__a = { starts: 0, gains: [], ctxs: [] };
    const S = AudioBufferSourceNode.prototype.start;
    AudioBufferSourceNode.prototype.start = function (...x) { window.__a.starts++; return S.apply(this, x); };
    const C = window.AudioContext;
    window.AudioContext = function (...x) { const c = new C(...x); window.__a.ctxs.push(c);
      const an = c.createAnalyser(); an.fftSize = 2048; window.__a.an = an;
      const orig = AudioNode.prototype.connect;
      return c; };
    window.AudioContext.prototype = C.prototype;
    // tap everything that reaches the destination
    const conn = AudioNode.prototype.connect;
    AudioNode.prototype.connect = function (dest, ...r) {
      if (dest instanceof AudioDestinationNode && window.__a.an && this !== window.__a.an) { conn.call(this, window.__a.an); }
      return conn.call(this, dest, ...r);
    };
  });
  await page.goto("http://127.0.0.1:8099/index.html");
  await page.waitForTimeout(30000);
  await page.mouse.click(480, 300); await page.waitForTimeout(500);
  await page.keyboard.press("Enter"); // PLAY
  await page.waitForTimeout(8000); let pk=0; for (let i=0;i<20;i++){ pk=Math.max(pk, await page.evaluate(()=>{const an=window.__a.an; if(!an) return -1; const d=new Float32Array(an.fftSize); an.getFloatTimeDomainData(d); let p=0; for(const v of d) p=Math.max(p,Math.abs(v)); return p;})); await page.waitForTimeout(150);} console.log("maxpeak",pk);
  const r = await page.evaluate(() => { const an = window.__a.an; let peak = 0;
    if (an) { const d = new Float32Array(an.fftSize); for (let k = 0; k < 20; k++) {} an.getFloatTimeDomainData(d); for (const v of d) peak = Math.max(peak, Math.abs(v)); }
    return { starts: window.__a.starts, ctx: window.__a.ctxs.map(c => c.state), peak }; });
  console.log(JSON.stringify(r));
  await browser.close();
})();
