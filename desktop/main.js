// =====================================================================
// POLICY4US Desktop — Electron main process (Windows-first for this build)
// Launches the R/Shiny app (PolicyLens) on a free local port, shows it in a
// native window, manages the R process. Adapted from the GIS4US Spatial
// Research Suite desktop shell (gisforus-platform/desktop/main.js), with the
// GIS4US-specific onboarding wizard, local GEE compute service, licence
// gate and Razorpay checkout removed -- POLICY4US is a free, open tool with
// none of that.
//
// R runtime (Phase 1, same as GIS4US's own Mac shell): uses the SYSTEM R
// already installed (Rscript on PATH with the app's packages). No bundled
// portable R yet -- the end user needs R + packages.txt installed first.
//
// Config via env:
//   POLICY4US_APP_DIR     path to the Shiny app dir (default: .. , i.e. the
//                         PolicyLens project root, which has app.R)
//   POLICY4US_R           force a specific Rscript/R.exe path
//   POLICY4US_TIMEOUT_MS  server-start timeout (default 300000)
// =====================================================================
const { app, BrowserWindow, Menu, shell, dialog } = require('electron');
const { spawn, execFileSync } = require('child_process');
const http = require('http');
const net = require('net');
const path = require('path');
const fs = require('fs');

app.setName('POLICY4US');

let rProc = null;
let win = null;
let rExited = null;

// ---- startup logging ---------------------------------------------------
const RLOG_MAX = 16000;
let rLogTail = '';
let logStream = null;
function logFilePath() {
  try {
    const dir = path.join(app.getPath('userData'), 'logs');
    fs.mkdirSync(dir, { recursive: true });
    return path.join(dir, 'startup.log');
  } catch (e) { return null; }
}
function openLog() {
  if (logStream) return;
  try { const f = logFilePath(); if (f) logStream = fs.createWriteStream(f, { flags: 'a' }); } catch (e) {}
}
function logLine(s) {
  const line = '[' + new Date().toISOString() + '] ' + s + '\n';
  try { process.stdout.write(line); } catch (e) {}
  try { openLog(); if (logStream) logStream.write(line); } catch (e) {}
}
function recordR(prefix, buf) {
  const s = prefix + buf.toString();
  try { process.stdout.write(s); } catch (e) {}
  try { openLog(); if (logStream) logStream.write(s); } catch (e) {}
  rLogTail = (rLogTail + s).slice(-RLOG_MAX);
}
function exitError(info, what) {
  let msg = (what || 'The R engine') + ' stopped before the app was ready';
  if (info && info.spawnError) return new Error('Could not launch R: ' + info.spawnError);
  if (info && info.code !== null && info.code !== undefined) msg += ' (exit code ' + info.code + ')';
  return new Error(msg);
}

// ---- resolve R runtime (system only, for now) ---------------------------
const IS_WIN = process.platform === 'win32';
const RES_BASE = app.isPackaged ? process.resourcesPath : __dirname;
const R_BIN = process.env.POLICY4US_R || (IS_WIN ? 'R.exe' : 'R');
const APP_DIR = process.env.POLICY4US_APP_DIR ||
  (app.isPackaged ? path.join(process.resourcesPath, 'shinyapp')
                  : path.join(__dirname, '..'));
const ICON_FILE = path.join(RES_BASE, 'build', IS_WIN ? 'icon.ico' : 'icon.png');
const SPLASH_FILE = path.join(__dirname, 'splash.html');
const START_TIMEOUT_MS = parseInt(process.env.POLICY4US_TIMEOUT_MS || '300000', 10);
const STATE_FILE = path.join(app.getPath('userData'), 'window-state.json');
const EMPTY_RENVIRON = path.join(app.getPath('userData'), 'policy4us-empty.Renviron');
try { fs.writeFileSync(EMPTY_RENVIRON, ''); } catch (e) {}

function rEnv() {
  const env = Object.assign({}, process.env);
  env.R_ENVIRON_USER = EMPTY_RENVIRON;
  env.POLICY4US_DESKTOP = '1';
  return env;
}

function loadState() {
  try { return JSON.parse(fs.readFileSync(STATE_FILE, 'utf8')); }
  catch (e) { return { width: 1400, height: 900 }; }
}
function saveState() {
  if (!win || win.isDestroyed()) return;
  try { fs.writeFileSync(STATE_FILE, JSON.stringify(win.getBounds())); } catch (e) {}
}

function findFreePort() {
  return new Promise((resolve, reject) => {
    const srv = net.createServer();
    srv.on('error', reject);
    srv.listen(0, '127.0.0.1', () => {
      const port = srv.address().port;
      srv.close(() => resolve(port));
    });
  });
}

function waitForServer(port, timeoutMs, exited, what) {
  const start = Date.now();
  return new Promise((resolve, reject) => {
    const tick = () => {
      if (exited && exited()) return reject(exitError(exited(), what));
      const req = http.get({ host: '127.0.0.1', port, path: '/' }, (res) => { res.destroy(); resolve(); });
      req.on('error', () => {
        if (exited && exited()) return reject(exitError(exited(), what));
        if (Date.now() - start > timeoutMs) reject(new Error('POLICY4US did not respond within ' + (timeoutMs / 1000) + 's.'));
        else setTimeout(tick, 300);
      });
    };
    tick();
  });
}

