// Run with playwright-core and Chromium. No microphone or system audio is used.
// NODE_PATH=/path/to/node_modules CHROME_BIN=/path/to/chrome node tests/web_audio.cjs [URL]
const { chromium } = require('playwright-core');
const assert = require('node:assert/strict');
const { pathToFileURL } = require('node:url');
const path = require('node:path');

async function verify(browser) {
  const page = await browser.newPage({viewport: {width: 1280, height: 720}});
  const target = process.argv[2] || pathToFileURL(path.resolve(__dirname, '../docs/index.html')).href;
  page.on('pageerror', error => console.error(error.message));
  await page.addInitScript(() => {
    // The Web sample mixer uses AudioBufferSourceNode. Keep the original routing
    // and monitor only nodes that actually connect to the hardware destination.
    const meters = new Map();
    const connect = AudioNode.prototype.connect;
    AudioNode.prototype.connect = function (to, ...args) {
      const result = connect.call(this, to, ...args);
      if (to === this.context.destination) {
        if (!meters.has(to)) {
          const meter = this.context.createAnalyser();
          meter.fftSize = 4096;
          meters.set(to, meter);
        }
        connect.call(this, meters.get(to));
      }
      return result;
    };
    // These durations uniquely identify the five primary variants and the blast.
    // Silence all other samples in this disposable page, including music and enemy
    // cues, so they cannot make a broken effects route pass this test.
    const start = AudioBufferSourceNode.prototype.start;
    const cues = {shot: 0, blast: 0};
    AudioBufferSourceNode.prototype.start = function (...args) {
      const clip = this.buffer;
      if (clip && Math.abs(clip.duration - 0.475) < 0.002) cues.shot++;
      else if (clip && Math.abs(clip.duration - 1.78) < 0.002) cues.blast++;
      else if (clip) {
        for (let i = 0; i < clip.numberOfChannels; i++) clip.getChannelData(i).fill(0);
      }
      return start.apply(this, args);
    };
    const data = new Float32Array(4096);
    let peak = 0;
    setInterval(() => {
      for (const meter of meters.values()) {
        meter.getFloatTimeDomainData(data);
        for (const sample of data) peak = Math.max(peak, Math.abs(sample));
      }
    }, 20);
    window.readPeak = () => {
      const result = {peak, ...cues};
      peak = 0;
      return result;
    };
  });
  await page.goto(target, {timeout: 90000});
  await page.waitForSelector('#splash.ready', {state:'attached', timeout:60000});
  await page.waitForTimeout(1200);
  await page.mouse.click(191, 358);
  await page.waitForFunction(() => Boolean(document.pointerLockElement), null, {timeout:10000});
  await page.waitForTimeout(900);
  const baseline = await page.evaluate(() => window.readPeak());
  await page.mouse.down();
  await page.waitForTimeout(850);
  await page.mouse.up();
  await page.waitForTimeout(800);
  const fire = await page.evaluate(() => window.readPeak());
  await page.keyboard.down('e');
  await page.waitForTimeout(1000);
  await page.keyboard.up('e');
  await page.waitForTimeout(1100);
  const blast = await page.evaluate(() => window.readPeak());
  console.log({baseline, fire, blast});
  assert(baseline.peak < 0.001, 'Expected silence before the isolated effects');
  assert(fire.shot >= 2 && fire.peak > 0.01, 'No audible primary fire at output');
  assert(blast.blast >= 1 && blast.peak > 0.01, 'No audible charged shot at output');
}

(async () => {
  const browser = await chromium.launch({
    executablePath: process.env.CHROME_BIN,
    headless: true,
    args: ['--enable-webgl', '--ignore-gpu-blocklist', '--autoplay-policy=document-user-activation-required']
  });
  try { await verify(browser); } finally { await browser.close(); }
})().catch(error => { console.error(error); process.exitCode = 1; });
