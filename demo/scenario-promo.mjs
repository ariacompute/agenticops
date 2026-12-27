// The promo film: the same console, fewer beats, faster hands.
//
// This is a cut of the full walkthrough. The long version explains every
// page with a voice-over; this one has no voice at all, so it keeps only the
// beats that carry the idea on their own and lets the cards do the talking.
//
// The rules are the same as in scenario.mjs: nothing that changes state is
// touched. The playground still runs real tasks, because that is the page.
//
// The waits are shorter than in the walkthrough, and the recorder can scale
// them further with --pace. The pointer travel is never scaled: the arc and
// the easing are what make the recording look human.

export const SCENES = [
  {
    id: 'login',
    label: '登录',
    beats: [
      {
        key: 'login.intro',
        action: async (ctx) => {
          // The tunnel sometimes delivers a half-loaded page: the navigation
          // succeeds and the form never appears. Open the page again until
          // the field is really there, so the film does not open on an empty
          // screen.
          for (let attempt = 1; attempt <= 4; attempt += 1) {
            await ctx.open(`${ctx.base}/`)
            const rendered = await ctx.page
              .waitForSelector('input[type=email]', { timeout: 20000 })
              .then(() => true)
              .catch(() => false)
            if (rendered) break
            ctx.log(`login: the form did not render, opening the page again (${attempt})`)
          }
          await ctx.waitIdle()
          // The retries above may have shown a half-loaded page or Chromium's
          // "connection interrupted" screen. Start the shot only now, once
          // the real login form is on screen.
          ctx.markReady()
          await ctx.human.read(900)
        },
      },
      {
        key: 'login.email',
        action: async (ctx) => {
          await ctx.human.type(ctx.page.locator('input[type=email]'), ctx.email)
        },
      },
      {
        key: 'login.password',
        action: async (ctx) => {
          await ctx.human.type(ctx.page.locator('input[type=password]'), ctx.password)
        },
      },
      {
        key: 'login.submit',
        action: async (ctx) => {
          for (let attempt = 1; attempt <= 3; attempt += 1) {
            await ctx.human.click(ctx.page.locator('button[type=submit]'))
            // The login page carries ?redirect=/registry, so the URL matches
            // /registry long before the login succeeds: look at the path.
            await ctx.page
              .waitForURL((url) => !url.pathname.startsWith('/login'), { timeout: 20000 })
              .catch(() => {})
            if (!new URL(ctx.page.url()).pathname.startsWith('/login')) break
            ctx.log(`login attempt ${attempt} stayed on the login page`)
            await ctx.human.idle(1200)
            // The identity endpoints are rate limited to ten calls a minute,
            // so a retry waits for the window to turn over.
            await new Promise((resolve) => setTimeout(resolve, 20000))
          }
          // A successful login is the authenticated shell, not a particular
          // registry card: the registry can legitimately be empty.
          await ctx.page
            .waitForSelector('a.nav-item[href="/registry"]', { timeout: 15000 })
            .catch(() => {})
          await ctx.waitIdle()
          await ctx.human.idle(600)
        },
      },
    ],
  },

  {
    id: 'registry',
    label: '注册中心',
    beats: [
      {
        key: 'registry.intro',
        action: async (ctx) => {
          await ctx.nav('/registry')
          await ctx.human.read(1200)
        },
      },
      {
        key: 'registry.kinds',
        action: async (ctx) => {
          const tabs = ctx.page.locator('.toolbar .tabs button.tab')
          const count = await tabs.count()
          let seen = 0
          for (let index = 0; index < count; index += 1) {
            const tab = tabs.nth(index)
            if (!(await tab.isVisible())) continue
            await ctx.human.click(tab)
            await ctx.page.waitForTimeout(900)
            seen += 1
            if (seen >= 3) break
          }
        },
      },
      {
        key: 'registry.card',
        action: async (ctx) => {
          const card = ctx.page.locator('article.resource-card').first()
          await ctx.human.hover(card)
          await ctx.human.read(900)
          const probe = card.getByRole('button', { name: '探测', exact: true })
          if (await probe.count()) {
            await ctx.human.click(probe)
            await ctx.page.waitForTimeout(2600)
          }
        },
      },
      {
        key: 'registry.register',
        action: async (ctx) => {
          await ctx.human.click(ctx.page.getByRole('button', { name: '注册资源' }))
          await ctx.page.waitForSelector('.drawer .segmented', { timeout: 15000 })
          await ctx.human.read(1100)
        },
      },
      {
        key: 'registry.kind.model',
        action: async (ctx) => {
          await ctx.segment('大模型')
          await ctx.human.read(1000)
        },
      },
      {
        key: 'registry.kind.agent',
        action: async (ctx) => {
          await ctx.segment('智能体')
          await ctx.human.read(1000)
        },
      },
      {
        key: 'registry.cancel',
        action: async (ctx) => {
          await ctx.closeDrawer()
          await ctx.human.idle(500)
        },
      },
    ],
  },

  {
    id: 'trace',
    label: '任务追踪',
    beats: [
      {
        key: 'trace.intro',
        action: async (ctx) => {
          await ctx.nav('/trace')
          await ctx.human.read(1200)
        },
      },
      {
        key: 'trace.list',
        action: async (ctx) => {
          const task = ctx.page.locator('.task-list button.task-row').first()
          if (await task.count()) {
            await ctx.human.click(task)
            await ctx.page.waitForTimeout(1400)
          }
        },
      },
      {
        key: 'trace.timeline',
        action: async (ctx) => {
          await ctx.human.read(1400)
          await ctx.human.scroll(320)
          await ctx.human.read(1000)
        },
      },
    ],
  },

  {
    id: 'topology',
    label: '拓扑视图',
    beats: [
      {
        key: 'topology.intro',
        action: async (ctx) => {
          await ctx.nav('/topology')
          await ctx.page.waitForTimeout(2000)
          await ctx.human.read(1200)
        },
      },
      {
        key: 'topology.3d',
        action: async (ctx) => {
          const three = ctx.page.locator('.tabs[data-group="mode"] button', { hasText: '立体' })
          if (await three.count()) {
            await ctx.human.click(three)
            await ctx.page.waitForTimeout(2600)
            const canvas = ctx.page.locator('canvas.topo-canvas')
            if (await canvas.count()) {
              const box = await canvas.first().boundingBox()
              if (box) {
                await ctx.human.glideTo({ x: box.x + box.width * 0.62, y: box.y + box.height * 0.4 })
                await ctx.page.mouse.down()
                for (let step = 0; step < 12; step += 1) {
                  await ctx.page.mouse.move(
                    box.x + box.width * (0.62 - step * 0.015),
                    box.y + box.height * (0.4 + step * 0.008),
                  )
                  await ctx.page.waitForTimeout(40)
                }
                await ctx.page.mouse.up()
                await ctx.page.waitForTimeout(1200)
              }
              const reset = ctx.page.getByRole('button', { name: '重置视角' })
              if (await reset.count()) await ctx.human.click(reset)
            }
            await ctx.human.read(1100)
          }
        },
      },
      {
        key: 'topology.back2d',
        action: async (ctx) => {
          const flat = ctx.page.locator('.tabs[data-group="mode"] button', { hasText: '平面' })
          if (await flat.count()) {
            await ctx.human.click(flat)
            await ctx.page.waitForTimeout(1600)
          }
          await ctx.human.scroll(300)
          await ctx.human.read(900)
        },
      },
    ],
  },

  {
    id: 'registries',
    label: '命名空间',
    beats: [
      {
        key: 'registries.cards',
        action: async (ctx) => {
          await ctx.nav('/registries')
          const card = ctx.page.locator('.card').filter({ hasText: '免审核直接发布' }).first()
          const any = ctx.page.locator('article, .card').filter({ hasText: 'default' }).first()
          if (await card.count()) await ctx.human.hover(card)
          else if (await any.count()) await ctx.human.hover(any)
          await ctx.human.read(1100)
        },
      },
      {
        key: 'registries.new',
        action: async (ctx) => {
          await ctx.human.click(ctx.page.getByRole('button', { name: '新建命名空间' }))
          await ctx.page.waitForTimeout(1200)
          await ctx.human.read(1000)
          await ctx.closeDrawer()
        },
      },
    ],
  },

  {
    id: 'sources',
    label: '上游注册中心',
    beats: [
      {
        key: 'sources.add',
        action: async (ctx) => {
          await ctx.nav('/sources')
          await ctx.human.click(ctx.page.getByRole('button', { name: '添加注册中心' }))
          await ctx.page.waitForTimeout(1400)
          await ctx.human.read(1200)
          await ctx.closeDrawer()
        },
      },
      {
        key: 'sources.cards',
        action: async (ctx) => {
          const card = ctx.page.locator('.card').filter({ hasText: '立即同步' }).first()
          if (await card.count()) await ctx.human.hover(card)
          await ctx.human.read(1100)
        },
      },
    ],
  },

  {
    id: 'playground',
    label: '演练场',
    beats: [
      {
        key: 'playground.run',
        action: async (ctx) => {
          await ctx.nav('/playground')
          await ctx.page.waitForTimeout(1200)
          const select = ctx.page.locator('#pg-resource')
          if (await select.count()) {
            await ctx.human
              .selectOption(select, (option) => option.label.includes('大模型'))
              .catch(async () => {
                await ctx.human.selectOption(select, () => true)
              })
          }
          await ctx.human.type(ctx.page.locator('#pg-text'), '请用一句话介绍 AgentHub 的核心能力。')
          await ctx.human.click(ctx.page.locator('.card.build .drawer-actions button.btn-primary'))
          await ctx.page.waitForSelector('.card.result .result-text', { timeout: 45000 }).catch(() => {})
          await ctx.page.waitForTimeout(3200)
          await ctx.human.read(1300)
        },
      },
      {
        key: 'playground.chat.single',
        action: async (ctx) => {
          const chatTab = ctx.page.locator('.toolbar .tabs[role="tablist"] > button.tab').nth(1)
          if (await chatTab.count()) {
            await ctx.human.click(chatTab)
            await ctx.page.waitForTimeout(1000)
          }
          const chips = ctx.page.locator('.card.cast .chip-row button.chip.chip-toggle')
          if (await chips.count()) {
            await ctx.human.click(chips.first())
            await ctx.page.waitForTimeout(500)
          }
          await ctx.human.type(ctx.page.locator('.card.cast .composer textarea'), '你好，介绍一下你自己。')
          await ctx.human.click(ctx.page.locator('.card.cast .composer button.btn-primary'))
          await ctx.page
            .waitForSelector('.card.transcript .bubble', { timeout: 60000 })
            .catch(() => ctx.log('the single agent chat produced no bubble'))
          await ctx.page.waitForTimeout(4000)
          await ctx.human.read(1300)
        },
      },
    ],
  },

  {
    id: 'audit',
    label: '审计轨迹',
    beats: [
      {
        key: 'audit.intro',
        action: async (ctx) => {
          await ctx.nav('/audit')
          await ctx.human.read(1200)
        },
      },
      {
        key: 'audit.verify',
        action: async (ctx) => {
          const verify = ctx.page.getByRole('button', { name: '校验链' })
          if (await verify.count()) {
            await ctx.human.click(verify)
            await ctx.page.waitForTimeout(2600)
          }
          await ctx.human.read(1100)
        },
      },
      {
        key: 'audit.detail',
        action: async (ctx) => {
          const row = ctx.page.locator('.audit-row').first()
          if (await row.count()) {
            await ctx.human.click(row)
            await ctx.page.waitForTimeout(1600)
            await ctx.human.read(1200)
            await ctx.closeDrawer()
          }
        },
      },
    ],
  },

  {
    id: 'admin',
    label: '管理',
    beats: [
      {
        key: 'admin.roles',
        action: async (ctx) => {
          await ctx.nav('/admin')
          await ctx.page.waitForTimeout(1200)
          await ctx.adminTab('角色与权限')
          await ctx.human.read(1200)
        },
      },
      {
        key: 'admin.apikeys',
        action: async (ctx) => {
          await ctx.adminTab('API 密钥')
          await ctx.human.read(1200)
        },
      },
    ],
  },

  {
    id: 'docs',
    label: '文档',
    beats: [
      {
        key: 'docs.sections',
        action: async (ctx) => {
          await ctx.nav('/docs')
          await ctx.page.waitForTimeout(1200)
          for (const title of ['A2A 方法', 'HTTP 接口', '认证与权限']) {
            const item = ctx.page.locator('.docs-index button.index-item', { hasText: title })
            if (await item.count()) {
              await ctx.human.click(item)
              await ctx.page.waitForTimeout(1300)
            }
          }
          await ctx.human.read(1100)
        },
      },
    ],
  },
]
