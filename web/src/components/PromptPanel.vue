<script setup>
import { computed, onMounted, ref, watch } from 'vue'
import { Paperclip, Send, Upload, X } from '@lucide/vue'
import * as hub from '../api/agenthub.js'

const props = defineProps({
  hubUser: { type: Object, default: null },
  email: { type: String, default: '' },
  apiKey: { type: String, default: '' },
  hubBusy: { type: Boolean, default: false },
})
const emit = defineEmits(['update:email', 'update:api-key', 'login'])

const password = ref('')
watch(() => props.hubUser, async (user) => {
  if (!user) return
  password.value = ''
  await loadResources()
})
function submitLogin() {
  if (props.hubBusy) return
  emit('login', password.value)
}
const resources = ref([])
const resourceId = ref('')
const prompt = ref('请简要总结附件内容，并列出关键要点。')
const files = ref([])
const busy = ref('')
const error = ref('')
const task = ref(null)
const uploads = ref([])

const selectedResource = computed(() => resources.value.find((r) => r.id === resourceId.value))

async function loadResources() {
  if (!props.hubUser) return
  try {
    const res = await hub.listResources()
    resources.value = res?.resources || []
    if (!resourceId.value && resources.value.length) resourceId.value = resources.value[0].id
  } catch (err) {
    error.value = `加载资源列表失败：${err.message}`
  }
}

function onFiles(event) {
  for (const file of event.target.files || []) files.value.push(file)
  event.target.value = ''
}

function removeFile(index) {
  files.value.splice(index, 1)
}

async function send() {
  if (!props.hubUser) return
  error.value = ''
  task.value = null
  busy.value = '正在通过 A2A message/send 发送...'
  try {
    task.value = await hub.sendA2AMessage({
      text: prompt.value.trim(),
      resourceId: resourceId.value,
      files: files.value,
    })
  } catch (err) {
    error.value = err.message
  } finally {
    busy.value = ''
  }
}

async function uploadFiles() {
  if (!files.value.length || !props.hubUser) return
  error.value = ''
  busy.value = '正在上传文件到 /api/files...'
  try {
    for (const file of files.value) {
      const meta = await hub.uploadFile(file)
      uploads.value.unshift({ file: file.name, ...meta })
    }
  } catch (err) {
    error.value = `上传失败：${err.message}`
  } finally {
    busy.value = ''
  }
}

onMounted(loadResources)
defineExpose({ loadResources })
</script>

