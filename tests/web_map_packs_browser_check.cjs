// Test the actual WebAssembly export, with a fresh browser profile per module.
const { chromium } = require('playwright');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const root = path.resolve(__dirname, '..');
const read = file => fs.readFileSync(path.join(root, file), 'utf8');
const url = new URL(process.env.POKEAETHER_WEB_PREVIEW_URL || 'http://127.0.0.1:8060');
assert(['127.0.0.1', 'localhost'].includes(url.hostname), 'only run against loopback');

function plans() {
  const { areas } = JSON.parse(read('generated/world_access_catalog.json'));
  const { coreMapIds } = JSON.parse(read('docs/browser-full-world-scope.json'));
  const { modules } = JSON.parse(read('builds/web/modules/manifest.json'));
  const core = coreMapIds.map(id => areas[id].scenePath);
  const required = new Set();
  for (const [id, area] of Object.entries(areas)) {
    if (!area.scenePath) continue;
    required.add(area.scenePath);
    if (id.startsWith('guild_')) core.push(area.scenePath);
  }
  const checks = [{ module: '', scenes: core }];
  const assigned = new Set(core);
  for (const [module, { scenes, file }] of Object.entries(modules)) {
    assert(scenes.length, 'Empty map module: ' + module);
    for (const scene of scenes) {
      assert(!assigned.has(scene), 'Duplicate map assignment: ' + scene);
      assigned.add(scene);
    }
    checks.push({ module, scenes, file });
  }
  for (const scene of required) assert(assigned.has(scene), 'Unassigned map: ' + scene);
  return checks;
}

async function check(browser, plan) {
  const page = await browser.newPage({ viewport: { width: 960, height: 540 } });
  const errors = [], downloads = [];
  page.on('pageerror', error => errors.push(error.message));
  page.on('console', message => {
    if (message.type() === 'error') errors.push(message.text());
  });
  page.on('response', response => {
    if (!response.ok()) errors.push(response.status() + ' ' + response.url());
  });
  await page.route('**/*', route => {
    const target = new URL(route.request().url());
    if (target.origin !== url.origin) {
      errors.push('External request to ' + target.origin);
      return route.abort();
    }
    if (target.pathname.startsWith('/modules/') && target.pathname.endsWith('.pck'))
      downloads.push(target.pathname);
    return route.continue();
  });
  try {
    await page.goto(url.href);
    // Godot reads override.cfg from the in-memory filesystem on startup.
    // The exported PCK and the release page on disk are never modified.
    await page.evaluate(async ({ plan, script }) => {
      const preload = (name, text) => engine.preloadFile(new TextEncoder().encode(text), '/' + name);
      await preload('maps.json', JSON.stringify(plan));
      await preload('override.cfg', '[application]\nrun/main_scene="/probe.tscn"\n');
      await preload('probe.tscn', '[gd_scene format=3]\n[sub_resource type="GDScript" id="1"]\n' +
        'script/source = ' + JSON.stringify(script) + '\n[node name="Probe" type="Node"]\nscript = SubResource("1")\n');
    }, { plan, script: read('tests/web_map_pack_probe.gd') });
    await page.getByRole('button', { name: 'Play now' }).click();
    await page.waitForFunction(() => window.mapResult || window.pokeaetherPreview.state === 'error',
      null, { timeout: 240000 });
    const report = await page.evaluate(() => window.mapResult);
    assert.equal(report?.count, plan.scenes.length, report?.error || 'Map check failed');
    assert.deepEqual(downloads, plan.file ? ['/modules/' + plan.file] : []);
    assert.deepEqual(errors, []);
    for (const sound of report.sounds) {
      const file = sound.replace(/^res:\/\/assets\//, 'builds/web/browser-audio/');
      assert(fs.statSync(path.join(root, file)).size > 0, 'Empty browser sound: ' + sound);
    }
    console.log('PASS', plan.module || 'core', report.count, 'scenes');
  } catch (error) {
    console.error(plan.module || 'core', await page.evaluate(() => window.currentMap).catch(() => null), errors.slice(0, 10));
    throw error;
  } finally {
    await page.close();
  }
}

(async () => {
  const browser = await chromium.launch({
    executablePath: process.env.POKEAETHER_CHROME_PATH || undefined,
    args: ['--enable-unsafe-swiftshader'],
  });
  try {
    for (const plan of plans()) await check(browser, plan);
  } finally {
    await browser.close();
  }
})().catch(error => { console.error(error); process.exitCode = 1; });
