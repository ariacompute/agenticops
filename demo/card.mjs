// The Anthropic-style card.
//
// A card is drawn in the browser, because the typography of a title is the
// whole point of it: a warm bone page, one editorial serif headline, a
// letter-spaced eyebrow and a lot of quiet space, in the spirit of
// Anthropic's own pages.
//
// The frames are cut deterministically. Every animation is paused and its
// clock is set by hand before each screenshot, so the motion is the same on
// every run and no frame is ever captured mid-load.
//
//   cardHtml({ eyebrow, title, kicker, subtitle, meta, metaRight })
//   renderClip(html, { out, duration })      ->  silent H.264 clip
//
// The clip carries no audio. compose.sh puts the opening card in front of
// the recording, compose-promo.sh alternates the cards with the footage.

import { execFileSync } from 'node:child_process'
import { mkdirSync, rmSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { tmpdir } from 'node:os'

import { FFMPEG, chromiumExecutable, loadChromium } from './env.mjs'

export const WIDTH = 1440
export const HEIGHT = 900

// The capture rate. The clip is written at 25 fps to match the recording.
const CAPTURE_FPS = 12

// Chromium's GPU rasteriser on this host draws the rounded corner of an
// element as a long diagonal that sweeps across the whole box. Rasterise
// on the CPU and the corners stay corners. The proxy is skipped because
// the console serves every asset from its own origin and the host's proxy
// resets the tunnel mid-handshake.
const BROWSER_ARGS = [
  '--no-sandbox',
  '--disable-dev-shm-usage',
  '--no-proxy-server',
  '--disable-gpu-rasterization',
]

export const escapeHtml = (value) =>
  String(value).replace(
    /[&<>"']/g,
    (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c],
  )

// The card. The mark is a small coral burst, the kind of glyph that reads
// as a wordmark without borrowing one.
export function cardHtml(options = {}) {
  const {
    eyebrow = '',
    title = '',
    kicker = '',
    subtitle = '',
    meta = '',
    metaRight = '',
    brand = 'AgentHub',
    serif = false,
    titleSize = 84,
  } = options

  const parts = []
  if (eyebrow) {
    parts.push(`<p class="eyebrow rise d1"><span class="dot"></span>${escapeHtml(eyebrow)}</p>`)
  }
  if (title) {
    parts.push(
      `<h1 class="rise d2${serif ? ' serif' : ''}" style="font-size:${titleSize}px">${escapeHtml(title)}</h1>`,
    )
  }
  if (kicker) {
    parts.push(`<p class="kicker serif rise d3">${escapeHtml(kicker)}</p>`)
  }
  if (subtitle) {
    parts.push(`<p class="subtitle rise d4">${escapeHtml(subtitle)}</p>`)
  }

  return `<!doctype html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<style>
  :root {
    --bone: #f0eee6;
    --ink: #141413;
    --muted: #6f6e69;
    --coral: #d97757;
    --rule: rgba(20, 20, 19, 0.14);
  }
  * { box-sizing: border-box; margin: 0; padding: 0; }
  html, body { width: ${WIDTH}px; height: ${HEIGHT}px; }
  body {
    background:
      radial-gradient(980px 560px at 86% -12%, rgba(217, 119, 87, 0.18), rgba(217, 119, 87, 0) 62%),
      radial-gradient(820px 520px at 4% 108%, rgba(108, 130, 146, 0.16), rgba(108, 130, 146, 0) 60%),
      var(--bone);
    color: var(--ink);
    font-family: "Droid Sans Fallback", "Noto Sans", "DejaVu Sans", sans-serif;
    padding: 84px 112px 72px;
    display: flex;
    flex-direction: column;
    overflow: hidden;
  }
  .serif { font-family: "Nimbus Roman", "P052", "Times New Roman", serif; }
  .top { display: flex; align-items: center; gap: 12px; }
  .mark { width: 26px; height: 26px; color: var(--coral); flex: none; }
  .brand { font-size: 19px; letter-spacing: 0.14em; text-transform: uppercase; font-weight: 600; }
  .rule { height: 1px; background: var(--rule); margin: 26px 0 0; }
  .stage { flex: 1; display: flex; flex-direction: column; justify-content: center; }
  .eyebrow {
    font-size: 13px; letter-spacing: 0.26em; text-transform: uppercase;
    color: var(--muted); margin-bottom: 30px;
  }
  .eyebrow .dot {
    display: inline-block; width: 6px; height: 6px; border-radius: 50%;
    background: var(--coral); margin-right: 14px; vertical-align: middle;
  }
  h1 {
    font-size: 84px; line-height: 1.1; font-weight: 400; letter-spacing: -0.015em;
    max-width: 1020px;
  }
  .kicker {
    margin-top: 26px; font-size: 30px; line-height: 1.4; color: var(--ink);
    opacity: 0.72; max-width: 900px;
  }
  .subtitle {
    margin-top: 34px; font-size: 21px; line-height: 1.75; color: var(--muted);
    max-width: 760px;
  }
  .foot { display: flex; justify-content: space-between; align-items: flex-end; }
  .meta { font-size: 13px; letter-spacing: 0.2em; text-transform: uppercase; color: var(--muted); }
  .rule.bottom { margin: 22px 0 0; }
  @keyframes rise {
    from { opacity: 0; transform: translateY(16px); }
    to { opacity: 1; transform: none; }
  }
  @keyframes fade { from { opacity: 0; } to { opacity: 1; } }
  .rise { animation: rise 0.9s cubic-bezier(0.22, 0.61, 0.36, 1) both; }
  .fade { animation: fade 1.1s ease both; }
  .d0 { animation-delay: 0.05s; }
  .d1 { animation-delay: 0.22s; }
  .d2 { animation-delay: 0.38s; }
  .d3 { animation-delay: 0.55s; }
  .d4 { animation-delay: 0.70s; }
  .d5 { animation-delay: 0.85s; }
</style>
</head>
<body>
  <div class="top rise d0">
    <svg class="mark" viewBox="0 0 24 24" aria-hidden="true">
      <g fill="currentColor">
        <rect x="10.6" y="0" width="2.8" height="24" rx="1.4"></rect>
        <rect x="0" y="10.6" width="24" height="2.8" rx="1.4"></rect>
        <rect x="10.6" y="0" width="2.8" height="24" rx="1.4" transform="rotate(45 12 12)"></rect>
        <rect x="10.6" y="0" width="2.8" height="24" rx="1.4" transform="rotate(-45 12 12)"></rect>
      </g>
    </svg>
    <span class="brand">${escapeHtml(brand)}</span>
  </div>
  <div class="rule rise d0"></div>

  <div class="stage">
    ${parts.join('\n    ')}
  </div>

  <div class="rule bottom rise d5"></div>
  <div class="foot rise d5">
    <span class="meta">${escapeHtml(meta)}</span>
    <span class="meta">${escapeHtml(metaRight)}</span>
  </div>
</body>
</html>`
}

// Render a card to a silent clip. The animation clock is set by hand for
// every frame, so two runs of the same card are byte for byte the same.
export async function renderClip(html, { out, duration, fps = CAPTURE_FPS }) {
  const chromium = await loadChromium()
  const browser = await chromium.launch({
    headless: true,
    executablePath: chromiumExecutable(chromium) ?? undefined,
    args: BROWSER_ARGS,
  })
  const context = await browser.newContext({
    viewport: { width: WIDTH, height: HEIGHT },
    deviceScaleFactor: 1,
    locale: 'zh-CN',
  })
  const page = await context.newPage()
  await page.setContent(html, { waitUntil: 'load' })
  await page.evaluate(() => document.fonts.ready)
  await page.waitForTimeout(300)

  const framesDir = join(
    tmpdir(),
    `agenthub-card-${Date.now()}-${Math.random().toString(36).slice(2, 8)}`,
  )
  mkdirSync(framesDir, { recursive: true })

  const count = Math.max(1, Math.round(duration * fps))
  for (let index = 0; index < count; index += 1) {
    const seconds = index / fps
    await page.evaluate((t) => {
      for (const animation of document.getAnimations()) {
        animation.pause()
        animation.currentTime = t * 1000
      }
    }, seconds)
    await page.screenshot({
      path: join(framesDir, `frame-${String(index).padStart(4, '0')}.png`),
    })
  }
  await context.close()
  await browser.close()

  mkdirSync(dirname(out), { recursive: true })
  execFileSync(
    FFMPEG,
    [
      '-y', '-hide_banner', '-loglevel', 'error',
      '-framerate', String(fps),
      '-i', join(framesDir, 'frame-%04d.png'),
      '-vf', `scale=${WIDTH}:${HEIGHT},fps=25,format=yuv420p`,
      '-c:v', 'libx264', '-preset', 'medium', '-crf', '20',
      '-movflags', '+faststart',
      out,
    ],
    { stdio: 'inherit' },
  )
  rmSync(framesDir, { recursive: true, force: true })
  return { out, duration: count / fps }
}
