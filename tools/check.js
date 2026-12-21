// node tools/check.js : screenshots + behaviour checks, all views in parallel
const { chromium } = require("./node_modules/playwright-core");
const http = require("http"), fs = require("fs"), path = require("path");
const DOCS = path.join(__dirname, "..", "docs"), SHOTS = path.join(__dirname, "shots");
const TYPES = { ".html": "text/html", ".css": "text/css", ".js": "text/javascript", ".webp": "image/webp", ".png": "image/png", ".woff2": "font/woff2", ".svg": "image/svg+xml" };
const shells = path.join(process.env.LOCALAPPDATA, "ms-playwright", "chromium_headless_shell-1259");
const exe = path.join(shells, fs.readdirSync(shells).find((d) => d.startsWith("chrome")), "chrome-headless-shell.exe");

const server = http.createServer((q, r) => {
  const file = path.join(DOCS, decodeURIComponent(q.url.split("?")[0]).replace(/\/$/, "/index.html"));
  fs.readFile(file, (err, data) => {
    if (err) { r.writeHead(404); return r.end(); }
    r.writeHead(200, { "content-type": TYPES[path.extname(file)] || "text/plain" });
    r.end(data);
  });
});

async function view(browser, base, name, size, theme) {
  const context = await browser.newContext({ viewport: size, colorScheme: theme, acceptDownloads: true, reducedMotion: "reduce" });
  await context.grantPermissions(["clipboard-read", "clipboard-write"]);
  const page = await context.newPage();
  const problems = [];
  page.on("console", (m) => m.type() === "error" && problems.push(m.text()));
  page.on("pageerror", (e) => problems.push(e.message));
  page.on("response", (r) => r.status() >= 400 && problems.push(`${r.status()} ${r.url()}`));
  await page.goto(base, { waitUntil: "networkidle" });
  await page.waitForFunction(() => document.querySelector(".wordmark.glass"), null, { timeout: 30000 });
  await page.waitForTimeout(800);
  await page.screenshot({ path: path.join(SHOTS, `${name}-fold.png`) });
  await page.screenshot({ path: path.join(SHOTS, `${name}-full.png`), fullPage: true });
  const overflow = await page.evaluate(() => document.documentElement.scrollWidth - innerWidth);
  const glass = await page.locator(".glass").count();
  const out = { name, overflow, problems, glass };
  if (name === "desk-light") {
    const code = (os) => page.textContent(`#p-${os} code[data-cmd]`);
    out.allOn = await code("win");
    await page.click(".k-toggle");            // autopairs off
    await page.click(".k-down");
    await page.click(".k-toggle");            // claude off
    out.ps = await code("win");
    out.sh = await code("mac");
    await page.click(".k-all");               // all on
    await page.click(".k-all");               // all off
    out.none = await code("linux");
    for (let i = 0; i < 12; i++) await page.click(".k-down");
    out.cursor = await page.evaluate(() => {
      const list = document.querySelector("#rows"), row = document.querySelector("[data-cursor]").parentElement;
      return { row: row.textContent, visible: row.offsetTop >= list.scrollTop - 1 && row.offsetTop + row.offsetHeight <= list.scrollTop + list.clientHeight + 1, pageScrolled: scrollY };
    });
    await page.click("#t-mac");
    await page.click("#p-mac .copy");
    out.clipboard = await page.evaluate(() => navigator.clipboard.readText());
    const [download] = await Promise.all([page.waitForEvent("download", { timeout: 20000 }), page.click("#p-mac a.dl")]);
    const saved = fs.readFileSync(await download.path(), "utf8");
    out.download = `${download.suggestedFilename()} ${saved.length} bytes ${saved.split("\n")[0]}`;
    await page.click("#theme");
    await page.reload({ waitUntil: "networkidle" });
    out.themeKept = await page.getAttribute("html", "data-theme");
    out.jsonld = JSON.parse(await page.textContent('script[type="application/ld+json"]'))["@graph"].length;
  }
  await context.close();
  return out;
}

server.listen(0, async () => {
  fs.mkdirSync(SHOTS, { recursive: true });
  const base = `http://127.0.0.1:${server.address().port}/`;
  const browser = await chromium.launch({ executablePath: exe, args: ["--enable-gpu", "--ignore-gpu-blocklist", "--use-angle=d3d11"] });
  const desk = { width: 1280, height: 860 }, phone = { width: 375, height: 760 };
  const results = await Promise.all([
    view(browser, base, "desk-light", desk, "light"), view(browser, base, "desk-dark", desk, "dark"),
    view(browser, base, "phone-light", phone, "light"), view(browser, base, "phone-dark", phone, "dark"),
  ]);
  console.log(JSON.stringify(results, null, 1));
  const moving = await browser.newPage({ viewport: { width: 700, height: 500 } });
  await moving.goto(base, { waitUntil: "networkidle" });
  await moving.waitForSelector(".wordmark.glass", { timeout: 30000 });
  const frame = () => moving.evaluate(() => document.querySelector(".wordmark .liquid").toDataURL());
  const first = await frame();
  await moving.waitForTimeout(1200);
  console.log(JSON.stringify({ animates: first !== await frame() }));
  await moving.close();
  const tall = await browser.newPage({ viewport: { width: 700, height: 900 }, deviceScaleFactor: 2, colorScheme: "dark", reducedMotion: "reduce" });
  await tall.goto(base, { waitUntil: "networkidle" });
  await tall.waitForSelector(".wordmark.glass", { timeout: 30000 });
  const glass = await tall.evaluate(() => document.querySelector(".wordmark .liquid").toDataURL());
  fs.writeFileSync(path.join(SHOTS, "glass-wordmark.png"), Buffer.from(glass.split(",")[1], "base64"));
  await tall.close();
  const og = await browser.newPage({ viewport: { width: 1200, height: 630 } });
  await og.goto(require("url").pathToFileURL(path.join(__dirname, "og.html")).href, { waitUntil: "networkidle" });
  await og.screenshot({ path: path.join(DOCS, "assets", "og.png") });
  await browser.close();
  server.close();
});
