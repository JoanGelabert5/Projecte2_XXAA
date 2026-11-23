// Opcional: necessita Playwright i Chromium; no intervé en el desplegament.
import { createRequire } from 'node:module';
import { readFile, mkdir } from 'node:fs/promises';
import { resolve, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
const require = createRequire(import.meta.url);
const { chromium } = require(process.env.PLAYWRIGHT_MODULE || 'playwright');
const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const out = resolve(root, 'docs/evidencies');
await mkdir(out, { recursive: true });
const browser = await chromium.launch({ headless: true, args: ['--no-sandbox'] });
try {
  for (const [env, web, grafana] of [['dev',8080,3000],['prod',8081,3001]]) {
    const context = await browser.newContext({ viewport: { width: 1600, height: 1200 } });
    const page = await context.newPage();
    const errors = [];
    page.on('pageerror', e => errors.push(e.message));
    await page.goto(`http://127.0.0.1:${web}`, { waitUntil: 'networkidle' });
    await page.locator('#database.connected').waitFor();
    if (!(await page.locator('.shared-banner').evaluate(el=>el.complete && el.naturalWidth > 0))) throw Error('MinIO image not loaded');
    const replicas = new Set();
    for (let i=0;i<8;i++) {
      const response = page.waitForResponse(r => r.url().endsWith('/api/instance'));
      await page.locator('#next-instance').click();
      const json = await (await response).json();
      replicas.add(json.instance);
    }
    if (replicas.size < (env==='dev'?2:3)) throw Error('UI does not show every replica');
    await page.screenshot({ path: resolve(out,`web-${env}.png`), fullPage: true });
    if (errors.length) throw Error(JSON.stringify(errors));
    console.log(`PASS UI ${env}: estat, imatge MinIO i rèpliques ${[...replicas].join(', ')}`);
    const credentials = JSON.parse(await readFile(resolve(root,`infra/environments/${env}/secrets.auto.tfvars.json`),'utf8'));
    const auth = await context.request.post(`http://127.0.0.1:${grafana}/login`, { data: { user:'admin', password:credentials.secrets.grafana } });
    if (!auth.ok()) throw Error('Grafana login failed');
    await page.goto(`http://127.0.0.1:${grafana}/d/xxaa2?from=now-15m&to=now&refresh=10s`,{waitUntil:'networkidle'});
    await page.getByText('Logs centralitzats · tots els serveis', {exact:true}).waitFor();
    await page.waitForTimeout(4000);
    // Grafana virtualitza els panells: una captura fullPage els pot deixar en blanc.
    await page.screenshot({path:resolve(out,`grafana-${env}.png`)});
    // Un panell fora de pantalla no es munta fins que es desplaça el contenidor.
    await page.mouse.move(900, 700);
    await page.mouse.wheel(0, 900);
    const webLogs = page.getByText('Peticions web en JSON', {exact:true});
    await webLogs.waitFor();
    await webLogs.scrollIntoViewIfNeeded();
    await page.waitForTimeout(2000);
    if (!(await page.locator('body').innerText()).includes('http_request')) throw Error('No web JSON logs rendered in Grafana');
    await page.screenshot({path:resolve(out,`grafana-logs-${env}.png`)});
    if (errors.length) throw Error(JSON.stringify(errors));
    await page.mouse.move(900, 100);
    await page.mouse.wheel(0, 900);
    await page.getByText('Nginx disponible', {exact:true}).waitFor();
    await page.waitForTimeout(1500);
    await page.screenshot({path:resolve(out,`grafana-nginx-${env}.png`)});
    console.log(`PASS Grafana ${env}: panells de mètriques i logs JSON renderitzats, sessió autenticada, cap error JavaScript`);
    await context.close();
  }
  const page = await browser.newPage({ viewport: { width: 390, height: 844 } });
  await page.goto('http://127.0.0.1:8081',{waitUntil:'networkidle'});
  if (await page.evaluate(()=>document.documentElement.scrollWidth > innerWidth)) throw Error('Mobile overflow');
  await page.screenshot({path:resolve(out,'web-prod-mobile.png'),fullPage:true});
  await page.setViewportSize({width:1440,height:1000});
  await page.goto('http://127.0.0.1:8026',{waitUntil:'networkidle'});
  await page.screenshot({path:resolve(out,'mailpit-prod.png'),fullPage:true});
} finally { await browser.close(); }
