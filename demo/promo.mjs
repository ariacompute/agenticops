// The promo film: the cards, the music and the plan that ties them to the
// recording.
//
// The film is a list of items: a card, then the footage of one page, then
// the next card, and so on. The cards are rendered here with card.mjs, the
// music is rendered with music.mjs, and the plan -- which card belongs to
// which piece of footage and how long the whole thing is -- is written to
// out/promo.json for compose-promo.sh to build.
//
//   node promo.mjs                  -> out/promo/cards/*, out/promo/music.wav,
//                                       out/promo/promo.json
//
// The recording has to exist: the footage of every page is cut out of it
// according to the timeline the recorder wrote.

import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'

import { cardHtml, renderClip } from './card.mjs'
import { DEMO_DIR, OUT_DIR } from './env.mjs'
import { renderMusic } from './music.mjs'

const log = (message) => process.stderr.write(`[promo] ${message}\n`)

const readJson = (path) => JSON.parse(readFileSync(path, 'utf8'))

function srtTime(seconds) {
  const total = Math.max(0, Math.round(seconds * 1000))
  const hours = Math.floor(total / 3600000)
  const minutes = Math.floor((total % 3600000) / 60000)
  const secs = Math.floor((total % 60000) / 1000)
  const millis = total % 1000
  return `${String(hours).padStart(2, '0')}:${String(minutes).padStart(2, '0')}:${String(secs).padStart(2, '0')},${String(millis).padStart(3, '0')}`
}

// The footage of one page: from the moment its first beat starts to the
// moment its last beat ends.
function sceneSpans(timeline) {
  const spans = new Map()
  for (const beat of timeline.beats || []) {
    const span = spans.get(beat.scene)
    if (!span) {
      spans.set(beat.scene, { scene: beat.scene, label: beat.label, start: beat.start, end: beat.end })
      continue
    }
    span.start = Math.min(span.start, beat.start)
    span.end = Math.max(span.end, beat.end)
  }
  return [...spans.values()]
}

async function renderCard(target, options, seconds) {
  const html = cardHtml(options)
  const clip = await renderClip(html, { out: target, duration: seconds })
  return clip
}

