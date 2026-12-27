// The background music of the promo film.
//
// The film has no voice, so the music carries the rhythm. It is synthesised
// here rather than shipped as a file: a 128 BPM four-on-the-floor kick,
// backbeat snare, sixteenth hats and arpeggio, a driving bass line and a
// quiet detuned pad. The samples are written directly in the browser so the
// arrangement stays deterministic and cheap to render, even for three
// minutes. A seeded generator makes every run the same music.
//
//   node music.mjs --seconds 150 --out out/promo/music.wav
//
// DEMO_MUSIC=<file> replaces the synthesis with a file of your own.

import { execFileSync } from 'node:child_process'
import { existsSync, mkdirSync, writeFileSync } from 'node:fs'
import { dirname, resolve } from 'node:path'
import { pathToFileURL } from 'node:url'

import { FFMPEG, chromiumExecutable, loadChromium } from './env.mjs'

const SAMPLE_RATE = 48000
const SEED = 20241216

const log = (message) => process.stderr.write(`[music] ${message}\n`)

// The renderer, written for the browser. It returns the rendered audio as a
// base64 WAV: the samples are far too many to hand over as a plain object.
const RENDERER = `
async function renderMusic(seconds, seed) {
  const SR = 48000
  const TAU = Math.PI * 2
  const frames = Math.ceil(SR * seconds)
  const left = new Float32Array(frames)
  const right = new Float32Array(frames)

  // A seeded generator: the same arrangement on every run.
  let state = seed >>> 0
  const noise = () => {
    state = (state + 0x6d2b79f5) >>> 0
    let t = state
    t = Math.imul(t ^ (t >>> 15), 1 | t)
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t
    return (((t ^ (t >>> 14)) >>> 0) / 4294967296) * 2 - 1
  }
  const put = (index, sample, pan) => {
    if (index < 0 || index >= frames) return
    left[index] += sample * (1 - pan)
    right[index] += sample * pan
  }

  const addKick = (index, gain) => {
    if (index >= frames) return
    const length = Math.min(frames - index, Math.floor(SR * 0.34))
    let phase = 0
    for (let i = 0; i < length; i += 1) {
      const x = i / SR
      const frequency = 46 + 130 * Math.exp(-x / 0.035)
      phase += TAU * frequency / SR
      const body = Math.sin(phase) * Math.exp(-x / 0.12)
      const click = noise() * Math.exp(-x / 0.006) * 0.25
      put(index + i, (body * 0.95 + click) * gain, 0.5)
    }
  }

  const addSnare = (index, gain, pan) => {
    if (index >= frames) return
    const length = Math.min(frames - index, Math.floor(SR * 0.22))
    let previous = 0
    for (let i = 0; i < length; i += 1) {
      const x = i / SR
      const value = noise()
      const high = value - previous * 0.85
      previous = value
      const body = Math.sin(TAU * 180 * x) * Math.exp(-x / 0.045) * 0.35
      put(index + i, (high * 0.65 + body) * Math.exp(-x / 0.055) * gain, pan)
    }
  }

  const addHat = (index, gain, pan) => {
    if (index >= frames) return
    const length = Math.min(frames - index, Math.floor(SR * 0.075))
    let previous = 0
    for (let i = 0; i < length; i += 1) {
      const value = noise()
      const high = value - previous
      previous = value
      put(index + i, high * Math.exp(-(i / SR) / 0.018) * gain, pan)
    }
  }

  const addBass = (index, frequency, gain) => {
    if (index >= frames) return
    const length = Math.min(frames - index, Math.floor(SR * 0.22))
    let phase = 0
    let low = 0
    for (let i = 0; i < length; i += 1) {
      const x = i / SR
      phase += TAU * frequency / SR
      const raw = Math.sin(phase) + 0.28 * Math.sin(phase * 2) + 0.12 * Math.sin(phase * 3)
      low += (raw - low) * 0.35
      const envelope = Math.min(1, x / 0.004) * Math.exp(-x / 0.12)
      put(index + i, low * envelope * gain, 0.5)
    }
  }

  const addPluck = (index, frequency, gain, pan) => {
    if (index >= frames) return
    const length = Math.min(frames - index, Math.floor(SR * 0.14))
    let phase = 0
    for (let i = 0; i < length; i += 1) {
      const x = i / SR
      phase += TAU * frequency / SR
      const wave = Math.sin(phase) + 0.32 * Math.sin(phase * 2) + 0.14 * Math.sin(phase * 3)
      put(index + i, wave * Math.exp(-x / 0.045) * gain, pan)
    }
  }

  const addRiser = (index, duration, gain) => {
    if (index >= frames) return
    const length = Math.min(frames - index, Math.floor(SR * duration))
    let low = 0
    for (let i = 0; i < length; i += 1) {
      const position = i / length
      low += (noise() - low) * (0.02 + 0.28 * position)
      put(index + i, low * Math.sin(Math.PI * position) * gain, 0.5)
    }
  }

  // A quiet, detuned pad keeps the techno bed from feeling bare.
  for (let i = 0; i < frames; i += 1) {
    const x = i / SR
    const envelope = Math.min(1, x / 5) * Math.min(1, (seconds - x) / 3)
    const movement = 0.75 + 0.25 * Math.sin(TAU * 0.055 * x)
    const value = (
      Math.sin(TAU * 110 * x) +
      Math.sin(TAU * 164.81 * x + 0.7) +
      Math.sin(TAU * 220 * x + 1.4)
    ) * 0.018 * envelope * movement
    put(i, value, 0.48)
  }

  const bpm = 128
  const beat = 60 / bpm
  const step = beat / 4
  const bar = beat * 4
  const bassRoot = 55
  const bassPattern = [0, 0, 7, 0, 0, 3, 7, 10, 0, 0, 7, 0, 5, 3, 0, -2]
  const arpNotes = [
    220, 261.63, 329.63, 392, 440, 392, 329.63, 261.63,
    220, 293.66, 349.23, 440, 392, 349.23, 293.66, 261.63,
  ]

  for (let b = 0; b * bar < seconds; b += 1) {
    const barStart = b * bar
    const intro = b < 2
    const breakdown = b % 16 === 8
    if (b % 8 === 7) addRiser(barStart + bar * 0.5, bar * 0.5, 0.05)

    for (let s = 0; s < 16; s += 1) {
      const time = barStart + s * step
      if (time >= seconds) break
      const index = Math.floor(time * SR)

      if (!intro || s >= 8) {
        addHat(index, s % 4 === 2 ? 0.14 : 0.075, s % 2 === 0 ? 0.42 : 0.58)
      }
      if (intro) continue

      if (!breakdown && s % 4 === 0) addKick(index, s === 0 ? 1 : 0.86)
      if (!breakdown && (s === 4 || s === 12)) addSnare(index, 0.34, s === 4 ? 0.45 : 0.55)
      if (breakdown && s === 8) addSnare(index, 0.22, 0.5)

      if (s % 2 === 0) {
        const semitone = bassPattern[(s + b * 3) % bassPattern.length]
        addBass(index, bassRoot * Math.pow(2, semitone / 12), breakdown ? 0.16 : 0.26)
      }

      const note = arpNotes[(s + b * 5) % arpNotes.length]
      const pluck = breakdown ? 0.07 : 0.1
      const pan = s % 4 === 0 ? 0.4 : 0.6
      addPluck(index, note, pluck, pan)
      addPluck(index + Math.floor(step * 3), note, pluck * 0.3, 1 - pan)
      addPluck(index + Math.floor(step * 5), note, pluck * 0.15, 0.5)
    }
  }

  const fadeIn = Math.max(1, Math.floor(SR * 2))
  const fadeOutStart = Math.max(0, frames - Math.floor(SR * 2.5))
  for (let i = 0; i < frames; i += 1) {
    const incoming = Math.min(1, i / fadeIn)
    const outgoing = Math.min(1, (frames - 1 - i) / Math.max(1, frames - fadeOutStart))
    const envelope = incoming * outgoing
    left[i] = Math.tanh(left[i] * 1.15) * envelope * 0.9
    right[i] = Math.tanh(right[i] * 1.15) * envelope * 0.9
  }

  return encodeWav(left, right, SR)
}

function encodeWav(left, right, sampleRate) {
  const frames = left.length
  const buffer = new ArrayBuffer(44 + frames * 4)
  const view = new DataView(buffer)
  const text = (offset, value) => {
    for (let i = 0; i < value.length; i += 1) view.setUint8(offset + i, value.charCodeAt(i))
  }
  text(0, 'RIFF')
  view.setUint32(4, 36 + frames * 4, true)
  text(8, 'WAVE')
  text(12, 'fmt ')
  view.setUint32(16, 16, true)
  view.setUint16(20, 1, true)
  view.setUint16(22, 2, true)
  view.setUint32(24, sampleRate, true)
  view.setUint32(28, sampleRate * 4, true)
  view.setUint16(32, 4, true)
  view.setUint16(34, 16, true)
  text(36, 'data')
  view.setUint32(40, frames * 4, true)
  let offset = 44
  for (let i = 0; i < frames; i += 1) {
    const l = Math.max(-1, Math.min(1, left[i]))
    const r = Math.max(-1, Math.min(1, right[i]))
    view.setInt16(offset, l < 0 ? l * 0x8000 : l * 0x7fff, true)
    offset += 2
    view.setInt16(offset, r < 0 ? r * 0x8000 : r * 0x7fff, true)
    offset += 2
  }
  return buffer
}

function toBase64(buffer) {
  const bytes = new Uint8Array(buffer)
  let binary = ''
  const chunk = 0x8000
  for (let i = 0; i < bytes.length; i += chunk) {
    binary += String.fromCharCode.apply(null, bytes.subarray(i, i + chunk))
  }
  return btoa(binary)
}
`

