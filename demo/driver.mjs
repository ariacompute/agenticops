// The console driver: the handful of page operations the scenarios need.
//
// Every scenario speaks to the console through this object, so the full
// walkthrough and the short promo film drive the page in exactly the same
// way: the same navigation, the same drawer handling, the same refusal to
// touch anything that would change state.

import { sleep } from './human.mjs'

export function makeContext({ page, human, base, email, password, log, t0 = Date.now() }) {
  const ctx = {
    page,
    human,
    base,
    email,
    password,
    state: {},
    log,
    // The recorder uses this as the start of the current beat. A scenario can
    // move it forward once the real page is ready, so retries and network
    // error screens never enter the edited film.
    beatStart: (Date.now() - t0) / 1000,

    markReady() {
      ctx.beatStart = (Date.now() - t0) / 1000
    },

    async waitIdle() {
      await page.waitForLoadState('networkidle', { timeout: 15000 }).catch(() => {})
    },

    // The console sits behind a tunnel, and the tunnel occasionally drops a
    // connection mid navigation. A retry keeps that out of the recording.
    async open(url) {
      for (let attempt = 1; attempt <= 4; attempt += 1) {
        try {
          await page.goto(url, { waitUntil: 'domcontentloaded', timeout: 60000 })
          return true
        } catch (error) {
          log(`open ${url} failed (${error?.message?.split('\n')[0]}), retrying`)
          await sleep(3000)
        }
      }
      throw new Error(`could not open ${url}`)
    },

    // Click a sidebar entry. The console is a single page app, so this is a
    // client-side route change: no reload, and no extra call to /api/auth/me.
    async nav(href) {
      await ctx.clearOverlays()
      const link = page.locator(`a.nav-item[href="${href}"]`)
      if (!(await link.count()) || !(await link.first().isVisible())) {
        log(`nav: ${href} is not available for this session, skipping`)
        return false
      }
      await human.click(link.first())
      await page
        .waitForURL((url) => url.pathname.startsWith(href), { timeout: 15000 })
        .catch(() => {})
      await ctx.waitIdle()
      await sleep(700)
      return true
    },

    // Close whatever the console is showing over the page. The registration
    // drawer asks what to do with the edits before it closes, and that
    // question has to be answered or it blocks everything that follows.
    async clearOverlays() {
      for (let attempt = 0; attempt < 4; attempt += 1) {
        const overlay = page.locator('.drawer-backdrop')
        if (!(await overlay.count())) return
        const discard = page.getByRole('button', { name: '不保存', exact: true })
        if (await discard.count() && (await discard.first().isVisible())) {
          await human.click(discard.first())
          await page.waitForTimeout(700)
          continue
        }
        const cancel = page
          .locator('.drawer-backdrop .card.drawer')
          .getByRole('button', { name: '取消', exact: true })
        if (await cancel.count() && (await cancel.first().isVisible())) {
          await human.click(cancel.first())
          await page.waitForTimeout(800)
          continue
        }
        const close = page.locator('.drawer-backdrop .card.drawer button', { hasText: '✕' })
        if (await close.count() && (await close.first().isVisible())) {
          await human.click(close.first())
          await page.waitForTimeout(600)
          continue
        }
        await page.keyboard.press('Escape')
        await page.waitForTimeout(600)
      }
      log('clearOverlays: an overlay is still on screen')
    },

    // Close the side drawer without saving anything.
    async closeDrawer() {
      await ctx.clearOverlays()
    },

    // Pick one of the resource kinds in the registration drawer.
    async segment(label) {
      const groups = page.locator('.drawer .segmented')
      const groupCount = await groups.count()
      for (let group = 0; group < groupCount; group += 1) {
        const buttons = groups.nth(group).locator('button.segment')
        const buttonCount = await buttons.count()
        for (let index = 0; index < buttonCount; index += 1) {
          const button = buttons.nth(index)
          const text = ((await button.textContent()) || '').trim()
          if (text === label) {
            await human.click(button)
            await page.waitForTimeout(900)
            return true
          }
        }
      }
      log(`segment: ${label} was not found in the drawer`)
      return false
    },

    async adminTab(label) {
      const tabs = page.locator('.tabs[role="tablist"] button[role="tab"]')
      const count = await tabs.count()
      for (let index = 0; index < count; index += 1) {
        const tab = tabs.nth(index)
        const text = ((await tab.textContent()) || '').trim()
        if (text === label) {
          await human.click(tab)
          await page.waitForTimeout(900)
          return true
        }
      }
      log(`admin: the ${label} tab is not available for this session`)
      return false
    },
  }

  return ctx
}
