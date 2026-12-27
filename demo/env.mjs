// The paths and the resolved environment every script in this directory
// needs. bootstrap.sh writes .demo-env; this reads it.
//
// The .demo-env file is plain KEY="value" lines. It is parsed, never
// sourced, so a stray backtick in a password cannot turn into a command.

import { existsSync, readdirSync, readFileSync } from 'node:fs'
import { homedir } from 'node:os'
import { join, resolve } from 'node:path'
import { pathToFileURL } from 'node:url'

export const DEMO_DIR = resolve(import.meta.dirname)

export function loadEnv(path) {
  const values = {}
  if (!existsSync(path)) return values
  for (const line of readFileSync(path, 'utf8').split('\n')) {
    const match = line.match(/^([A-Z0-9_]+)="(.*)"$/)
    if (match) values[match[1]] = match[2]
  }
  return values
}

export const env = loadEnv(join(DEMO_DIR, '.demo-env'))

export const OUT_DIR = resolve(
  process.env.DEMO_OUT || env.DEMO_OUT || join(DEMO_DIR, 'out'),
)
export const FFMPEG = process.env.DEMO_FFMPEG || env.DEMO_FFMPEG || 'ffmpeg'
export const BASE_URL = (
  process.env.DEMO_BASE_URL ||
  env.DEMO_BASE_URL ||
  'https://agenthubtest.ariacompute.com'
).replace(/\/$/, '')

// Playwright is installed by bootstrap.sh, usually next to the e2e checkout
// of the agenthub repository. It is imported by path because the version
// there is pinned to a Chromium build that is already on the machine.
export async function loadChromium() {
  const dir = env.DEMO_PLAYWRIGHT_DIR
  if (!dir) {
    throw new Error('DEMO_PLAYWRIGHT_DIR is missing; run demo/bootstrap.sh first')
  }
  const { chromium } = await import(pathToFileURL(join(dir, 'index.mjs')).href)
  return chromium
}

// The browser build Playwright is pinned to sometimes goes missing: the
// machine keeps a newer build that Playwright does not know about, and the
// pinned one is not downloaded again. Any recent Chromium drives this
// console fine, so the newest build on the machine is used instead of
// refusing to run.
//
// Returns null when Playwright's own resolution is fine.
export function chromiumExecutable(chromium) {
  const pinned = chromium.executablePath()
  if (existsSync(pinned)) return null

  const cache =
    process.env.PLAYWRIGHT_BROWSERS_PATH || join(homedir(), '.cache', 'ms-playwright')
  const candidates = []
  let entries = []
  try {
    entries = readdirSync(cache)
  } catch {
    entries = []
  }
  for (const entry of entries) {
    const revision = Number(entry.match(/(\d+)$/)?.[1] || 0)
    for (const relative of ['chrome-linux64/chrome', 'chrome-linux/chrome']) {
      const candidate = join(cache, entry, relative)
      if (existsSync(candidate)) candidates.push({ candidate, revision })
    }
  }
  candidates.sort((a, b) => b.revision - a.revision)
  return candidates.length ? candidates[0].candidate : null
}