// The fallback: a simpler pulse, built out of ffmpeg filters. It keeps the
// beat moving if the browser renderer is unavailable.
function renderWithFfmpeg(seconds, out) {
  const length = Math.max(1, Math.round(seconds))
  mkdirSync(dirname(out), { recursive: true })
  execFileSync(
    FFMPEG,
    [
      '-y', '-hide_banner', '-loglevel', 'error',
      '-f', 'lavfi', '-i', `sine=frequency=55:sample_rate=${SAMPLE_RATE}:duration=${length}`,
      '-f', 'lavfi', '-i', `sine=frequency=110:sample_rate=${SAMPLE_RATE}:duration=${length}`,
      '-f', 'lavfi', '-i', `anoisesrc=sample_rate=${SAMPLE_RATE}:duration=${length}`,
      '-filter_complex',
      '[0:a]tremolo=f=2.133:d=0.7,volume=0.55[k];'
        + '[1:a]tremolo=f=8.533:d=0.45,volume=0.12[h];'
        + '[2:a]highpass=f=6000,tremolo=f=8.533:d=0.25,volume=0.08[n];'
        + '[k][h][n]amix=inputs=3,volume=1.8,'
        + `afade=t=in:st=0:d=2,afade=t=out:st=${Math.max(0, length - 3)}:d=3[a]`,
      '-map', '[a]',
      '-ac', '2',
      '-ar', String(SAMPLE_RATE),
      '-c:a', 'pcm_s16le',
      out,
    ],
    { stdio: 'inherit' },
  )
}

