// The title card that opens the demo.
//
// The card is drawn in the browser, because the typography of a title is the
// whole point of it: a warm bone page, one editorial serif headline, a
// letter-spaced eyebrow and a lot of quiet space, in the spirit of
// Anthropic's own pages. card.mjs owns the template and the frame cutting;
// this file only says what the card says.
//
//   node title.mjs                 -> out/title.mp4, out/title.json
//
// The clip is silent; compose.sh puts it in front of the recording and
// narrate.py shifts the voice-over and the subtitles by the same amount.

import { writeFileSync } from 'node:fs'
import { join } from 'node:path'

import { cardHtml, renderClip } from './card.mjs'
import { OUT_DIR, env } from './env.mjs'

const DURATION = Number(process.env.DEMO_TITLE_DURATION || env.DEMO_TITLE_DURATION || 5)
const TITLE = process.env.DEMO_TITLE || env.DEMO_TITLE || 'Every agent, one console.'
const SUBTITLE =
  process.env.DEMO_SUBTITLE ||
  env.DEMO_SUBTITLE ||
  '注册、编排、追踪、审计：一次走完智能体中枢控制台。'
const EYEBROW = process.env.DEMO_EYEBROW || env.DEMO_EYEBROW || '智能体中枢控制台 · WALKTHROUGH'
const META_LEFT = process.env.DEMO_TITLE_META || env.DEMO_TITLE_META || 'AgentHub Console'
const META_RIGHT = process.env.DEMO_TITLE_META_RIGHT || env.DEMO_TITLE_META_RIGHT || 'ariacompute'

const log = (message) => process.stderr.write(`[title] ${message}\n`)

async function main() {
  const html = cardHtml({
    eyebrow: EYEBROW,
    title: TITLE,
    subtitle: SUBTITLE,
    meta: META_LEFT,
    metaRight: META_RIGHT,
    serif: true,
  })

  const target = join(OUT_DIR, 'title.mp4')
  const clip = await renderClip(html, { out: target, duration: DURATION })

  const meta = {
    duration: Number(clip.duration.toFixed(3)),
    width: 1440,
    height: 900,
    title: TITLE,
    subtitle: SUBTITLE,
    eyebrow: EYEBROW,
    image: 'title.mp4',
  }
  writeFileSync(join(OUT_DIR, 'title.json'), `${JSON.stringify(meta, null, 2)}\n`, 'utf8')
  log(`wrote ${target} (${meta.duration}s)`)
}

main().catch((error) => {
  log(`fatal: ${error?.stack || error}`)
  process.exit(1)
})
