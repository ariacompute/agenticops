// Human-like interaction primitives for the AgentHub demo recorder.
//
// Every action here is deliberately uneven: the pointer travels on an arc
// instead of a straight line, the speed eases in and out, typing happens one
// character at a time with a pause after punctuation, and idle moments come
// with a small drift of the hand. A recorded demo that looks scripted reads as
// a recording; one that moves like a person reads as a product demo.

const DEFAULTS = {
  viewport: { width: 1440, height: 900 },
  // Deliberately one release behind current Chrome: the console never checks
  // the version, and a mismatched build is one more oddity for a bot filter.
  userAgent:
    'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/139.0.0.0 Safari/537.36',
  locale: 'zh-CN',
  timezoneId: 'Asia/Shanghai',
  // How long the hand waits. The pointer travel is never scaled: the arc,
  // the easing and the tremor are what make the recording look human, while
  // the pauses are only about pacing. A promo film wants a shorter film
  // without a machine-like hand, so it scales the pauses and nothing else.
  pace: 1,
}

export const rand = (min, max) => min + Math.random() * (max - min)
export const randInt = (min, max) => Math.floor(rand(min, max + 1))
export const pick = (list) => list[Math.floor(Math.random() * list.length)]
export const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms))

const clamp = (value, min, max) => Math.min(max, Math.max(min, value))

// Smoothstep: slow at the ends, quick in the middle, the way a hand travels.
const ease = (t) => t * t * (3 - 2 * t)

function quadBezier(p0, p1, p2, t) {
  const mt = 1 - t
  return {
    x: mt * mt * p0.x + 2 * mt * t * p1.x + t * t * p2.x,
    y: mt * mt * p0.y + 2 * mt * t * p1.y + t * t * p2.y,
  }
}

// The control point sits off the straight line between the two ends, so the
// pointer sweeps an arc instead of sliding along an axis.
function arcControl(from, to, strength = 1) {
  const dx = to.x - from.x
  const dy = to.y - from.y
  const distance = Math.hypot(dx, dy) || 1
  const nx = -dy / distance
  const ny = dx / distance
  const bend = rand(40, 150) * strength * (distance > 120 ? 1 : 0.45)
  const side = Math.random() < 0.5 ? 1 : -1
  return {
    x: (from.x + to.x) / 2 + nx * bend * side,
    y: (from.y + to.y) / 2 + ny * bend * side,
  }
}

// An element that sits below the fold cannot be clicked: the pointer would
// land outside the window. The box helper scrolls the element into view first
// and says so when the element still refuses to come on screen.
export async function resolveBox(target) {
  const locator = typeof target === 'string' ? target : target
  const handle = await locator.elementHandle({ timeout: 15000 })
  if (!handle) throw new Error('element not found for a human action')
  const box = await handle.boundingBox()
  await handle.dispose()
  if (!box) throw new Error('element has no box for a human action')
  return box
}
export class Human {
  constructor(page, options = {}) {
    this.page = page
    this.options = { ...DEFAULTS, ...options }
    // The pointer starts where a hand that just entered the window would rest.
    this.pointer = {
      x: this.options.viewport.width / 2 + rand(-120, 120),
      y: this.options.viewport.height / 2 + rand(-80, 80),
    }
  }

  // Walk the pointer to a point with an eased arc and a little tremor.
  async glideTo(point, { strength = 1, dwell = 0 } = {}) {
    const from = { ...this.pointer }
    const to = { x: point.x, y: point.y }
    const distance = Math.hypot(to.x - from.x, to.y - from.y)
    if (distance < 1.5) {
      await this.page.mouse.move(to.x, to.y)
      this.pointer = to
      if (dwell) await sleep(dwell)
      return
    }
    const control = arcControl(from, to, strength)
    const steps = clamp(Math.round(distance / 11), 8, 70)
    const stepDelay = clamp(2200 / steps, 6, 40)
    for (let i = 1; i <= steps; i += 1) {
      const t = i / steps
      const eased = ease(t)
      const point = quadBezier(from, control, to, eased)
      // A hand is never perfectly still.
      const jitter = distance > 40 ? 1.4 : 0.6
      this.page.mouse.move(point.x + rand(-jitter, jitter), point.y + rand(-jitter, jitter))
      await sleep(stepDelay * (0.6 + 0.8 * (1 - Math.abs(t - 0.5) * 2)))
    }
    this.page.mouse.move(to.x, to.y)
    this.pointer = to
    if (dwell) await sleep(dwell)
  }

  // The box of an element, on screen. Anything below the fold is scrolled
  // into view first: a click outside the window lands nowhere.
  async boxOf(target) {
    const locator = (typeof target === 'string' ? this.page.locator(target) : target).first()
    const { width, height } = this.options.viewport
    for (let attempt = 0; attempt < 3; attempt += 1) {
      await locator.scrollIntoViewIfNeeded({ timeout: 8000 }).catch(() => {})
      const handle = await locator.elementHandle({ timeout: 15000 })
      if (!handle) throw new Error('element not found for a human action')
      const box = await handle.boundingBox()
      await handle.dispose()
      if (!box) throw new Error('element has no box for a human action')
      const outside =
        box.x < 0 || box.y < 0 || box.x + box.width > width || box.y + box.height > height
      if (!outside) return box
    }
    throw new Error('element stayed outside the window')
  }

  // Move onto an element and stay there, the way a pointer rests over a
  // button before the click lands.
  async hover(target, { dwell = [120, 320] } = {}) {
    const box = await this.boxOf(target)
    await this.glideTo({
      x: box.x + box.width * rand(0.3, 0.7),
      y: box.y + box.height * rand(0.3, 0.7),
    })
    await sleep(rand(dwell[0], dwell[1]))
  }