function startR(port) {
  console.log('[POLICY4US] R runtime: system (' + R_BIN + '), appDir=' + APP_DIR);
  const env = rEnv();
  const expr = 'shiny::runApp(appDir=' + JSON.stringify(APP_DIR) + ', port=' + port +
               ', host="127.0.0.1", launch.browser=FALSE)';
  rExited = null;
  logLine('[POLICY4US] launching R: ' + R_BIN + '  (appDir=' + APP_DIR + ')');
  rProc = spawn(R_BIN, ['--no-save', '--no-restore', '--no-init-file', '-s', '-e', expr], { stdio: ['ignore', 'pipe', 'pipe'], env });
  rProc.stdout.on('data', (d) => recordR('[R] ', d));
  rProc.stderr.on('data', (d) => recordR('[R] ', d));
  rProc.on('exit', (code, signal) => { rExited = { code: code, signal: signal }; logLine('[POLICY4US] R exited code=' + code + ' signal=' + signal); });
  rProc.on('error', (e) => {
    rExited = { code: null, signal: null, spawnError: e.message };
    logLine('[POLICY4US] R spawn error: ' + e.message);
  });
}

function buildMenu() {
  const isMac = process.platform === 'darwin';
  const template = [
    ...(isMac ? [{ role: 'appMenu' }] : []),
    { role: 'fileMenu' },
    { role: 'editMenu' },
    { role: 'viewMenu' },
    { role: 'windowMenu' },
    { role: 'help', submenu: [
      { label: 'POLICY4US on GitHub', click: () => shell.openExternal('https://github.com/anant9677/POLICY4US') },
      { label: 'Check for Updates', click: () => shell.openExternal('https://github.com/anant9677/POLICY4US/releases') }
    ] }
  ];
  Menu.setApplicationMenu(Menu.buildFromTemplate(template));
}

async function createWindow() {
  const s = loadState();
  win = new BrowserWindow({
    width: s.width || 1400, height: s.height || 900, x: s.x, y: s.y,
    backgroundColor: '#26333E', title: 'POLICY4US',
    icon: fs.existsSync(ICON_FILE) ? ICON_FILE : undefined,
    webPreferences: { contextIsolation: true }
  });
  win.on('close', saveState);
  win.webContents.setWindowOpenHandler(({ url }) => {
    if (/^https?:/i.test(url)) { shell.openExternal(url); return { action: 'deny' }; }
    return { action: 'allow' };
  });
  win.webContents.on('will-navigate', (e, url) => {
    if (!url.startsWith('http://127.0.0.1') && !url.startsWith('data:')) { e.preventDefault(); shell.openExternal(url); }
  });
  win.loadFile(SPLASH_FILE, { search: 'v=' + app.getVersion() });
  try {
    const port = await findFreePort();
    startR(port);
    await waitForServer(port, START_TIMEOUT_MS, () => rExited, 'POLICY4US');
    await win.loadURL('http://127.0.0.1:' + port);
    logLine('[POLICY4US] app ready on 127.0.0.1:' + port);
  } catch (e) {
    const base = (e && e.message ? e.message : String(e));
    logLine('[POLICY4US] startup FAILED: ' + base);
    const lf = logFilePath();
    const tail = rLogTail ? ('\n\n--- R output (last lines) ---\n' + rLogTail.slice(-2500)) : '';
    const buttons = lf ? ['Show log', 'Quit'] : ['OK'];
    let choice = 0;
    try {
      choice = dialog.showMessageBoxSync((win && !win.isDestroyed()) ? win : null, {
        type: 'error', title: 'POLICY4US could not start',
        buttons: buttons, defaultId: 0, cancelId: buttons.length - 1,
        message: 'POLICY4US could not start its R engine.',
        detail: base + '\n\nMake sure R is installed and all packages in packages.txt are present (run install.sh first).' +
                (lf ? ('\n\nA detailed log was saved to:\n' + lf) : '') + tail
      });
    } catch (_) {}
    if (lf && choice === 0) { try { shell.showItemInFolder(lf); } catch (_) {} }
  }
}

function killProc(p) {
  if (!p) return;
  try {
    if (IS_WIN && p.pid) {
      try { execFileSync('taskkill', ['/pid', String(p.pid), '/T', '/F'], { stdio: 'ignore' }); } catch (e) {}
    } else {
      p.kill('SIGTERM');
    }
  } catch (e) {}
}
function killR() { killProc(rProc); rProc = null; }

function main() {
  const gotLock = app.requestSingleInstanceLock();
  if (!gotLock) { app.quit(); return; }
  app.on('second-instance', () => { if (win) { if (win.isMinimized()) win.restore(); win.focus(); } });
  app.whenReady().then(() => { buildMenu(); createWindow(); });
  app.on('activate', () => { if (BrowserWindow.getAllWindows().length === 0) createWindow(); });
  app.on('window-all-closed', () => { app.quit(); });
  app.on('before-quit', killR);
  process.on('exit', killR);
}

main();