async function main() {
  const script = readJson(join(DEMO_DIR, 'promo.json'))
  const timelinePath = join(OUT_DIR, 'timeline.json')
  if (!existsSync(timelinePath)) {
    throw new Error(`${timelinePath} is missing; run record.mjs first`)
  }
  const timeline = readJson(timelinePath)
  if (!timeline.video) {
    log('the recording has no video file; the footage of the pages is empty')
  }

  const cardsDir = join(OUT_DIR, 'cards')
  mkdirSync(cardsDir, { recursive: true })

  const sections = new Map((script.sections || []).map((section) => [section.scene, section]))
  const spans = sceneSpans(timeline)

  const items = []
  const subtitleCues = []
  let total = 0

  // The opening card.
  const titleCard = join(cardsDir, '00-title.mp4')
  const titleClip = await renderCard(
    titleCard,
    {
      eyebrow: script.title.eyebrow,
      title: script.title.title,
      subtitle: script.title.subtitle,
      meta: script.title.meta,
      metaRight: script.title.metaRight,
      serif: true,
    },
    script.title.seconds,
  )
  items.push({ type: 'card', file: 'cards/00-title.mp4', seconds: titleClip.duration, label: '片头' })
  total += titleClip.duration

  // Every page of the recording: a card first when the script has one, then
  // the footage.
  let index = 0
  for (const span of spans) {
    const section = sections.get(span.scene)
    if (section) {
      index += 1
      const name = String(index).padStart(2, '0')
      const cardFile = join(cardsDir, `${name}-${span.scene}.mp4`)
      const clip = await renderCard(
        cardFile,
        {
          eyebrow: section.eyebrow,
          title: section.title,
          kicker: section.kicker,
          subtitle: section.subtitle,
          meta: script.title.meta,
          metaRight: script.title.metaRight,
          titleSize: 92,
        },
        section.seconds,
      )
      items.push({
        type: 'card',
        file: `cards/${name}-${span.scene}.mp4`,
        seconds: clip.duration,
        label: section.title,
      })
      total += clip.duration
    }

    // The footage. A page that takes too long is cut: the model calls of the
    // playground decide how long the film is otherwise.
    let end = span.end
    const cap = section?.maxSeconds || script.clipCaps?.[span.scene]
    if (cap) end = Math.min(end, span.start + cap)
    if (end <= span.start) continue
    const cueStart = total
    items.push({
      type: 'clip',
      scene: span.scene,
      label: span.label,
      start: Number(span.start.toFixed(3)),
      end: Number(end.toFixed(3)),
      seconds: Number((end - span.start).toFixed(3)),
    })
    total += end - span.start
    subtitleCues.push({
      start: cueStart,
      end: total,
      text: section?.subtitle || script.captions?.[span.scene] || span.label,
    })
  }

  // The closing card.
  const outroFile = join(cardsDir, '99-outro.mp4')
  const outroClip = await renderCard(
    outroFile,
    {
      eyebrow: script.outro.eyebrow,
      title: script.outro.title,
      subtitle: script.outro.subtitle,
      meta: script.outro.meta,
      metaRight: script.outro.metaRight,
      titleSize: 92,
    },
    script.outro.seconds,
  )
  items.push({ type: 'card', file: 'cards/99-outro.mp4', seconds: outroClip.duration, label: '结尾' })
  total += outroClip.duration

  // The cards already carry their own copy, so captions belong to the
  // footage: one cue per page, timed to the assembled film rather than to
  // the raw recording.
  const subtitleFile = join(OUT_DIR, 'agenthub-promo.srt')
  const srt = subtitleCues
    .map(
      (cue, index) =>
        `${index + 1}\n${srtTime(cue.start)} --> ${srtTime(cue.end)}\n${cue.text}\n`,
    )
    .join('\n')
  writeFileSync(subtitleFile, srt, 'utf8')

  // The music is as long as the film.
  const music = await renderMusic({
    seconds: Number(total.toFixed(3)),
    out: join(OUT_DIR, 'music.wav'),
  })

  const plan = {
    baseUrl: timeline.baseUrl,
    generatedAt: new Date().toISOString(),
    duration: Number(total.toFixed(3)),
    width: 1440,
    height: 900,
    fps: 25,
    music: music.out === join(OUT_DIR, 'music.wav') ? 'music.wav' : music.out,
    subtitles: 'agenthub-promo.srt',
    items,
  }
  writeFileSync(join(OUT_DIR, 'promo.json'), `${JSON.stringify(plan, null, 2)}\n`, 'utf8')

  // The same plan as a table, because the compose step is a shell script
  // and reading a tab separated file needs no parser.
  const rows = [
    `#duration\t${plan.duration.toFixed(3)}`,
    `#subtitle\t${plan.subtitles}`,
  ]
  for (const item of items) {
    if (item.type === 'card') {
      rows.push(`card\t${item.file}\t0.000\t${item.seconds.toFixed(3)}`)
    } else {
      rows.push(`clip\t-\t${item.start.toFixed(3)}\t${item.end.toFixed(3)}`)
    }
  }
  writeFileSync(join(OUT_DIR, 'plan.tsv'), `${rows.join('\n')}\n`, 'utf8')

  log(`subtitles: ${subtitleCues.length} cues -> out/${plan.subtitles}`)
  log(`plan: ${items.length} items, ${total.toFixed(1)}s`)
  for (const item of items) {
    if (item.type === 'card') log(`  card  ${item.label.padEnd(10)} ${item.seconds.toFixed(1)}s`)
    else log(`  clip  ${item.label.padEnd(10)} ${item.seconds.toFixed(1)}s  (${item.start}s .. ${item.end}s)`)
  }
  if (total < 120 || total > 180) {
    log(`warning: the film is ${(total / 60).toFixed(2)} minutes, the target is two to three`)
  }
}

main().catch((error) => {
  log(`fatal: ${error?.stack || error}`)
  process.exit(1)
})
