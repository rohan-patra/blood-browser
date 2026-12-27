// End-to-end check of connection profiles: the name a server is sent and the one the page reads must
// be the chosen browser's, whichever way the browser was asked for.
import { spawn } from 'node:child_process';
import net from 'node:net';

const SAY = 'JSON.stringify([sent, navigator.userAgent, typeof window.chrome, navigator.vendor])';

export async function profiles(bin, run, check, base) {
  const list = (await run('profiles')).out.toString().split('\n');
  check('profiles: names, one per line', list.includes('chrome_154') && list.every((n) => !n || n.startsWith('chrome_')), list.join());
  const info = JSON.parse((await run('profiles', '--json')).out.toString() || '{}');
  check('profiles: --json aliases', /^chrome_\d+$/.test(info.aliases?.chrome), JSON.stringify(info.aliases));
  const ua = (name) => info.profiles?.find((p) => p.name === name)?.userAgent;
  // The newest release, and an older one to tell it from.
  const chrome = ua(info.aliases?.chrome), older = ua('chrome_120');

  // Whether the server and the page were both told `agent`.
  const is = (said, agent) => { try { const [sent, own] = JSON.parse(said); return sent === agent && own === agent; } catch { return false; } };
  const cli = async (args, env = {}, say = SAY) => {
    const p = spawn(bin, ['eval', `${base}/who`, '--script', say, ...args], { env: { ...process.env, ...env }, timeout: 20000 });
    let out = ''; p.stdout.on('data', (d) => out += d); p.stderr.on('data', (d) => out += d);
    await new Promise((r) => p.on('close', r));
    try { return JSON.parse(out); } catch { return out; }
  };
  let said = await cli(['--profile', 'chrome_120']);
  check('profiles: CLI flag', is(said, older), said);
  said = await cli([], { BLOOD_PROFILE: 'chrome' });
  check('profiles: environment default', is(said, chrome) && JSON.parse(said)[2] === 'object', said);
  said = await cli(['--profile', 'chrome_120'], { BLOOD_PROFILE: 'chrome' });
  check('profiles: flag over environment', is(said, older), said);
  said = await cli(['--profile', 'none'], { BLOOD_PROFILE: 'chrome' });
  check('profiles: none over environment', said !== '' && !is(said, chrome), said);
  said = await cli(['--profile', 'chrome', '--user-agent', 'Mine/1.0']);
  check('profiles: user agent over profile', is(said, 'Mine/1.0'), said);
  const ZONE = "Intl.DateTimeFormat().resolvedOptions().timeZone + new Date(0).getTimezoneOffset()";
  said = await cli(['--profile', 'chrome'], { TZ: 'Asia/Tokyo' }, ZONE);
  check('profiles: time zone from TZ', said === 'Asia/Tokyo-540', said);
  said = await cli(['--profile', 'firefox']);
  check('profiles: unknown name', String(said).includes('blood-browser profiles'), said);

  // A server, and the address it says it listens on.
  const serve = async (...args) => {
    const p = spawn(bin, ['serve', '--port', '0', '--allow-private-networks', ...args], { stdio: ['ignore', 'pipe', 'pipe'] });
    let text = '';
    const url = await new Promise((resolve) => {
      const see = (d) => { text += d; const m = text.match(/(ws|http):\/\/127\.0\.0\.1:\d+[^\s"]*/); if (m) resolve(m[0]); };
      p.stdout.on('data', see); p.stderr.on('data', see); p.on('close', () => resolve(null));
      setTimeout(() => resolve(null), 10000).unref();
    });
    return { url, text: () => text, stop: () => p.kill() };
  };

  const cdp = await serve('--cdp', '--profile', 'chrome_120');
  try {
    check('profiles: DevTools server starts', !!cdp.url, cdp.text());
    const ws = new WebSocket(cdp.url);
    await new Promise((r, j) => { ws.onopen = r; ws.onerror = j; });
    let next = 0;
    const waits = new Map(), events = [];
    ws.onmessage = (e) => {
      const m = JSON.parse(e.data);
      if (m.id) { waits.get(m.id)?.(m); waits.delete(m.id); } else events.forEach((f) => f(m));
    };
    const call = (method, params = {}, sessionId) => new Promise((resolve, reject) => {
      const id = ++next;
      waits.set(id, (m) => m.error ? reject(new Error(`${method}: ${m.error.message}`)) : resolve(m.result));
      ws.send(JSON.stringify({ id, method, params, sessionId }));
      setTimeout(() => reject(new Error(`${method}: no answer`)), 15000).unref();
    });
    const open = async (params) => {
      const { browserContextId } = await call('Target.createBrowserContext', params);
      const { targetId } = await call('Target.createTarget', { url: 'about:blank', browserContextId });
      const { sessionId } = await call('Target.attachToTarget', { targetId, flatten: true });
      await call('Page.enable', {}, sessionId);
      return sessionId;
    };
    const visit = async (session) => {
      const loaded = new Promise((r) => events.push((m) => m.sessionId === session && m.method === 'Page.loadEventFired' && r()));
      await call('Page.navigate', { url: `${base}/who` }, session);
      await loaded;
      return (await call('Runtime.evaluate', { expression: SAY, returnByValue: true }, session)).result.value;
    };
    const version = await call('Browser.getVersion');
    check('profiles: DevTools version names the server default', version.userAgent === older, version.userAgent);
    // Chrome's full version in both places, and the one a page can ask for.
    const full = /^Chrome\/120\.0\.6099\.\d+$/;
    check('profiles: DevTools product', full.test(version.product), version.product);
    const listed = await (await fetch(`http://${new URL(cdp.url).host}/json/version`)).json();
    check('profiles: /json/version', listed.Browser === version.product, listed.Browser);
    let s = await open({});
    said = await visit(s);
    check('profiles: DevTools server default', is(said, older), said);
    await call('Blood.setProfile', { profile: 'chrome' }, s);
    said = (await call('Runtime.evaluate', { expression: 'navigator.userAgent', returnByValue: true }, s)).result.value;
    check('profiles: Blood.setProfile leaves the page shown alone', said === older, said);
    said = await visit(s);
    check('profiles: Blood.setProfile at the next navigation', is(said, chrome) && JSON.parse(said)[2] === 'object', said);
    await call('Blood.setProfile', { profile: 'none' }, s);
    said = await visit(s);
    check('profiles: Blood.setProfile none', !is(said, chrome) && !is(said, older) && JSON.parse(said)[2] === 'undefined', said);
    const refused = await call('Blood.setProfile', { profile: 'netscape' }, s).then(() => '', (e) => e.message);
    check('profiles: Blood.setProfile refuses an unknown name', refused.includes('blood-browser profiles'), refused);
    // Windows of one process: the first is closed, the second changes, and the third is as the second.
    const first = await open({});
    const popup = async (from) => {
      const before = new Set((await call('Target.getTargets')).targetInfos.map((t) => t.targetId));
      await call('Runtime.evaluate', { expression: "void window.open('about:blank')", userGesture: true }, from);
      for (let i = 0; i < 100; i++) {
        const t = (await call('Target.getTargets')).targetInfos.find((x) => x.type === 'page' && !before.has(x.targetId));
        if (t) { const { sessionId } = await call('Target.attachToTarget', { targetId: t.targetId, flatten: true }); await call('Page.enable', {}, sessionId); return sessionId; }
        await new Promise((r) => setTimeout(r, 20));
      }
      throw new Error('no popup');
    };
    const second = await popup(first);
    const { targetInfo } = await call('Target.getTargetInfo', {}, first);
    await call('Target.closeTarget', { targetId: targetInfo.targetId });
    await call('Blood.setProfile', { profile: 'none' }, second);
    await visit(second);
    const third = await popup(second);
    const shows = (await call('Runtime.evaluate', { expression: 'navigator.userAgent', returnByValue: true }, third)).result.value;
    const told = (await call('Browser.getVersion', {}, third)).userAgent;
    check('profiles: a window of a page whose opener is closed', shows === told && told !== older, `${shows} | ${told}`);
    const own = await open({ bloodProfile: 'chrome' });
    said = await visit(own);
    check('profiles: a browser context with its own', is(said, chrome), said);
    const inside = await call('Browser.getVersion', {}, own);
    check('profiles: a page session is told its own version', inside.userAgent === chrome && !inside.product.startsWith('Chrome/120.'), JSON.stringify(inside));
    const got = await call('Blood.getProfiles');
    check('profiles: Blood.getProfiles', got.profiles.length === info.profiles.length, JSON.stringify(got).slice(0, 200));
    ws.close();
  } catch (e) { check('profiles: DevTools', false, e.message); }
  cdp.stop();

  const driver = await serve('--webdriver');
  try {
    const root = driver.url.replace(/^ws/, 'http').replace(/\/(session)?$/, '');
    const post = async (at, body) => (await (await fetch(root + at, { method: 'POST', body: JSON.stringify(body) })).json()).value;
    const made = await post('/session', { capabilities: { alwaysMatch: { 'blood:profile': 'chrome_120' } } });
    check('profiles: WebDriver capabilities', made.capabilities?.userAgent === older && made.capabilities?.['blood:profile'] === 'chrome_120', JSON.stringify(made));
    check('profiles: WebDriver browserVersion', /^120\.0\.6099\.\d+$/.test(made.capabilities?.browserVersion), made.capabilities?.browserVersion);
    await post(`/session/${made.sessionId}/url`, { url: `${base}/who` });
    said = await post(`/session/${made.sessionId}/execute/sync`, { script: `return ${SAY}`, args: [] });
    check('profiles: WebDriver page', is(said, older), JSON.stringify(said));
    said = await post(`/session/${made.sessionId}/goog/cdp/execute`, { cmd: 'Browser.getVersion', params: {} });
    check('profiles: WebDriver DevTools version', said.product === `Chrome/${made.capabilities.browserVersion}` && said.userAgent === older, JSON.stringify(said));
    await fetch(`${root}/session/${made.sessionId}`, { method: 'DELETE' });
    // The version asked for is the profile's, wherever in the capabilities either stands.
    const ask = async (alwaysMatch, first = {}) => {
      const s = await post('/session', { capabilities: { alwaysMatch, firstMatch: [first] } });
      if (s.sessionId) await fetch(`${root}/session/${s.sessionId}`, { method: 'DELETE' });
      return s.capabilities?.browserVersion ?? s.error;
    };
    const wants = [
      await ask({ browserVersion: made.capabilities.browserVersion, 'blood:profile': 'chrome_120' }),
      await ask({ browserVersion: '120' }, { 'blood:profile': 'chrome_120' }),
      await ask({ browserVersion: '151', 'blood:profile': 'chrome_120' }),
      await ask({ browserVersion: '151' }),
    ];
    const v = made.capabilities.browserVersion;
    check('profiles: WebDriver version asked for', JSON.stringify(wants) === JSON.stringify([v, v, 'session not created', '151.0.0.0']), JSON.stringify(wants));
  } catch (e) { check('profiles: WebDriver', false, `${e.message} ${driver.text()}`); }
  driver.stop();

  // MCP over stdio: the model asks with its first call.
  const mcp = spawn(bin, ['mcp', '--allow-private-networks'], { stdio: ['pipe', 'pipe', 'pipe'] });
  let buffer = '', asked = 0;
  const answers = new Map();
  mcp.stdout.on('data', (d) => {
    buffer += d;
    for (let at; (at = buffer.indexOf('\n')) >= 0; buffer = buffer.slice(at + 1)) {
      const m = JSON.parse(buffer.slice(0, at));
      answers.get(m.id)?.(m);
    }
  });
  const rpc = (method, params) => new Promise((resolve) => {
    const id = ++asked;
    answers.set(id, resolve);
    mcp.stdin.write(`${JSON.stringify({ jsonrpc: '2.0', id, method, params })}\n`);
    setTimeout(() => resolve({ error: 'no answer' }), 15000).unref();
  });
  const tool = async (name, args) => JSON.stringify((await rpc('tools/call', { name, arguments: args })).result ?? {});
  await rpc('initialize', { protocolVersion: '2025-11-25', capabilities: {}, clientInfo: { name: 'smoke', version: '1' } });
  await tool('goto', { url: `${base}/who`, profile: 'chrome_120' });
  said = await tool('evaluate', { expression: '[sent, navigator.userAgent].join("|")' });
  check('profiles: MCP goto', said.includes(`${older}|${older}`), said);
  said = await tool('goto', { url: `${base}/who`, profile: 'chrome' });
  check('profiles: MCP keeps the profile of an open browser', said.includes('first call'), said);
  mcp.kill();

  // The page service takes no port 0, so borrow a free one.
  const port = await new Promise((resolve) => {
    const s = net.createServer().listen(0, '127.0.0.1', () => { const { port } = s.address(); s.close(() => resolve(port)); });
  });
  const api = spawn(bin, ['serve', '--port', String(port)], { stdio: 'ignore' });
  try {
    const root = `http://127.0.0.1:${port}`;
    for (let i = 0; i < 100 && !(await fetch(`${root}/health`).catch(() => null)); i++) await new Promise((r) => setTimeout(r, 100));
    const all = await (await fetch(`${root}/v1/profiles`)).json();
    check('profiles: HTTP list', all.profiles.length === info.profiles.length, JSON.stringify(all).slice(0, 200));
    const eval_ = async (body) => (await fetch(`${root}/v1/evaluate`, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify(body) })).text();
    said = await eval_({ url: `${base}/who`, script: '[sent, navigator.userAgent].join("|")', profile: 'chrome_120' });
    check('profiles: HTTP field', said.includes(`${older}|${older}`), said);
    said = await eval_({ url: `${base}/who`, script: '1', profile: 'netscape' });
    check('profiles: HTTP unknown name', said.includes('blood-browser profiles'), said);
  } catch (e) { check('profiles: HTTP', false, e.message); }
  api.kill();
}