<template>
  <div class="grid">
    <section class="card" v-if="!hubUser">
      <div class="card-head"><h2>登录 AgentHub</h2><span class="hint">凭据仅保存在当前标签页会话中</span></div>
      <div class="grid grid-3">
        <div class="field">
          <label>邮箱</label>
          <input :value="email" type="email" placeholder="admin@example.com" @input="emit('update:email', $event.target.value)" />
        </div>
        <div class="field">
          <label>密码</label>
          <input v-model="password" type="password" placeholder="agenticops/agenthub.env 中的管理员密码" @keydown.enter="submitLogin" />
        </div>
        <div class="field">
          <label>或使用 API Key（ahk_…）</label>
          <div class="field-row">
            <input :value="apiKey" type="password" placeholder="可选，优先于邮箱密码" @input="emit('update:api-key', $event.target.value)" />
            <button v-if="apiKey" type="button" @click="emit('update:api-key', '')">清除</button>
          </div>
        </div>
      </div>
      <div class="actions" style="margin-top: 14px">
        <button class="btn-primary" type="button" :disabled="hubBusy" @click="submitLogin">登录 / 校验</button>
        <span v-if="hubBusy" class="progress"><span class="spinner"></span>正在登录...</span>
        <span class="hint">演示实例凭据见 agenticops/agenthub.env（非 agenthub/.env），会话 Cookie 由浏览器持有</span>
      </div>
    </section>

    <template v-else>
      <section class="card">
        <div class="card-head">
          <h2>发送提示词与文件附件</h2>
          <span class="spacer"></span>
          <span class="chip">A2A message/send</span>
        </div>
        <div class="grid">
          <div class="field">
            <label>目标资源（metadata.resourceId）</label>
            <div class="field-row">
              <select v-model="resourceId" style="flex: 1; min-width: 220px">
                <option value="">不指定资源（由 hub 默认路由）</option>
                <option v-for="r in resources" :key="r.id" :value="r.id">
                  {{ r.name || r.id }} · {{ r.kind }} ({{ r.id }})
                </option>
              </select>
              <button type="button" @click="loadResources">刷新资源</button>
            </div>
            <span v-if="selectedResource" class="hint mono">
              {{ selectedResource.kind }} / {{ selectedResource.status }} / {{ selectedResource.health }}
            </span>
          </div>

          <div class="field">
            <label>提示词</label>
            <textarea v-model="prompt" rows="4" placeholder="输入要发送给 agent 的提示词"></textarea>
          </div>

          <div class="field">
            <label>文件附件（内联 base64，单请求体上限 1 MiB）</label>
            <div class="field-row">
              <label class="btn" style="display: inline-flex; align-items: center; gap: 6px; cursor: pointer">
                <Paperclip :size="14" /> 选择文件
                <input type="file" multiple style="display: none" @change="onFiles" />
              </label>
              <button type="button" @click="uploadFiles" :disabled="!files.length || !!busy">
                <Upload :size="14" /> 上传到 /api/files
              </button>
              <span class="hint">大文件请先上传再在提示词中引用文件 ID</span>
            </div>
            <div v-if="files.length" class="file-list">
              <div v-for="(file, idx) in files" :key="idx" class="file-item">
                <span>{{ file.name }}</span>
                <span class="muted">{{ (file.size / 1024).toFixed(1) }} KiB · {{ file.type || 'application/octet-stream' }}</span>
                <span class="spacer"></span>
                <button class="btn-ghost" type="button" title="移除" @click="removeFile(idx)"><X :size="14" /></button>
              </div>
            </div>
          </div>

          <div class="actions">
            <button class="btn-primary" type="button" :disabled="busy || !prompt.trim()" @click="send">
              <Send :size="14" /> 发送 A2A 请求
            </button>
            <span v-if="busy" class="progress"><span class="spinner"></span>{{ busy }}</span>
          </div>
        </div>
      </section>

      <div v-if="error" class="error-box">{{ error }}</div>

      <section class="card" v-if="task">
        <div class="card-head">
          <h2>任务结果</h2>
          <span class="spacer"></span>
          <span class="chip">state: <strong>{{ task?.status?.state || 'unknown' }}</strong></span>
          <span v-if="task?.id" class="chip mono">{{ task.id }}</span>
        </div>
        <p v-if="hub.taskText(task)" class="result-pre">{{ hub.taskText(task) }}</p>
        <details>
          <summary>查看原始任务 JSON</summary>
          <pre class="result-pre" style="margin-top: 10px">{{ JSON.stringify(task, null, 2) }}</pre>
        </details>
      </section>

      <section class="card" v-if="uploads.length">
        <div class="card-head"><h2>已上传文件（/api/files）</h2></div>
        <div class="table-wrap">
          <table>
            <thead><tr><th>文件</th><th>ID</th><th>大小</th><th>SHA-256</th><th>下载</th></tr></thead>
            <tbody>
              <tr v-for="u in uploads" :key="u.id">
                <td>{{ u.name }}</td>
                <td class="mono">{{ u.id }}</td>
                <td>{{ u.size }} B</td>
                <td class="mono">{{ (u.sha256 || '').slice(0, 16) }}…</td>
                <td><a :href="hub.filesUrl(u.id)" target="_blank" rel="noopener">打开</a></td>
              </tr>
            </tbody>
          </table>
        </div>
      </section>
    </template>
  </div>
</template>
