// Local web-performance QA only. Compare two fresh tabs without a backend.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { chromium } = require('playwright');

const hardware = process.argv.includes('--hardware');
const shell = fs.readFileSync(path.join(__dirname, '../infrastructure/web/shell.html'), 'utf8');
const bridge = shell.match(/<script id="pokeaether-memory-probe">([\s\S]*?)<\/script>/)[1];
const origin = new URL(process.env.POKEAETHER_WEB_PREVIEW_URL || 'http://127.0.0.1:8061').origin;

async function measure(browser, mode) {
  const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
  try {
    const errors = [];
    page.on('pageerror', e => errors.push(e.message));
    page.on('console', message => {
      if (/SCRIPT ERROR|^ERROR:/.test(message.text())) errors.push(message.text().slice(0, 250));
    });
    await page.route('**/*', route =>
      new URL(route.request().url()).origin === origin ? route.continue() : route.abort());
    await page.addInitScript({ content: bridge });
    await page.goto(origin + '/?memory-probe&panels=' + mode);
    await page.waitForFunction(() => window.battleEntryQA, null, { timeout: 240000 });
    if (hardware) {
      // Check the context Godot actually used, since Chromium can fall back to software.
      const renderer = await page.evaluate(() => {
        const gl = document.getElementById('canvas').getContext('webgl2');
        const info = gl?.getExtension('WEBGL_debug_renderer_info');
        return info ? gl.getParameter(info.UNMASKED_RENDERER_WEBGL) : '';
      });
      console.log('WEBGL_RENDERER', browser.version(), renderer);
      assert(renderer && !/swiftshader|llvmpipe|softpipe|software|lavapipe/i.test(renderer),
        'Hardware WebGL2 could not be confirmed');
    }
    const data = await page.evaluate(() => ({
      checks: window.battleEntryQA,
      report: window.pokeaetherPanelTrial,
      samples: window.pokeaetherMemoryProbe.samples.filter(s => s.label.startsWith('after_')),
    }));
    console.log(JSON.stringify(data));
    assert.deepEqual(errors, []);
    assert.equal(data.checks['desktop_web_performance_check.gd'], 0);
    assert.equal(data.checks['remote_player_idle_check.gd'], 0);
    assert.equal(data.report.reuse, mode === 'reuse');
    assert.equal(data.report.bag_us.length, 24);
    assert.equal(data.report.battle_us.length, 24);
    for (const label of ['after_bag_update', 'after_battle_close']) {
      const samples = data.samples.filter(s => s.label === label);
      assert.equal(samples.length, 24);
      assert(samples.every(s => s.wasmCapacityBytes > 0));
    }
    assert.equal(data.samples.at(-1).label, 'after_battle_free');
    return data;
  } finally {
    await page.close();
  }
}

async function run() {
  assert.equal(new URL(origin).hostname, '127.0.0.1');
  const graphics = hardware ? ['--enable-gpu', '--use-angle=gl']
    : ['--enable-unsafe-swiftshader', '--use-angle=swiftshader'];
  const browser = await chromium.launch({
    executablePath: '/usr/bin/chromium', headless: true,
    args: [...graphics, '--disable-background-timer-throttling'],
  });
  try {
    const full = await measure(browser, 'rebuild');
    const reused = await measure(browser, 'reuse');
    assert.equal(full.report.debug, reused.report.debug);
    assert(reused.report.slots < full.report.slots);
    for (const key of ['nodeCount', 'orphanNodeCount', 'resourceCount', 'textureCounterBytes']) {
      assert.equal(reused.samples.at(-1)[key], full.samples.at(-1)[key], key);
    }
    console.log('WEB_PANEL_REUSE_OK', full.report.debug ? 'debug' : 'release');
  } finally {
    await browser.close();
  }
}

run().catch(error => { console.error(error); process.exitCode = 1; });
