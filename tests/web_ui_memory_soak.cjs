// Run against a local web-performance QA export, without a backend or login.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const { chromium } = require('playwright');

async function run() {
  const origin = new URL(process.env.POKEAETHER_WEB_PREVIEW_URL || 'http://127.0.0.1:8061').origin;
  assert.equal(new URL(origin).hostname, '127.0.0.1');
  const isolate = process.argv[2] === 'isolate';
  const minutes = isolate ? 0 : Number(process.argv[2] || 15);
  assert(isolate || (Number.isInteger(minutes) && minutes >= 1 && minutes <= 60));
  const browser = await chromium.launch({
    executablePath: '/usr/bin/chromium', headless: true,
    args: ['--enable-unsafe-swiftshader', '--use-angle=swiftshader', '--disable-background-timer-throttling'],
  });
  try {
    const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
    const system = await browser.newBrowserCDPSession();
    const metrics = await page.context().newCDPSession(page);
    let downloads = 0;
    const errors = [];
    const observations = [];
    await page.route('**/*', route => {
      const url = new URL(route.request().url());
      if (url.origin !== origin) return route.abort();
      if (url.pathname === '/modules/fixture.pck') downloads++;
      return route.continue();
    });
    page.on('pageerror', e => errors.push(e.message));
    page.on('console', message => {
      if (/SCRIPT ERROR|^ERROR:/.test(message.text())) errors.push(message.text().slice(0, 250));
    });
    await page.exposeFunction('recordCleanup', sample => {
      observations.push((async () => {
        const heap = await metrics.send('Runtime.getHeapUsage');
        const { processInfo } = await system.send('SystemInfo.getProcessInfo');
        // Keep resident and swapped pages separate. RSS includes shared pages.
        const renderers = [];
        for (const { id, type } of processInfo) {
          if (type !== 'renderer' || !Number.isSafeInteger(id)) continue;
          try {
            const status = fs.readFileSync('/proc/' + id + '/status', 'utf8');
            renderers.push({
              rssKiB: Number(status.match(/^VmRSS:\s+(\d+)/m)?.[1] || 0),
              swapKiB: Number(status.match(/^VmSwap:\s+(\d+)/m)?.[1] || 0),
            });
          } catch (e) {
            if (e.code !== 'ENOENT') throw e;
          }
        }
        console.log(JSON.stringify({ sample, heap, renderers }));
        return sample;
      })());
    });
    await page.addInitScript(() => {
      window.pokeaetherMemoryProbe = { record(sample) {
        if (sample.label.startsWith('after_')) window.recordCleanup(sample);
      }};
    });
    await page.goto(origin + (isolate ? '/?isolate' : '/?soak=' + minutes));
    await page.waitForFunction(() => window.battleEntryQA, null, { timeout: (minutes + 4) * 60000 });
    const result = await page.evaluate(() => window.battleEntryQA);
    assert.deepEqual(errors, []);
    assert.equal(result['desktop_web_performance_check.gd'], 0);
    assert.equal(result['remote_player_idle_check.gd'], 0);
    assert.equal(downloads, 1);
    const samples = await Promise.all(observations);
    if (isolate) {
      for (const phase of ['battle', 'bag', 'both']) {
        const panel = samples.filter(sample => sample.label === 'after_' + phase);
        assert.equal(panel.length, 12);
        checkCleanup(panel);
      }
    } else {
      assert(samples.length >= 3, 'Too few completed cycles');
      checkCleanup(samples);
    }
    console.log('WEB_UI_SOAK_OK', samples.length, 'cycles', downloads, 'module download');
  } finally {
    await browser.close();
  }
}

function checkCleanup(samples) {
  const first = samples[1];
  const last = samples.at(-1);
  for (const key of ['nodeCount', 'orphanNodeCount', 'resourceCount', 'textureCounterBytes']) {
    assert(last[key] <= first[key], key + ' grew after warm-up');
  }
}

run().catch(error => { console.error(error); process.exitCode = 1; });
