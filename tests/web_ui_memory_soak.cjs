// Run against a local web-performance QA export, without a backend or login.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { chromium } = require('playwright');

// Same evenly spaced sample as android_memory_benchmark_check.gd. Serve only
// the two sprite files from each selected folder, entirely within loopback.
function spriteFixtures() {
  const front = path.join(__dirname, '../assets/sprites/pokemon/front');
  const folders = fs.readdirSync(front).sort().map(id => path.join(front, id))
    .filter(dir => ['animation.json', 'sheet.png'].every(file => fs.existsSync(path.join(dir, file))));
  assert(folders.length >= 96, 'The animated front sprite pack is required');
  const files = new Map();
  for (let i = 0; i < 96; i++) {
    const folder = folders[Math.floor((i + 0.5) * folders.length / 96)];
    for (const file of ['animation.json', 'sheet.png']) {
      files.set('/qa-sprites/front/fixture' + i + '/' + file, path.join(folder, file));
    }
  }
  return files;
}

async function run() {
  const origin = new URL(process.env.POKEAETHER_WEB_PREVIEW_URL || 'http://127.0.0.1:8061').origin;
  assert.equal(new URL(origin).hostname, '127.0.0.1');
  const isolate = process.argv[2] === 'isolate';
  const session = process.argv[2] === 'session';
  const fixtures = session ? spriteFixtures() : new Map();
  const minutes = isolate ? 0 : Number(process.argv[session ? 3 : 2] || 15);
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
    const requests = new Map();
    const errors = [];
    const observations = [];
    await page.route('**/*', route => {
      const url = new URL(route.request().url());
      if (url.origin !== origin) return route.abort();
      if (url.pathname === '/modules/fixture.pck') downloads++;
      if (fixtures.has(url.pathname)) {
        requests.set(url.pathname, (requests.get(url.pathname) || 0) + 1);
        return route.fulfill({ path: fixtures.get(url.pathname) });
      }
      return route.continue();
    });
    page.on('pageerror', e => errors.push(e.message));
    page.on('console', message => {
      if (/SCRIPT ERROR|^ERROR:/.test(message.text())) {
        errors.push(message.text().slice(0, 250));
        console.error(errors.at(-1));
      }
      if (/^SESSION_WORK_MS /.test(message.text())) console.log(message.text());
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
    // The local QA export uses the default HTML shell. Inject the same opt-in
    // Wasm probe as the game, including for release builds without MEMORY_STATIC.
    const shell = fs.readFileSync(path.join(__dirname, '../infrastructure/web/shell.html'), 'utf8');
    const bridge = shell.match(/<script id="pokeaether-memory-probe">([\s\S]*?)<\/script>/)[1];
    await page.addInitScript({ content: bridge + `
      if (window.pokeaetherMemoryProbe) {
        const probe = window.pokeaetherMemoryProbe;
        const record = probe.record;
        probe.record = sample => {
          record(sample);
          if (sample.label.startsWith('after_')) window.recordCleanup(probe.samples.at(-1));
        };
      }
    ` });
    const query = isolate ? 'isolate' : 'soak=' + minutes + (session ? '&session' : '');
    await page.goto(origin + '/?memory-probe&' + query);
    await page.waitForFunction(() => window.battleEntryQA, null, { timeout: (minutes + 4) * 60000 });
    const result = await page.evaluate(() => window.battleEntryQA);
    assert.deepEqual(errors, []);
    assert.equal(result['desktop_web_performance_check.gd'], 0);
    assert.equal(result['remote_player_idle_check.gd'], 0);
    assert.equal(downloads, 1);
    const records = await Promise.all(observations);
    assert(records.every(sample => sample.wasmCapacityBytes > 0), 'Wasm memory was not observed');
    const samples = records.filter(s => !session || s.label === 'after_cleanup');
    if (session) {
      // The control and budget runs each fetch every sheet exactly once.
      // Reusing the lead in subsequent battles must require no further requests.
      for (const file of fixtures.keys()) assert.equal(requests.get(file), 2, file);
      const control = records.find(s => s.label === 'after_control');
      const bounded = records.find(s => s.label === 'after_budget');
      assert(bounded.textureCounterBytes < control.textureCounterBytes, 'Texture usage did not drop');
      for (const sample of samples) {
        assert.equal(sample.orphanNodeCount, 0);
        assert.equal(sample.spriteCache.inFlight, 0);
        assert.equal(sample.spriteCache.prefetchQueued, 0);
        assert.equal(sample.spriteCache.prefetchActive, 0);
        assert.deepEqual(sample.spriteCache, bounded.spriteCache);
      }
    }
    if (isolate) {
      for (const phase of ['battle', 'bag', 'both', 'map', 'environment']) {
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