  async click(target, { settle = [150, 400] } = {}) {
    await this.hover(target, { dwell: [80, 220] })
    await this.page.mouse.down()
    await sleep(rand(40, 120))
    await this.page.mouse.up()
    this.pointer = { ...this.pointer }
    await sleep(rand(settle[0], settle[1]))
  }

  // Click a spot relative to an element, e.g. the left half of a wide tab.
  async clickAt(target, { fx = 0.5, fy = 0.5, settle = [150, 400] } = {}) {
    const box = await this.boxOf(target)
    await this.glideTo({
      x: box.x + box.width * fx,
      y: box.y + box.height * fy,
    })
    await sleep(rand(80, 220))
    await this.page.mouse.down()
    await sleep(rand(40, 120))
    await this.page.mouse.up()
    await sleep(rand(settle[0], settle[1]))
  }

  // Type one character at a time. The delay between characters varies, and
  // punctuation buys a longer pause.
  async type(target, text, { base = [90, 180] } = {}) {
    await this.click(target)
    for (const char of text) {
      await this.page.keyboard.type(char)
      let delay = rand(base[0], base[1])
      if ('，。！？；：、'.includes(char)) delay += rand(120, 260)
      else if ('\n'.includes(char)) delay += rand(300, 700)
      else if (char === ' ') delay += rand(20, 70)
      await sleep(delay * this.options.pace)
    }
    await sleep(rand(120, 320) * this.options.pace)
  }

  // Type into the element that already has the focus.
  async typeInto(text, { base = [90, 180] } = {}) {
    for (const char of text) {
      await this.page.keyboard.type(char)
      let delay = rand(base[0], base[1])
      if ('，。！？；：、'.includes(char)) delay += rand(120, 260)
      else if (char === ' ') delay += rand(20, 70)
      await sleep(delay * this.options.pace)
    }
  }

  // A native select is driven with the keyboard, the way a person picks an
  // entry: focus the control, arrow to the wanted option, confirm.
  async selectOption(target, matcher) {
    const locator = typeof target === 'string' ? this.page.locator(target) : target
    const options = await locator.locator('option').evaluateAll((nodes) =>
      nodes.map((node) => ({ value: node.value, label: (node.textContent || '').trim() })),
    )
    if (!options.length) throw new Error('select has no options')
    const wanted = typeof matcher === 'function'
      ? options.find((option) => matcher(option))
      : options.find((option) => option.label === matcher || option.value === matcher)
    if (!wanted) throw new Error(`no option matches ${matcher}`)
    const current = await locator.evaluate((node) => node.selectedIndex)
    const index = options.findIndex((option) => option.value === wanted.value)
    const delta = index - current
    await this.click(locator)
    const key = delta >= 0 ? 'ArrowDown' : 'ArrowUp'
    for (let i = 0; i < Math.abs(delta); i += 1) {
      await this.page.keyboard.press(key)
      await sleep(rand(70, 150))
    }
    await this.page.keyboard.press('Enter')
    await sleep(rand(150, 350))
    return wanted
  }

  // Wheel scrolling in uneven slices, the way a page is actually read.
  async scroll(dy, { slices = null } = {}) {
    const count = slices ?? randInt(4, 9)
    const per = dy / count
    for (let i = 0; i < count; i += 1) {
      await this.page.mouse.wheel(0, per * rand(0.7, 1.3))
      await sleep(rand(60, 180) * this.options.pace)
    }
    await sleep(rand(150, 400) * this.options.pace)
  }

  // A pause with the hand still near the mouse: the small drift is what
  // separates a thinking person from a paused video.
  async idle(ms = null) {
    const total = (ms ?? rand(700, 2200)) * this.options.pace
    const deadline = Date.now() + total
    while (Date.now() < deadline) {
      await sleep(rand(120, 320) * this.options.pace)
      if (Math.random() < 0.5) {
        await this.page.mouse.move(
          this.pointer.x + rand(-6, 6),
          this.pointer.y + rand(-6, 6),
        )
      }
    }
  }

  // Reading a panel: the gaze drifts down in steps with pauses between them.
  async read(ms = null) {
    const total = (ms ?? rand(1200, 3000)) * this.options.pace
    const deadline = Date.now() + total
    while (Date.now() < deadline) {
      await sleep(rand(250, 600) * this.options.pace)
      await this.page.mouse.move(
        this.pointer.x + rand(-14, 14),
        this.pointer.y + rand(8, 26),
      )
    }
  }
}

// Patch the handful of properties a bot detector looks at first.
export const STEALTH_INIT = () => {
  Object.defineProperty(navigator, 'webdriver', { get: () => undefined })
  Object.defineProperty(navigator, 'languages', { get: () => ['zh-CN', 'zh', 'en'] })
  Object.defineProperty(navigator, 'plugins', { get: () => [1, 2, 3, 4, 5] })
  window.chrome = window.chrome || { runtime: {} }
  const originalQuery = window.navigator.permissions.query
  window.navigator.permissions.query = (parameters) =>
    parameters.name === 'notifications'
      ? Promise.resolve({ state: Notification.permission })
      : originalQuery(parameters)
  const originalGetUserMedia = navigator.mediaDevices?.getUserMedia?.bind(navigator.mediaDevices)
  if (originalGetUserMedia) {
    navigator.mediaDevices.getUserMedia = (constraints) =>
      constraints?.audio ? Promise.reject(new Error('not supported')) : originalGetUserMedia(constraints)
  }
}