async function renderInBrowser(seconds, out) {
  const chromium = await loadChromium()
  const browser = await chromium.launch({
    headless: true,
    executablePath: chromiumExecutable(chromium) ?? undefined,
    args: ['--no-sandbox', '--disable-dev-shm-usage', '--no-proxy-server'],
  })
  const context = await browser.newContext()
  const page = await context.newPage()
  await page.setContent('<!doctype html><html><body></body></html>', { waitUntil: 'load' })
  await page.addScriptTag({ content: RENDERER })
  const base64 = await page.evaluate(
    ([total, seed]) => window.renderMusic(total, seed).then(toBase64),
    [seconds, SEED],
  )
  await context.close()
  await browser.close()
  mkdirSync(dirname(out), { recursive: true })
  writeFileSync(out, Buffer.from(base64, 'base64'))
}

function parseArgs(argv) {
  const options = { seconds: 150, out: 'out/promo/music.wav' }
  for (let index = 0; index < argv.length; index += 1) {
    if (argv[index] === '--seconds') {
      options.seconds = Number(argv[index + 1])
      index += 1
    } else if (argv[index] === '--out') {
      options.out = argv[index + 1]
      index += 1
    }
  }
  return options
}

// A music file of your own always wins. It is copied into the output
// directory as a wav of the right length, so the compose step always finds
// the music where it expects it.
function useFile(own, out, seconds) {
  mkdirSync(dirname(out), { recursive: true })
  execFileSync(
    FFMPEG,
    [
      '-y', '-hide_banner', '-loglevel', 'error',
      // The bed is looped and cut to the length of the film: a short piece
      // of music would otherwise leave the last seconds of the film silent.
      '-stream_loop', '-1',
      '-i', own,
      '-t', String(Math.max(1, Math.round(seconds))),
      '-ac', '2',
      '-ar', String(SAMPLE_RATE),
      '-c:a', 'pcm_s16le',
      out,
    ],
    { stdio: 'inherit' },
  )
}

async function main(overrides = {}) {
  const options = { ...parseArgs(process.argv.slice(2)), ...overrides }
  const out = resolve(options.out)

  const own = process.env.DEMO_MUSIC
  if (own && existsSync(own)) {
    log(`using the music file ${own}`)
    useFile(own, out, options.seconds)
    log(`wrote ${out} (${options.seconds.toFixed(1)}s, from ${own})`)
    return { out, seconds: options.seconds, source: 'file' }
  }

  try {
    await renderInBrowser(options.seconds, out)
    log(`wrote ${out} (${options.seconds.toFixed(1)}s, rendered in the browser)`)
    return { out, seconds: options.seconds, source: 'browser' }
  } catch (error) {
    log(`the browser renderer failed (${error?.message || error}), falling back to ffmpeg`)
    renderWithFfmpeg(options.seconds, out)
    log(`wrote ${out} (${options.seconds.toFixed(1)}s, rendered with ffmpeg)`)
    return { out, seconds: options.seconds, source: 'ffmpeg' }
  }
}

export async function renderMusic({ seconds, out }) {
  return main({ seconds, out })
}

if (process.argv[1] && pathToFileURL(resolve(process.argv[1])).href === import.meta.url) {
  main().catch((error) => {
    log(`fatal: ${error?.stack || error}`)
    process.exit(1)
  })
}
