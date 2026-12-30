<script setup>
import { onMounted, ref } from 'vue'
import { LogOut, MessageSquare, Moon, Network, Sun } from '@lucide/vue'
import BrandMark from './components/BrandMark.vue'
import PromptPanel from './components/PromptPanel.vue'
import TopologyPanel from './components/TopologyPanel.vue'
import * as hub from './api/agenthub.js'
import * as mem from './api/agentmem.js'

const KEY_EMAIL = 'agenticops.hub.email'
const KEY_APIKEY = 'agenticops.hub.apiKey'
const KEY_TOKEN = 'agenticops.mem.token'
const KEY_THEME = 'agenthub.theme'

const tab = ref('prompt')
const hubUser = ref(null)
const hubEmail = ref(sessionStorage.getItem(KEY_EMAIL) || '')
const hubApiKey = ref(sessionStorage.getItem(KEY_APIKEY) || '')
const memToken = ref(sessionStorage.getItem(KEY_TOKEN) || '')
const theme = ref(document.documentElement.dataset.theme || 'dark')
const authError = ref('')
const hubBusy = ref(false)

function toggleTheme() {
  theme.value = theme.value === 'dark' ? 'light' : 'dark'
  document.documentElement.dataset.theme = theme.value
  localStorage.setItem(KEY_THEME, theme.value)
}

async function loginHub(password = '') {
  authError.value = ''
  hubBusy.value = true
  try {
    if (hubApiKey.value.trim()) {
      hub.setApiKey(hubApiKey.value)
      sessionStorage.setItem(KEY_APIKEY, hubApiKey.value.trim())
      try {
        hubUser.value = await hub.me()
        return
      } catch (err) {
        authError.value = `API Key 校验失败：${err.message}`
        return
      }
    }
    try {
      const res = await hub.login(hubEmail.value.trim(), password)
      hubUser.value = res?.user || null
      sessionStorage.setItem(KEY_EMAIL, hubEmail.value.trim())
    } catch (err) {
      authError.value = `登录失败：${err.message}（提交邮箱：${hubEmail.value.trim()}，密码长度：${password.length}）`
    }
  } finally {
    hubBusy.value = false
  }
}

async function logoutHub() {
  try {
    if (!hubApiKey.value.trim()) await hub.logout()
  } catch {
    // Ignore logout network errors: always clear local state.
  }
  hubUser.value = null
  sessionStorage.removeItem(KEY_EMAIL)
  sessionStorage.removeItem(KEY_APIKEY)
  hubApiKey.value = ''
}

function saveMemToken() {
  mem.setToken(memToken.value)
  if (memToken.value.trim()) sessionStorage.setItem(KEY_TOKEN, memToken.value.trim())
  else sessionStorage.removeItem(KEY_TOKEN)
}

onMounted(async () => {
  hub.setApiKey(hubApiKey.value)
  mem.setToken(memToken.value)
  if (hubApiKey.value.trim()) {
    try {
      hubUser.value = await hub.me()
    } catch {
      sessionStorage.removeItem(KEY_APIKEY)
      hubApiKey.value = ''
    }
  } else if (hubEmail.value.trim()) {
    try {
      hubUser.value = await hub.me()
    } catch {
      // Session expired or not logged in; prompt panel shows login form.
    }
  }
})
</script>

<template>
  <div class="shell">
    <aside class="sidebar">
      <div class="brand">
        <div class="brand-mark"><BrandMark :size="30" /></div>
        <div>
          <div class="brand-name">AgenticOps Demo</div>
          <div class="brand-tagline">AgentHub + AgentMem</div>
        </div>
      </div>
      <nav class="nav">
        <button class="nav-item" :class="{ active: tab === 'prompt' }" type="button" @click="tab = 'prompt'">
          <MessageSquare :size="16" />
          <span>AgentHub 对话</span>
        </button>
        <button class="nav-item" :class="{ active: tab === 'topology' }" type="button" @click="tab = 'topology'">
          <Network :size="16" />
          <span>AgentMem 拓扑图</span>
        </button>
      </nav>
      <div class="sidebar-foot">
        <span>agenticops.ariacompute.com</span>
      </div>
    </aside>

    <div class="main">
      <header class="topbar">
        <span class="chip">hub: <strong>agenthubtest.ariacompute.com</strong></span>
        <span class="chip">mem: <strong>agentmemtest.ariacompute.com</strong></span>
        <span class="spacer"></span>
        <span v-if="hubUser?.email" class="chip"><strong>{{ hubUser.email }}</strong></span>
        <button v-if="hubUser" class="btn btn-ghost" type="button" title="退出登录" @click="logoutHub">
          <LogOut :size="14" />
        </button>
        <button class="btn btn-ghost" type="button" :title="theme === 'dark' ? '切换浅色' : '切换深色'" @click="toggleTheme">
          <Sun v-if="theme === 'dark'" :size="16" />
          <Moon v-else :size="16" />
        </button>
      </header>

      <main class="content">
        <div class="page-head">
          <div>
            <h1>{{ tab === 'prompt' ? 'AgentHub 提示词与文件附件' : 'AgentMem 服务器拓扑图' }}</h1>
            <p>
              {{
                tab === 'prompt'
                  ? '通过 A2A message/stream（SSE）一次发送提示词与内联文件附件，演示 agenthub 多模态调用。'
                  : '以 server-topology/catalog.json 为单一数据源，展示并写入 agentmem  typed knowledge graph。'
              }}
            </p>
          </div>
        </div>

        <div v-if="authError" class="error-box">{{ authError }}</div>

        <PromptPanel
          v-if="tab === 'prompt'"
          :hub-user="hubUser"
          :email="hubEmail"
          :api-key="hubApiKey"
          :hub-busy="hubBusy"
          @update:email="hubEmail = $event"
          @update:api-key="hubApiKey = $event; if (!$event) sessionStorage.removeItem(KEY_APIKEY)"
          @login="loginHub"
        />

        <TopologyPanel
          v-else
          :token="memToken"
          @update:token="memToken = $event; saveMemToken()"
        />
      </main>
    </div>
  </div>
</template>
