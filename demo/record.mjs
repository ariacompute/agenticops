// Record the demo: drive the console like a person, capture the screen, and
// write down when every narration line was spoken so the audio can be laid
// over the video afterwards.
//
// The recorder reads the narration manifest produced by narrate.py. Each line
// gets the floor for its whole length: if the on-screen action finishes before
// the voice does, the run waits, so two lines never overlap and the mouth of
// the video always matches the words.
//
// The promo film has no voice. With no manifest the lines wait for nothing,
// and the pace of the film is the pace of the hands.
//
//   node record.mjs [--scenario scenario.mjs] [--pace 1]

import { copyFileSync, existsSync, mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { join, resolve } from 'node:path'
import { pathToFileURL } from 'node:url'
import { Human, STEALTH_INIT, sleep } from './human.mjs'
import { makeContext } from './driver.mjs'
import { BASE_URL, DEMO_DIR, OUT_DIR, chromiumExecutable, env, loadChromium } from './env.mjs'

const VIDEO_DIR = join(OUT_DIR, '.video')
const NARRATION = readJson(join(DEMO_DIR, 'narration.json'))
const MANIFEST = readJson(join(OUT_DIR, 'audio', 'manifest.json'))

function readJson(path) {
  try {
    return JSON.parse(readFileSync(path, 'utf8'))
  } catch {
    return {}
  }
}

function usage() {
  process.stderr.write(
    [
      'usage: node record.mjs [options]',
      '',
      '  --scenario FILE   scenario module to run (default scenario.mjs)',
      '  --pace FACTOR     how long the hand waits (default 1)',
      '  -h, --help        this text',
      '',
    ].join('\n'),
  )
}

function parseArgs(argv) {
  const options = { scenario: 'scenario.mjs', pace: 1 }
  for (let index = 0; index < argv.length; index += 1) {
    const arg = argv[index]
    if (arg === '--scenario') {
      options.scenario = argv[index + 1]
      index += 1
    } else if (arg === '--pace') {
      options.pace = Number(argv[index + 1])
      index += 1
    } else if (arg === '-h' || arg === '--help') {
      usage()
      process.exit(0)
    } else {
      process.stderr.write(`unknown option: ${arg}\n`)
      usage()
      process.exit(2)
    }
  }
  return options
}

const log = (message) => process.stderr.write(`[record] ${message}\n`)

async function main() {
  const options = parseArgs(process.argv.slice(2))
  if (!Number.isFinite(options.pace) || options.pace <= 0) {
    throw new Error(`--pace must be a positive number, got ${options.pace}`)
  }

  mkdirSync(VIDEO_DIR, { recursive: true })
  rmSync(VIDEO_DIR, { recursive: true, force: true })
  mkdirSync(VIDEO_DIR, { recursive: true })

  const scenarioPath = resolve(DEMO_DIR, options.scenario)
  const { SCENES } = await import(pathToFileURL(scenarioPath).href)

  const chromium = await loadChromium()
  const browser = await chromium.launch({
    headless: false,
    executablePath: chromiumExecutable(chromium) ?? undefined,
    args: [
      '--disable-blink-features=AutomationControlled',
      '--no-sandbox',
      '--disable-dev-shm-usage',
      '--window-size=1440,900',
      // Rasterise on the CPU. Chromium's GPU rasteriser on this host draws the
      // rounded corner of an element as a long diagonal that sweeps across the
      // whole box: the corner arcs from the left and the right cross in the
      // middle, and the recorded console is covered in crossed gray stripes.
      // One frame of the login form carried 262 border coloured pixels per
      // row where a clean one carries fewer than 20.
      '--disable-gpu-rasterization',
      // The console serves every asset from its own origin, so the browser
      // talks to it directly. The host's HTTP proxy resets the tunnel
      // mid-handshake and Chromium reports ERR_NETWORK_CHANGED, which leaves
      // the page half rendered and the console blank.
      '--no-proxy-server',
    ],
  })

  const context = await browser.newContext({
    viewport: { width: 1440, height: 900 },
    locale: 'zh-CN',
    timezoneId: 'Asia/Shanghai',
    userAgent:
      'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/139.0.0.0 Safari/537.36',
    ignoreHTTPSErrors: true,
    recordVideo: { dir: VIDEO_DIR, size: { width: 1440, height: 900 } },
  })
  await context.addInitScript(STEALTH_INIT)

  const page = await context.newPage()
  const human = new Human(page, { pace: options.pace })
  const stats = { authCalls: 0, rateLimited: 0, failures: [] }

  page.on('response', (response) => {
    const url = response.url()
    if (url.includes('/api/auth/')) stats.authCalls += 1
    if (response.status() === 429) stats.rateLimited += 1
  })

  const t0 = Date.now()
  const ctx = makeContext({
    page,
    human,
    base: BASE_URL,
    email: process.env.DEMO_EMAIL || env.DEMO_EMAIL,
    password: process.env.DEMO_PASSWORD || env.DEMO_PASSWORD,
    log,
    t0,
  })

  const timeline = {
    baseUrl: BASE_URL,
    recordedAt: new Date().toISOString(),
    t0,
    beats: [],
    stats,
  }

  for (const scene of SCENES) {
    log(`scene ${scene.id} (${scene.label})`)
    for (const beat of scene.beats) {
      const line = NARRATION[beat.key] || ''
      const duration = MANIFEST.durations?.[beat.key] || 0
      ctx.beatStart = (Date.now() - t0) / 1000
      try {
        await beat.action(ctx)
      } catch (error) {
        stats.failures.push({ key: beat.key, error: String(error?.message || error) })
        log(`beat ${beat.key} failed: ${error?.message || error}`)
      }
      const end = (Date.now() - t0) / 1000
      timeline.beats.push({
        key: beat.key,
        scene: scene.id,
        label: scene.label,
        start: Number(ctx.beatStart.toFixed(3)),
        end: Number(end.toFixed(3)),
        line,
        duration,
      })
      // Let the line finish before the next one starts. Without a manifest
      // there is no line to wait for, and the film moves at the speed of the
      // hands.
      const lineEnd = ctx.beatStart + duration
      const now = (Date.now() - t0) / 1000
      if (duration > 0 && now < lineEnd) await sleep((lineEnd - now) * 1000)
    }
  }

  const video = page.video()
  const recorded = video ? await video.path() : null
  await context.close()
  await browser.close()

  if (recorded && existsSync(recorded)) {
    const target = join(OUT_DIR, 'video.webm')
    copyFileSync(recorded, target)
    timeline.video = target
  }
  rmSync(VIDEO_DIR, { recursive: true, force: true })
  writeFileSync(join(OUT_DIR, 'timeline.json'), `${JSON.stringify(timeline, null, 2)}\n`)
  log(`done: ${timeline.beats.length} beats, ${stats.authCalls} auth calls, ${stats.rateLimited} rate limits`)
}

main().catch((error) => {
  log(`fatal: ${error?.stack || error}`)
  process.exit(1)
})
