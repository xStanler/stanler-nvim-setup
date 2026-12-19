"use strict";
const $ = (s, root = document) => root.querySelector(s);
const $$ = (s, root = document) => [...root.querySelectorAll(s)];
const RAW = "https://raw.githubusercontent.com/xStanler/stanler-nvim-setup/master/";
const say = (text) => { $("#said").textContent = text; };

/* theme */
const themeButton = $("#theme");
const showTheme = () => { themeButton.textContent = document.documentElement.dataset.theme === "dark" ? "Light theme" : "Dark theme"; };
themeButton.hidden = false;
showTheme();
themeButton.addEventListener("click", () => {
  const next = document.documentElement.dataset.theme === "dark" ? "light" : "dark";
  document.documentElement.dataset.theme = next;
  try { localStorage.setItem("theme", next); } catch (e) { /* private mode */ }
  showTheme();
});

/* the player: the plugin table is the single list of plugins */
const plugins = $$("#plugin-table tr").map((tr) => ({
  id: tr.dataset.id, name: tr.cells[0].textContent, about: tr.cells[1].textContent, on: true,
}));
const list = $("#rows");
let cursor = 0;
let spin = 0;
// the disc turns a notch each time you use the player
const turn = () => { spin += 40; $(".disc").style.rotate = `${spin}deg`; };

for (const [i, p] of plugins.entries()) {
  const li = document.createElement("li");
  const b = document.createElement("button");
  b.type = "button";
  b.setAttribute("role", "checkbox");
  b.addEventListener("click", () => { cursor = i; p.on = !p.on; turn(); render(); });
  li.append(b);
  list.append(li);
  p.button = b;
}

function commands() {
  const picked = plugins.filter((p) => p.on).map((p) => p.id);
  const value = picked.length === plugins.length ? "" : picked.join(",") || "none";
  return {
    ps: (value ? `$env:NVIM_PLUGINS = "${value}"; ` : "") + `irm ${RAW}install.ps1 | iex`,
    sh: `curl -fsSL ${RAW}install.sh | ` + (value ? `NVIM_PLUGINS=${value} ` : "") + "bash",
  };
}

function render() {
  for (const [i, p] of plugins.entries()) {
    p.button.textContent = `${p.on ? "\u25A0" : "\u25A1"} ${p.name}`;
    p.button.setAttribute("aria-checked", p.on);
    p.button.toggleAttribute("data-cursor", i === cursor);
    p.button.tabIndex = i === cursor ? 0 : -1;
  }
  // keep the cursor row inside the screen without scrolling the page
  const row = plugins[cursor].button.parentElement;
  if (row.offsetTop < list.scrollTop) list.scrollTop = row.offsetTop;
  else if (row.offsetTop + row.offsetHeight > list.scrollTop + list.clientHeight)
    list.scrollTop = row.offsetTop + row.offsetHeight - list.clientHeight;
  $("#count").textContent = `${plugins.filter((p) => p.on).length}/${plugins.length}`;
  $("#about").textContent = plugins[cursor].about;
  const cmd = commands();
  for (const code of $$("code[data-cmd]")) code.textContent = cmd[code.dataset.cmd];
}

function press(key) {
  turn();
  const n = plugins.length;
  if (key === "up") cursor = (cursor - 1 + n) % n;
  if (key === "down") cursor = (cursor + 1) % n;
  if (key === "toggle") plugins[cursor].on = !plugins[cursor].on;
  if (key === "all") { const on = plugins.some((p) => !p.on); plugins.forEach((p) => { p.on = on; }); }
  render();
}
for (const b of $$(".key")) b.addEventListener("click", () => press(b.dataset.key));
list.addEventListener("keydown", (e) => {
  const key = { ArrowUp: "up", k: "up", ArrowDown: "down", j: "down", a: "all" }[e.key];
  if (!key) return;
  e.preventDefault();
  press(key);
  plugins[cursor].button.focus({ preventScroll: true });
});
render();

/* operating system tabs */
const tabs = $$('[role="tab"]');
function pick(os, focus) {
  for (const t of tabs) {
    const on = t.dataset.os === os;
    t.setAttribute("aria-selected", on);
    t.tabIndex = on ? 0 : -1;
    $(`#${t.getAttribute("aria-controls")}`).hidden = !on;
    if (on && focus) t.focus();
  }
}
tabs.forEach((t, i) => {
  t.addEventListener("click", () => pick(t.dataset.os));
  t.addEventListener("keydown", (e) => {
    const step = { ArrowLeft: -1, ArrowRight: 1 }[e.key];
    if (step) pick(tabs[(i + step + tabs.length) % tabs.length].dataset.os, true);
  });
});
const ua = navigator.userAgent;
pick(/Mac/.test(ua) ? "mac" : /Linux|X11/.test(ua) && !/Android/.test(ua) ? "linux" : "win");

/* copy */
for (const button of $$(".copy")) {
  button.addEventListener("click", async () => {
    const code = $("code", button.parentElement);
    try {
      await navigator.clipboard.writeText(code.textContent);
      button.textContent = "Copied";
      say("Command copied");
    } catch (e) {
      getSelection().selectAllChildren(code);
      button.textContent = "Selected, press Ctrl+C";
    }
    setTimeout(() => { button.textContent = "Copy"; }, 2000);
  });
}

/* download the newest installer as a file (the browser would otherwise just show the text) */
for (const link of $$("a.dl")) {
  link.addEventListener("click", async (e) => {
    e.preventDefault();
    try {
      const response = await fetch(link.href);
      if (!response.ok) throw new Error(response.status);
      const url = URL.createObjectURL(new Blob([await response.arrayBuffer()], { type: "application/octet-stream" }));
      const a = Object.assign(document.createElement("a"), { href: url, download: link.getAttribute("download") });
      a.click();
      setTimeout(() => URL.revokeObjectURL(url), 1000);
      say(`${a.download} downloaded`);
    } catch (err) {
      location.href = link.href;
    }
  });
}
