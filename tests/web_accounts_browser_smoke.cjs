// Real account HTTP handlers + in-memory SQLite over a private subprocess pipe.
// No backend port, Compose change, production traffic or saved test credentials.
const { chromium } = require('playwright');
const { spawn } = require('node:child_process');
const readline = require('node:readline');
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');

(async () => {
  const frontend = path.resolve(__dirname, '..');
  const backend = path.resolve(frontend, '../backend');
	const previewUrl = process.env.POKEAETHER_WEB_PREVIEW_URL || 'http://127.0.0.1:8060';
	assert(['127.0.0.1', 'localhost'].includes(new URL(previewUrl).hostname), 'browser test only targets loopback');
  const python = process.env.POKEAETHER_TEST_PYTHON;
  assert(python, 'Set POKEAETHER_TEST_PYTHON to the account-service test Python');
  const bridge = spawn(python, ['tests/web_browser_bridge.py', frontend], {
    cwd: path.join(backend, 'account-service'), stdio: ['pipe', 'pipe', 'pipe'],
		env: { ...process.env, POKEAETHER_WEB_BROWSER_TEST: '1', POKEAETHER_WEB_PREVIEW_ORIGIN: previewUrl },
  });
  let bridgeError = '';
  let closing = false;
  bridge.stderr.on('data', chunk => { bridgeError += chunk.toString(); });
  const pending = [];
  readline.createInterface({ input: bridge.stdout }).on('line', line => pending.shift()?.resolve(JSON.parse(line)));
  bridge.on('exit', (code, signal) => {
    for (const task of pending.splice(0)) {
      if (closing) task.resolve({ status: 503, body: '{}' });
      else task.reject(new Error(`Isolated account fixture exited (code ${code}, signal ${signal}): ${bridgeError.slice(-1000)}`));
    }
  });
  const request = data => new Promise((resolve, reject) => {
    pending.push({ resolve, reject }); bridge.stdin.write(JSON.stringify(data) + '\n');
  });
  const browser = await chromium.launch({ executablePath: process.env.POKEAETHER_CHROME_PATH || undefined, headless: true, args: ['--enable-unsafe-swiftshader'] });
  const context = await browser.newContext({ viewport: { width: 1440, height: 900 } });
  await context.addInitScript(() => {
    window.pokeaetherMemoryProbe = { samples: [], record(sample) { this.samples.push(sample); } };
  });
  const requireNameChange = Boolean(process.env.POKEAETHER_REQUIRED_NAME_CHANGE);
  const jailTest = Boolean(process.env.POKEAETHER_THIEVING_ONLY);
  let lastPosition = {};
  let presencePositions = 0;
  let lastPresenceMapId = '';
  let lastPresenceAppearance = {};
  const presenceAppearances = [];
  await context.routeWebSocket('**/api/ws/world-presence*', socket => {
    socket.onMessage(raw => {
      const message = JSON.parse(raw);
      if (message.type === 'ping') socket.send(JSON.stringify({type: 'pong'}));
      if (message.type === 'position') {
        presencePositions += 1;
        lastPresenceMapId = message.mapId;
        lastPosition = message.position;
        lastPresenceAppearance = message.appearance || {};
        presenceAppearances.push(lastPresenceAppearance);
        socket.send(JSON.stringify({type: 'snapshot', rosterRevision: presencePositions, players: [
          {userId: 1001, username: 'Native Fixture', mapId: message.mapId, position: {x: message.position.x + 64, y: message.position.y}, gender: 'male'},
          {userId: 1002, username: 'Browser Fixture', mapId: message.mapId, position: {x: message.position.x - 64, y: message.position.y}, gender: 'female'},
        ]}));
      }
    });
  });
  await context.routeWebSocket('**/api/ws/chat*', socket => {
    socket.onMessage(raw => {
      if (JSON.parse(raw).type === 'ping') socket.send(JSON.stringify({type: 'pong'}));
    });
  });
  const page = await context.newPage();
  const errors = [], external = [], api = [], pokemonAssets = [], homeAssets = [], modules = [];
  const output = path.join(frontend, 'builds/web-accounts-qa');
  fs.mkdirSync(output, { recursive: true });
  await context.route('**/*', async route => {
    const req = route.request(), url = new URL(req.url());
		if (url.origin !== new URL(previewUrl).origin) { external.push(url.origin); return route.abort(); }
		if (url.pathname.startsWith('/pokemon-assets/battle/') || url.pathname.startsWith('/pokemon-assets/gen5/')) {
			pokemonAssets.push(url.pathname);
		}
    if (jailTest && req.method() === 'POST' && url.pathname.startsWith('/api/game/thieving/')) {
      const destination = (spawnMarker, x, y) => ({
        mapId: 'kanto_viridian_city', facingDirection: 'down', spawnMarker, position: { x, y },
        mapScenePath: 'res://scenes/overworld/kanto/towns/viridian_city/viridian_city.tscn',
      });
      if (url.pathname === '/api/game/thieving/pickpocket') return route.fulfill({ json: {
        state: { jailed: true, jailRemainingSeconds: 600 }, outcome: 'arrested',
        arrest: { sentenceSeconds: 600, destination: destination('ViridianJail', 1552, 1392) },
      } });
      if (url.pathname === '/api/game/thieving/jail/release') return route.fulfill({ json: {
        state: { jailed: false }, destination: destination('FromPokecenter', 1136, 1488),
      } });
    }
    if (url.pathname.startsWith('/modules/')) modules.push(url.pathname);
    if (url.pathname.startsWith('/home-icons/')) homeAssets.push(url.pathname);
    if (!url.pathname.startsWith('/api/')) return route.continue();
		const result = await request({ method: req.method(), path: url.pathname, body: req.postData() || '', headers: req.headers() });
    api.push({ path: url.pathname, status: result.status });
    return route.fulfill({ status: result.status, contentType: 'application/json', body: result.body });
  });
  page.on('pageerror', () => errors.push('pageerror'));
  page.on('console', message => {
    if (message.type() === 'error' && !message.text().includes('Failed to load resource')) errors.push(message.text().replace(/token=[^&'\s]+/g, 'token=[redacted]'));
  });
  const start = async () => {
    await page.getByRole('button', { name: 'Play now' }).click();
    await page.waitForFunction(() => window.pokeaetherPreview?.loginReady, null, { timeout: 120000 });
    await page.waitForTimeout(2500);
  };
  const waitForApi = async (predicate, timeoutMs) => {
    const deadline = Date.now() + timeoutMs;
    while (!api.some(predicate)) {
      if (Date.now() >= deadline) throw new Error('Timed out waiting for browser demo API state');
      await page.waitForTimeout(100);
    }
  };
  try {
		await page.goto(previewUrl);
    if (jailTest) {
      await page.evaluate(async script => {
        const preload = (path, text) => engine.preloadFile(new TextEncoder().encode(text), path);
        await preload('/override.cfg', '[autoload]\nJailProbe="/jail.gd"\n');
        await preload('/jail.gd', script);
      }, fs.readFileSync(path.join(frontend, 'tests/web_thieving_probe.gd'), 'utf8'));
    }
    await start();
    if (jailTest) assert(await page.evaluate(() => window.jailProbeReady), 'Thieving test scene starts');
    if (process.env.POKEAETHER_STARTUP_ASSETS_ONLY) {
      await page.waitForFunction(() => document.getElementById('login-video').currentTime > 0);
      assert.equal(await page.evaluate(() => document.getElementById('canvas').getContext('webgl2').getContextAttributes().alpha), true);
    }
    // The Godot canvas link calls this same shell entry point. Invoke it
    // directly so password-recovery/link layout changes do not make account
    // registration coverage depend on a viewport coordinate.
    await page.evaluate(() => window.pokeaetherOpenRegistration());
    await page.getByLabel('Username', { exact: true }).fill('browsertrainer');
    await page.getByLabel('Email', { exact: true }).fill('browsertrainer@example.test');
    await page.getByLabel('Password', { exact: true }).fill('test-only correct horse');
    await page.getByLabel('Confirm password', { exact: true }).fill('test-only correct horse');
    await page.getByRole('checkbox').nth(0).check();
    await page.getByRole('checkbox').nth(1).check();
    await page.getByRole('button', { name: 'Create account', exact: true }).click();
    await page.getByText('Account created. Check your email', { exact: false }).waitFor();
    await page.screenshot({ path: path.join(output, 'registration.png') });
    assert.equal((await request({ command: 'verify_test_email' })).status, 200);
    if (process.env.POKEAETHER_WORLD_MAP) {
      assert(process.env.POKEAETHER_STARTUP_ASSETS_ONLY, 'map smoke uses bounded startup checks');
      const catalog=JSON.parse(fs.readFileSync(path.join(frontend,'generated/world_access_catalog.json'),'utf8'));
      const mapId=process.env.POKEAETHER_WORLD_MAP;
      const spawn=Object.values(catalog.areas[mapId].spawnPoints)[0];
      assert.equal((await request({command:'prepare_misty_map',checkpoint:'trainer_school',mapId,
        position:{x:spawn.tile.x*32+16,y:spawn.tile.y*32+16},facingDirection:spawn.facingDirection})).status,200);
    } else {
      if (process.env.POKEAETHER_STARTUP_ASSETS_ONLY) {
        assert.equal((await request({command: 'prepare_misty_map', checkpoint: 'trainer_school',
          mapId: 'kanto_players_house', position: {x: 432, y: 976}})).status, 200);
      }
      assert.equal((await request({ command: 'prepare_custom_exit_state', requireNameChange })).status, 200);
    }
    await page.getByRole('button', { name: 'Back to login' }).click();
    await page.mouse.click(600, 494); // Return focus to the Godot username field.
    await page.screenshot({ path: path.join(output, 'login.png') });
    await page.keyboard.type('browsertrainer');
    await page.keyboard.press('Enter');
    await page.keyboard.type('test-only correct horse');
    // Remember me using the Godot focus chain, then submit from password.
    await page.keyboard.press('Tab');
    await page.keyboard.press('Space');
		await page.keyboard.press('Shift+Tab');
		await page.keyboard.press('Enter');
		await waitForApi(item => item.path === '/api/auth/web/login' && item.status === 200, 30000);
    if (requireNameChange) {
      // Focus the canvas input in the required rename dialog.
      await page.waitForTimeout(1000);
      await page.mouse.click(667, 476);
      await page.keyboard.type('RenamedTrainer');
      await page.mouse.click(857, 543);
      await waitForApi(item => item.path === '/api/auth/name-change' && item.status === 200, 30000);
    }
		// Godot renders the confirmation inside its canvas, so a DOM role click
		// does not activate this button. Wait for the response to be rendered,
		// then use its stable viewport position.
		await page.waitForTimeout(750);
		for (let attempt = 0; attempt < 10 && !(await page.evaluate(() => Boolean(window.pokeaetherPreview?.worldReady))); attempt += 1) {
			await page.mouse.click(850, 524);
			await page.waitForTimeout(500);
		}
		await page.waitForFunction(() => window.pokeaetherPreview?.worldReady, null, { timeout: 120000 });
		await waitForApi(item => item.path === '/api/game/profile' && item.status === 200, 30000);
		await waitForApi(item => ['/api/game/story', '/api/game/story/bootstrap'].includes(item.path) && item.status === 200, 30000);
		await page.waitForTimeout(3000);
    await page.screenshot({ path: path.join(output, 'world.png') });
    if (process.env.POKEAETHER_WORLD_MAP) {
      const mapId=process.env.POKEAETHER_WORLD_MAP;
      await page.waitForFunction(()=>window.pokeaetherPreview?.worldReady);
      assert.equal(lastPresenceMapId,mapId,'world restores the requested later map');
      assert(modules.includes('/modules/kanto-extended-maps.pck'),'later map downloads the extended pack');
      assert(!errors.some(message=>/^(SCRIPT ERROR|ERROR:)/.test(message)), 'map loads without script/resource errors');
      assert.deepEqual(external,[]);
      await page.screenshot({path:path.join(output,mapId+'.png')});
      console.log('web_accounts_browser_smoke: PASS (on-demand world map '+mapId+')');
      return;
    }
    if (process.env.POKEAETHER_STARTUP_ASSETS_ONLY) {
      assert(await page.evaluate(() => {
        const video = document.getElementById('login-video');
        return video.hidden && video.paused && !video.hasAttribute('src');
      }), 'world entry stops video and releases its source');
      await page.mouse.click(1363, 85); // Open the unlocked Pokédex.
      const homeDeadline = Date.now() + 30000;
      while (!homeAssets.some(name => name.endsWith('.png'))) {
        assert(Date.now() < homeDeadline, 'visible Pokédex HOME images load');
        await page.waitForTimeout(100);
      }
      await page.waitForTimeout(2000);
      await page.screenshot({path: path.join(output, 'home-icons.png')});
      const normalRequests = homeAssets.length;
      await page.mouse.move(425, 620);
      await page.mouse.wheel(0, 350);
      await page.waitForTimeout(1500);
      assert(homeAssets.length > normalRequests, 'scrolling downloads newly visible HOME icons');
      const beforeShiny = homeAssets.length;
      await page.mouse.click(476, 310); // Shiny view.
      await page.waitForTimeout(2000);
      assert(homeAssets.length > beforeShiny, 'shiny view requests distinct HOME images');
      await page.screenshot({path: path.join(output, 'home-icons-shiny.png')});
      assert(homeAssets.some(name => name.endsWith('/catalog.json')), 'HOME catalog loads');
      assert(homeAssets.some(name => name.endsWith('.png')), 'visible HOME images download on demand');
      assert(homeAssets.length < 45, 'opening Pokédex does not fetch the entire HOME collection');
      assert.deepEqual(external, []);
      assert(!errors.some(message => /^(SCRIPT ERROR|ERROR:)/.test(message)), 'startup has no script or resource errors');
      fs.writeFileSync(path.join(output, 'startup-assets.json'), JSON.stringify({homeAssets, videoStopped: true}, null, 2));
      console.log('web_accounts_browser_smoke: PASS (startup assets: login video, world entry, individual HOME icons)');
      return;
    }
		assert(api.some(item => item.path === '/api/game/profile' && item.status === 200), 'browser profile supplies the initial world position');
    assert(api.some(item => ['/api/game/story', '/api/game/story/bootstrap'].includes(item.path) && item.status === 200), 'shared story loads through the browser boundary');
		await waitForApi(item => item.path === '/api/game/encounter-guard' && item.status === 200, 30000);
		assert(api.some(item => item.path.startsWith('/api/npcs/') && item.status === 200), 'demo NPC metadata really loads');
		assert(presencePositions > 0, 'browser publishes its world position through the websocket');
		assert(api.some(item => item.path === '/api/game/player-position/teleport-ack' && item.status === 200), 'browser acknowledges the pending staff teleport through its scoped route');
		assert(presenceAppearances.some(value => value.top === 'Adinho_Shirt'), `browser publishes its canonical custom outfit to native clients: ${JSON.stringify(presenceAppearances)}`);
		await page.keyboard.press('ArrowDown');
		await waitForApi(item => item.path === '/api/game/world/transitions/kanto_players_house__to_pallet_town/enter' && item.status === 200, 30000);
		const transitionDeadline = Date.now() + 30000;
		while (lastPresenceMapId !== 'kanto_pallet_town') {
			assert(Date.now() < transitionDeadline, 'browser must open Pallet Town and publish its new location');
			await page.waitForTimeout(100);
		}
		await page.screenshot({ path: path.join(output, 'world-after-house-exit.png') });
    if (jailTest) {
      const at = (x, y) => lastPresenceMapId === 'kanto_viridian_city' &&
        lastPosition.x === x && lastPosition.y === y;
      await page.evaluate(() => { window.startJailProbe = true; });
      const deadline = Date.now() + 60000;
      while (!at(1552, 1392)) {
        const error = await page.evaluate(() => window.jailProbeError);
        assert(!error && Date.now() < deadline, error || 'Arrival at ViridianJail');
        await page.waitForTimeout(100);
      }
      while (!(await page.evaluate(() => window.jailProbeDone))) {
        assert(Date.now() < deadline, 'Finish arrival dialogue and release');
        await page.mouse.click(720, 660);
        await page.waitForTimeout(500);
      }
      while (!at(1136, 1488)) {
        assert(Date.now() < deadline, 'Release publishes the position outside Viridian Jail');
        await page.waitForTimeout(100);
      }
      assert(!errors.some(line => /^(SCRIPT ERROR|ERROR:)/.test(line)), errors.join('\n'));
      assert.deepEqual(external, []);
      console.log('web_accounts_browser_smoke: PASS (Thieving arrest and release in Viridian City)');
      return;
    }
		await page.mouse.click(207, 27); // Open the browser PvP menu.
		await page.waitForTimeout(500);
		await page.screenshot({ path: path.join(output, 'pvp-menu.png') });
		await page.mouse.click(330, 250); // Choose AI Sparring.
		await waitForApi(item => item.path === '/api/battle/pvp/training/ai/teams' && item.status === 200, 30000);
		await page.waitForTimeout(2000);
		await page.screenshot({ path: path.join(output, 'ai-sparring.png') });
		assert(api.some(item => item.path === '/api/battle/pvp/training/ai/teams' && item.status === 200), 'AI Sparring catalog loads');
		await page.mouse.click(550, 436);
		await page.waitForTimeout(500);
		await page.mouse.click(450, 495); // Catalog team in Godot's popup menu.
		await page.waitForTimeout(1000);
		await page.mouse.click(975, 739);
		await waitForApi(item => item.path === '/api/battle/pvp/training/ai/battles' && item.status === 200, 30000);
		await waitForApi(item => item.path === '/api/battle/web-ai-e2e/npc/lead' && item.status === 200, 90000);
		const spriteDeadline = Date.now() + 60000;
		while (!['back/pikachu/sheet.png', 'front/eevee/sheet.png'].every(suffix => pokemonAssets.some(p => p.endsWith(suffix)))) {
			assert(Date.now() < spriteDeadline, 'AI battle must finish its intro and request both Gen5 sprites');
			await page.waitForTimeout(250);
		}
		await page.waitForTimeout(2000);
		await page.screenshot({ path: path.join(output, 'ai-battle-start.png') });
		assert(api.some(item => item.path === '/api/battle/web-ai-e2e/lead' && item.status === 200), 'browser submits its AI Sparring lead');
		assert(api.some(item => item.path === '/api/battle/web-ai-e2e/npc/lead' && item.status === 200), 'AI lead resolves');
		for (let attempt = 0; attempt < 20 && !api.some(item => item.path.startsWith('/api/battle/web-ai-e2e/choice-and-resolve')); attempt += 1) {
			await page.mouse.click(1100, 740); // Choose Thunderbolt once the intro reveals its move controls.
			await page.waitForTimeout(1000);
		}
		await waitForApi(item => item.path.startsWith('/api/battle/web-ai-e2e/choice-and-resolve') && item.status === 200, 30000);
		await page.waitForTimeout(5000);
		await page.screenshot({ path: path.join(output, 'ai-battle-turn.png') });
    assert.deepEqual(external, []);
		assert(!errors.some(item => item.includes('generated/tiled_visuals')), 'browser map resources load without runtime errors');
		fs.writeFileSync(path.join(output, 'result.json'), JSON.stringify({ api, errors, external, pokemonAssets, presencePositions, lastPresenceMapId, lastPresenceAppearance, registration: true, world: true, houseExit: true, aiSparringStarted: true, aiTurnSubmitted: true }, null, 2));
		console.log('web_accounts_browser_smoke: PASS (registration, login, world presence, Gen5 sprites, AI Sparring start and turn)');
  } finally {
		closing = true;
    fs.writeFileSync(path.join(output, 'requests.json'), JSON.stringify(api, null, 2));
		fs.writeFileSync(path.join(output, 'pokemon-assets.json'), JSON.stringify(pokemonAssets, null, 2));
		fs.writeFileSync(path.join(output, 'errors.json'), JSON.stringify(errors, null, 2));
		// This contains only a traceback from the isolated, synthetic fixture.
    fs.writeFileSync(path.join(output, 'bridge-stderr.log'), bridgeError);
    fs.writeFileSync(path.join(output, 'memory-probe.json'), JSON.stringify(
      await page.evaluate(() => window.pokeaetherMemoryProbe?.samples || []).catch(() => []), null, 2));
    await page.screenshot({ path: path.join(output, 'last-state.png') }).catch(() => {});
    await browser.close();
    bridge.stdin.end();
  }
})().catch(error => { console.error(error.message); process.exitCode = 1; });
