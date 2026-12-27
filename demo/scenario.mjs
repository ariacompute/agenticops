// The demo script: one scene per sidebar entry, in the order the sidebar
// renders them (Sidebar.vue:38-73).
//
// Every beat is a pair of a narration key and an action. The runner speaks the
// line that belongs to the key and performs the action at the same moment, so
// the voice and the pointer stay together. The words themselves live in
// narration.json, which keeps the script editable without touching code.
//
// Nothing here changes state that matters: no delete, no deprecate, no
// approval, no key creation. The playground does run real tasks, because that
// is the point of the page, and they are the ones the audit trail shows.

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
          // the field is really there, so the recording does not open on an
          // empty screen.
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
          await ctx.human.idle(900)
          await ctx.human.read(1400)
        },
      },
      {
        key: 'login.form',
        action: async (ctx) => {
          await ctx.human.hover(ctx.page.locator('form'))
          await ctx.human.read(1200)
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
            const complaint = (await ctx.page.evaluate(() => document.body.innerText || ''))
              .split('\n')
              .filter((line) => line.includes('频繁') || line.includes('错误'))
              .join(' ')
            ctx.log(`login attempt ${attempt} stayed on the login page ${complaint}`)
            await ctx.human.idle(1500)
            // The identity endpoints are rate limited to ten calls a minute,
            // so a retry waits for the window to turn over.
            await new Promise((resolve) => setTimeout(resolve, 20000))
          }
          await ctx.page.waitForSelector('article.resource-card', { timeout: 30000 }).catch(() => {})
          await ctx.waitIdle()
          await ctx.human.idle(800)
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
          await ctx.human.read(1600)
        },
      },
      {
        key: 'registry.kinds',
        action: async (ctx) => {
          const tabs = ctx.page.locator('.toolbar .tabs button.tab')
          const count = await tabs.count()
          for (let index = 0; index < count; index += 1) {
            const tab = tabs.nth(index)
            if (!(await tab.isVisible())) continue
            await ctx.human.click(tab)
            await ctx.page.waitForTimeout(rand(700, 1400))
          }
          const all = tabs.first()
          if (await all.isVisible()) {
            await ctx.human.click(all)
            await ctx.page.waitForTimeout(800)
          }
        },
      },
      {
        key: 'registry.filters',
        action: async (ctx) => {
          const namespace = ctx.page.locator('select[aria-label="命名空间"]')
          if (await namespace.count()) {
            await ctx.human.selectOption(namespace, (option) => option.label !== '命名空间: 全部')
            await ctx.page.waitForTimeout(1100)
            await ctx.human.selectOption(namespace, '命名空间: 全部')
            await ctx.page.waitForTimeout(1100)
          }
          const status = ctx.page.locator('select[aria-label="审批状态"]')
          if (await status.count()) {
            await ctx.human.selectOption(status, '已批准')
            await ctx.page.waitForTimeout(1100)
            await ctx.human.selectOption(status, '审批状态: 全部')
            await ctx.page.waitForTimeout(1100)
          }
          const search = ctx.page.locator('input[type=search]')
          if (await search.count()) {
            await ctx.human.type(search, 'agent')
            await ctx.page.waitForTimeout(1100)
            await ctx.human.click(search)
            await ctx.page.keyboard.press('Control+a')
            await ctx.page.keyboard.press('Backspace')
            await ctx.page.waitForTimeout(1100)
          }
        },
      },
      {
        key: 'registry.card',
        action: async (ctx) => {
          const card = ctx.page.locator('article.resource-card').first()
          await ctx.human.hover(card)
          await ctx.human.read(1200)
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
          await ctx.human.read(1500)
        },
      },
      {
        key: 'registry.kind.model',
        action: async (ctx) => {
          await ctx.segment('大模型')
          await ctx.human.read(1600)
        },
      },
      {
        key: 'registry.kind.agent',
        action: async (ctx) => {
          await ctx.segment('智能体')
          await ctx.human.read(1600)
        },
      },
      {
        key: 'registry.kind.mcp',
        action: async (ctx) => {
          await ctx.segment('MCP 服务')
          await ctx.human.read(1600)
        },
      },
      {
        key: 'registry.kind.skill',
        action: async (ctx) => {
          await ctx.segment('技能手册')
          await ctx.human.read(1500)
        },
      },
      {
        key: 'registry.kind.cli',
        action: async (ctx) => {
          await ctx.segment('命令行')
          await ctx.human.read(1500)
        },
      },
      {
        key: 'registry.kind.custom',
        action: async (ctx) => {
          await ctx.segment('自定义')
          await ctx.human.read(1400)
        },
      },
      {
        key: 'registry.cancel',
        action: async (ctx) => {
          await ctx.closeDrawer()
          await ctx.human.idle(600)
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
          await ctx.human.read(1600)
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
          await ctx.human.read(1800)
          await ctx.human.scroll(320)
          await ctx.human.read(1400)
        },
      },
      {
        key: 'trace.artifacts',
        action: async (ctx) => {
          await ctx.human.scroll(420)
          await ctx.human.read(1500)
          await ctx.human.scroll(-900)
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
          await ctx.human.read(1600)
        },
      },
      {
        key: 'topology.2d',
        action: async (ctx) => {
          const node = ctx.page.locator('.topo-stage svg [aria-label]').first()
          if (await node.count()) await ctx.human.hover(node)
          await ctx.human.read(1500)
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
            await ctx.human.read(1500)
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
          await ctx.human.scroll(320)
          await ctx.human.read(1200)
        },
      },
    ],
  },

  {
    id: 'registries',
    label: '命名空间',
    beats: [
      {
        key: 'registries.intro',
        action: async (ctx) => {
          await ctx.nav('/registries')
          await ctx.human.read(1600)
        },
      },
      {
        key: 'registries.cards',
        action: async (ctx) => {
          const card = ctx.page.locator('.card').filter({ hasText: '免审核直接发布' }).first()
          const any = ctx.page.locator('article, .card').filter({ hasText: 'default' }).first()
          if (await card.count()) await ctx.human.hover(card)
          else if (await any.count()) await ctx.human.hover(any)
          await ctx.human.read(1500)
        },
      },
      {
        key: 'registries.queue',
        action: async (ctx) => {
          await ctx.human.scroll(400)
          await ctx.human.read(1500)
          await ctx.human.scroll(240)
          await ctx.human.read(1200)
        },
      },
      {
        key: 'registries.new',
        action: async (ctx) => {
          await ctx.human.click(ctx.page.getByRole('button', { name: '新建命名空间' }))
          await ctx.page.waitForTimeout(1200)
          await ctx.human.read(1500)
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
        key: 'sources.intro',
        action: async (ctx) => {
          await ctx.nav('/sources')
          await ctx.human.read(1600)
        },
      },
      {
        key: 'sources.add',
        action: async (ctx) => {
          await ctx.human.click(ctx.page.getByRole('button', { name: '添加注册中心' }))
          await ctx.page.waitForTimeout(1400)
          await ctx.human.read(1800)
          await ctx.human.scroll(260)
          await ctx.human.read(1200)
          await ctx.closeDrawer()
        },
      },
      {
        key: 'sources.cards',
        action: async (ctx) => {
          const card = ctx.page.locator('.card').filter({ hasText: '立即同步' }).first()
          if (await card.count()) await ctx.human.hover(card)
          await ctx.human.read(1500)
        },
      },
    ],
  },

  {
    id: 'playground',
    label: '演练场',
    beats: [
      {
        key: 'playground.intro',
        action: async (ctx) => {
          await ctx.nav('/playground')
          await ctx.page.waitForTimeout(1500)
          await ctx.human.read(1600)
        },
      },
      {
        key: 'playground.single',
        action: async (ctx) => {
          const single = ctx.page.locator('.toolbar .tabs[role="tablist"] > button.tab').first()
          if (await single.count()) await ctx.human.click(single)
          await ctx.page.waitForTimeout(600)
          await ctx.human.read(1200)
        },
      },
      {
        key: 'playground.resource',
        action: async (ctx) => {
          const select = ctx.page.locator('#pg-resource')
          if (await select.count()) {
            await ctx.human.selectOption(select, (option) => option.label.includes('大模型'))
              .catch(async () => {
                await ctx.human.selectOption(select, () => true)
              })
          }
          await ctx.human.read(1200)
        },
      },
      {
        key: 'playground.prompt',
        action: async (ctx) => {
          await ctx.human.type(ctx.page.locator('#pg-text'), '请用一句话介绍 AgentHub 的核心能力。')
        },
      },
      {
        key: 'playground.run',
        action: async (ctx) => {
          await ctx.human.click(ctx.page.locator('.card.build .drawer-actions button.btn-primary'))
          await ctx.page.waitForSelector('.card.result .result-text', { timeout: 45000 }).catch(() => {})
          await ctx.page.waitForTimeout(3200)
          await ctx.human.read(1800)
        },
      },
      {
        key: 'playground.chat',
        action: async (ctx) => {
          const chatTab = ctx.page.locator('.toolbar .tabs[role="tablist"] > button.tab').nth(1)
          if (await chatTab.count()) {
            await ctx.human.click(chatTab)
            await ctx.page.waitForTimeout(1000)
          }
          await ctx.human.read(1300)
        },
      },
      {
        key: 'playground.chat.single',
        action: async (ctx) => {
          const chips = ctx.page.locator('.card.cast .chip-row button.chip.chip-toggle')
          const total = await chips.count()
          if (!total) return
          await ctx.human.click(chips.first())
          await ctx.page.waitForTimeout(500)
          await ctx.human.type(ctx.page.locator('.card.cast .composer textarea'), '你好，介绍一下你自己。')
          await ctx.human.click(ctx.page.locator('.card.cast .composer button.btn-primary'))
          await ctx.page
            .waitForSelector('.card.transcript .bubble', { timeout: 60000 })
            .catch(() => ctx.log('the single agent chat produced no bubble'))
          await ctx.page.waitForTimeout(5000)
          await ctx.human.read(1800)
          ctx.state.chatChips = total
        },
      },
      {
        key: 'playground.chat.multi',
        action: async (ctx) => {
          const chips = ctx.page.locator('.card.cast .chip-row button.chip.chip-toggle')
          const total = await chips.count()
          if (total < 2) {
            ctx.state.chatMulti = false
            await ctx.human.idle(800)
            return
          }
          ctx.state.chatMulti = true
          // The second participant is a model: the remote A2A agent registered
          // in this instance cannot be reached from the container, while the
          // model answers every time.
          const labels = await chips.allTextContents()
          const modelIndex = labels.findIndex((label) => label.includes('大模型'))
          const second = modelIndex >= 0 ? modelIndex : 1
          await ctx.human.click(chips.nth(second))
          await ctx.page.waitForTimeout(500)
          const relay = ctx.page.locator('.card.cast .tabs button.tab', { hasText: '依次接力' })
          if (await relay.count()) {
            await ctx.human.click(relay)
            await ctx.page.waitForTimeout(600)
          }
          await ctx.human.read(1200)
          await ctx.human.type(ctx.page.locator('.card.cast .composer textarea'), '接着刚才的回答，说说你们能怎么配合。')
          await ctx.human.click(ctx.page.locator('.card.cast .composer button.btn-primary'))
          await ctx.page
            .waitForFunction(
              () => document.querySelectorAll('.card.transcript .bubble').length >= 2,
              undefined,
              { timeout: 90000 },
            )
            .catch(() => ctx.log('the group chat produced fewer than two bubbles'))
          await ctx.page.waitForTimeout(5000)
          await ctx.human.read(1800)
        },
      },
      {
        key: 'playground.chat.rounds',
        action: async (ctx) => {
          const group = ctx.page.locator('.card.cast .tabs button.tab', { hasText: '多轮群聊' })
          if (await group.count()) {
            await ctx.human.click(group)
            await ctx.page.waitForTimeout(700)
          }
          const policy = ctx.page.locator('.card.cast .tabs button.tab', { hasText: '每轮开始前先问我' })
          if (await policy.count()) {
            await ctx.human.click(policy)
            await ctx.page.waitForTimeout(700)
          }
          await ctx.human.read(1500)
        },
      },
      {
        key: 'playground.trace',
        action: async (ctx) => {
          const trace = ctx.page.getByRole('button', { name: '在任务追踪中打开' }).last()
          if (await trace.count()) {
            await ctx.human.click(trace)
            await ctx.page.waitForTimeout(2500)
            await ctx.human.read(1800)
          }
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
          await ctx.human.read(1600)
        },
      },
      {
        key: 'audit.filters',
        action: async (ctx) => {
          const range = ctx.page.locator('.audit-filters button', { hasText: '1 小时' })
          if (await range.count()) {
            await ctx.human.click(range)
            await ctx.page.waitForTimeout(1400)
          }
          const all = ctx.page.locator('.audit-filters button', { hasText: '24 小时' })
          if (await all.count()) {
            await ctx.human.click(all)
            await ctx.page.waitForTimeout(1400)
          }
          await ctx.human.read(1400)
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
          await ctx.human.read(1600)
        },
      },
      {
        key: 'audit.detail',
        action: async (ctx) => {
          const row = ctx.page.locator('.audit-row').first()
          if (await row.count()) {
            await ctx.human.click(row)
            await ctx.page.waitForTimeout(1600)
            await ctx.human.read(1800)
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
        key: 'admin.intro',
        action: async (ctx) => {
          await ctx.nav('/admin')
          await ctx.page.waitForTimeout(1200)
          await ctx.human.read(1600)
        },
      },
      {
        key: 'admin.users',
        action: async (ctx) => {
          await ctx.adminTab('用户')
          await ctx.human.scroll(300)
          await ctx.human.read(1400)
        },
      },
      {
        key: 'admin.roles',
        action: async (ctx) => {
          await ctx.adminTab('角色与权限')
          await ctx.human.read(1700)
        },
      },
      {
        key: 'admin.groups',
        action: async (ctx) => {
          await ctx.adminTab('用户组')
          await ctx.human.read(1400)
        },
      },
      {
        key: 'admin.grants',
        action: async (ctx) => {
          await ctx.adminTab('资源授权')
          await ctx.human.read(1500)
        },
      },
      {
        key: 'admin.apikeys',
        action: async (ctx) => {
          await ctx.adminTab('API 密钥')
          await ctx.human.read(1600)
        },
      },
    ],
  },

  {
    id: 'docs',
    label: '文档',
    beats: [
      {
        key: 'docs.intro',
        action: async (ctx) => {
          await ctx.nav('/docs')
          await ctx.page.waitForTimeout(1200)
          await ctx.human.read(1600)
        },
      },
      {
        key: 'docs.sections',
        action: async (ctx) => {
          for (const title of ['A2A 方法', 'HTTP 接口', '认证与权限']) {
            const item = ctx.page.locator('.docs-index button.index-item', { hasText: title })
            if (await item.count()) {
              await ctx.human.click(item)
              await ctx.page.waitForTimeout(1500)
            }
          }
          await ctx.human.read(1500)
        },
      },
      {
        key: 'docs.expand',
        action: async (ctx) => {
          const sample = ctx.page.getByRole('button', { name: '示例' }).first()
          if (await sample.count()) {
            await ctx.human.click(sample)
            await ctx.page.waitForTimeout(1200)
          }
          await ctx.human.read(1800)
        },
      },
      {
        key: 'docs.outro',
        action: async (ctx) => {
          await ctx.human.scroll(-600)
          await ctx.human.idle(1200)
        },
      },
    ],
  },
]

// Small helper the scenario file needs but human.mjs should not know about.
function rand(min, max) {
  return min + Math.random() * (max - min)
}
