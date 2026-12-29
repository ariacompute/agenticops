<script setup>
import { computed, onMounted, ref } from 'vue'
import { Database, Plus, RefreshCw, Save } from '@lucide/vue'
import * as mem from '../api/agentmem.js'

const props = defineProps({ token: { type: String, default: '' } })
const emit = defineEmits(['update:token'])

const catalog = ref(null)
const nodes = ref([])
const edges = ref([])
const selectedId = ref('')
const busy = ref('')
const error = ref('')
const stats = ref(null)
const warnings = ref([])
const writeLog = ref('')

const newNode = ref({ id: '', type: 'server', label: '', properties: '{}' })
const newEdge = ref({ from: '', to: '', type: 'depends_on', evidence: 'web-demo' })

const selected = computed(() => nodes.value.find((n) => n.id === selectedId.value) || null)
const selectedEdges = computed(() => edges.value.filter((e) => e.from === selectedId.value))

const NODE_TYPES = ['switch', 'rack', 'server', 'service']
const EDGE_TYPES = ['uplinks_to', 'connected_to', 'mounted_in', 'hosts', 'depends_on']
const DASH = {
  uplinks_to: '',
  connected_to: '',
  mounted_in: '4 4',
  hosts: '',
  depends_on: '2 4',
}

/** Deterministic layered layout matching server-topology/generate.py. */
const layout = computed(() => {
  const pos = {}
  const cols = [180, 520, 860, 1200]
  const core = nodes.value.filter((n) => n.type === 'switch' && (n.role || n.properties?.role) === 'core')
  const access = nodes.value.filter((n) => n.type === 'switch' && (n.role || n.properties?.role) === 'access')
  const racks = nodes.value.filter((n) => n.type === 'rack')
  const servers = nodes.value.filter((n) => n.type === 'server')
  const services = nodes.value.filter((n) => n.type === 'service')
  core.forEach((n, i) => (pos[n.id] = { x: 550 + i * 300, y: 70 }))
  access.forEach((n, i) => (pos[n.id] = { x: cols[i % 4], y: 210 }))
  racks.forEach((n, i) => (pos[n.id] = { x: cols[i % 4], y: 340 }))
  const byRack = {}
  servers.forEach((n) => {
    const rack = (n.edges || []).find((e) => e.type === 'mounted_in')?.to || racks[0]?.id
    byRack[rack] = byRack[rack] || []
    byRack[rack].push(n.id)
  })
  racks.forEach((r, i) => {
    ;(byRack[r.id] || []).forEach((sid, j) => (pos[sid] = { x: cols[i % 4] - 80 + j * 160, y: 490 }))
  })
  services.forEach((n, i) => (pos[n.id] = { x: 180 + i * 200, y: 700 }))
  // Fallback for user-added nodes without a known layer.
  let extra = 0
  nodes.value.forEach((n) => {
    if (!pos[n.id]) pos[n.id] = { x: 220 + (extra % 5) * 210, y: 780 + Math.floor(extra / 5) * 70 }
    extra += 1
  })
  return pos
})

function importCatalog(data) {
  catalog.value = data
  nodes.value = (data.nodes || []).map((n) => ({ ...n, edges: [...(n.edges || [])] }))
  edges.value = nodes.value.flatMap((n) => n.edges.map((e) => ({ from: n.id, ...e })))
  selectedId.value = nodes.value[0]?.id || ''
  newEdge.value.from = selectedId.value
}

function collectWarnings(result) {
  for (const w of result?.warnings || []) {
    if (!warnings.value.includes(w)) warnings.value.push(w)
  }
}

async function loadCatalog() {
  try {
    const res = await fetch('/topology/catalog.json')
    if (!res.ok) throw new Error(`HTTP ${res.status}`)
    importCatalog(await res.json())
  } catch (err) {
    error.value = `加载 catalog.json 失败：${err.message}`
  }
}

async function readGraph() {
  error.value = ''
  busy.value = '正在读取 agentmem 图统计...'
  try {
    stats.value = await mem.stats()
    if (selectedId.value) {
      const detail = await mem.node(selectedId.value)
      warnings.value = [...(detail?.warnings || [])]
    }
  } catch (err) {
    error.value = `读取失败：${err.message}`
  } finally {
    busy.value = ''
  }
}

async function writeCatalog() {
  if (!mem.getToken()) return
  error.value = ''
  warnings.value = []
  writeLog.value = ''
  busy.value = '写入节点...'
  const results = []
  try {
    for (const n of nodes.value) {
      const payload = {
        concept_id: n.id,
        node_type: n.type,
        label: n.label,
        properties: n.properties || {},
      }
      const res = await mem.putNode(payload)
      collectWarnings(res)
      results.push(`${n.id}: ${res?.unchanged ? 'unchanged' : res?.commit_sha || 'ok'}`)
      writeLog.value = results.join('\n')
    }
    busy.value = '写入边...'
    const grouped = {}
    for (const e of edges.value) {
      grouped[e.from] = grouped[e.from] || []
      grouped[e.from].push({ to: e.to, type: e.type, evidence: e.evidence || '' })
    }
    for (const [from, list] of Object.entries(grouped)) {
      const res = await mem.appendEdges(from, list)
      collectWarnings(res)
    }
    stats.value = await mem.stats()
    writeLog.value += `\n完成：${nodes.value.length} 节点 / ${edges.value.length} 边`
  } catch (err) {
    error.value = `写入失败：${err.message}`
  } finally {
    busy.value = ''
  }
}

function addNode() {
  error.value = ''
  const id = newNode.value.id.trim()
  if (!id) return (error.value = '请填写 concept_id')
  let properties = {}
  try {
    properties = JSON.parse(newNode.value.properties || '{}')
  } catch {
    return (error.value = 'properties 必须是合法 JSON 对象')
  }
  const node = {
    id,
    type: newNode.value.type,
    label: newNode.value.label.trim() || id.split('/').pop(),
    description: 'Web 演示新增节点',
    properties,
    edges: [],
  }
  nodes.value.push(node)
  selectedId.value = id
  newNode.value = { id: '', type: 'server', label: '', properties: '{}' }
}

function addEdge() {
  error.value = ''
  const { from, to, type, evidence } = newEdge.value
  if (!from || !to) return (error.value = '请选择边的起点与终点')
  const edge = { from, to, type, evidence }
  edges.value.push(edge)
  const src = nodes.value.find((n) => n.id === from)
  if (src) src.edges.push({ to, type, evidence })
}

async function saveSelectedNode() {
  if (!selected.value || !mem.getToken()) return
  error.value = ''
  try {
    const n = selected.value
    const res = await mem.putNode({
      concept_id: n.id,
      node_type: n.type,
      label: n.label,
      properties: n.properties || {},
    })
    collectWarnings(res)
    writeLog.value = `${n.id}: ${res?.unchanged ? 'unchanged' : res?.commit_sha || 'ok'}`
    stats.value = await mem.stats()
  } catch (err) {
    error.value = `保存节点失败：${err.message}`
  }
}

async function saveSelectedEdges() {
  if (!selected.value || !selectedEdges.value.length || !mem.getToken()) return
  error.value = ''
  try {
    const res = await mem.appendEdges(
      selected.value.id,
      selectedEdges.value.map((e) => ({ to: e.to, type: e.type, evidence: e.evidence || '' })),
    )
    collectWarnings(res)
    writeLog.value = `${selected.value.id} 边已追加`
  } catch (err) {
    error.value = `保存边失败：${err.message}`
  }
}

onMounted(loadCatalog)
</script>

<template>
  <div class="grid">
    <section class="card">
      <div class="card-head">
        <h2>AgentMem 图凭据与操作</h2>
        <span class="spacer"></span>
        <span class="chip" v-if="stats">nodes: <strong>{{ stats.nodes }}</strong> · edges: <strong>{{ stats.edges }}</strong></span>
      </div>
      <div class="grid grid-3">
        <div class="field field-wide">
          <label>agentmem API token（Bearer，仅存 sessionStorage）</label>
          <input
            :value="token"
            type="password"
            placeholder="粘贴配置中的 agentmem token，需 graph:write 权限"
            @input="emit('update:token', $event.target.value)"
          />
        </div>
        <div class="field field-actions">
          <div class="actions">
            <button type="button" :disabled="busy" @click="readGraph"><RefreshCw :size="14" /> 读取图统计</button>
            <button class="btn-primary" type="button" :disabled="busy || !token" @click="writeCatalog">
              <Database :size="14" /> 一键写入 catalog
            </button>
          </div>
        </div>
      </div>
      <div v-if="busy" class="progress" style="margin-top: 12px"><span class="spinner"></span>{{ busy }}</div>
      <div v-if="error" class="error-box" style="margin-top: 12px">{{ error }}</div>
      <div v-if="warnings.length" class="error-box" style="margin-top: 12px">
        本体/投影告警（不改变写入结果）：
        <ul><li v-for="w in warnings" :key="w" class="mono">{{ w }}</li></ul>
      </div>
      <details v-if="writeLog" style="margin-top: 12px">
        <summary>查看写入结果</summary>
        <pre class="result-pre" style="margin-top: 10px">{{ writeLog }}</pre>
      </details>
    </section>

    <div class="topo-layout" v-if="catalog">
      <section class="card">
        <div class="card-head">
          <h2>{{ catalog.name }}</h2>
          <span class="spacer"></span>
          <span class="chip">{{ nodes.length }} 节点 · {{ edges.length }} 边</span>
        </div>
        <div class="topo-scroll">
          <svg class="topo-svg" viewBox="0 0 1380 840" role="img" :aria-label="catalog.name">
          <defs>
            <marker id="topo-arrow" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="6" markerHeight="6" orient="auto-start-reverse">
              <path d="M0 0 10 5 0 10z" fill="var(--text-3)" />
            </marker>
          </defs>
          <g fill="var(--text-3)" font-size="12" font-family="sans-serif">
            <text x="24" y="30">核心交换机</text>
            <text x="24" y="170">接入交换机</text>
            <text x="24" y="300">机柜</text>
            <text x="24" y="450">物理服务器</text>
            <text x="24" y="660">业务服务</text>
          </g>
          <path
            v-for="(e, idx) in edges"
            :key="`e-${idx}`"
            class="topo-edge"
            :d="layout[e.from] && layout[e.to]
              ? `M ${layout[e.from].x} ${layout[e.from].y + 22} C ${layout[e.from].x} ${(layout[e.from].y + layout[e.to].y) / 2}, ${layout[e.to].x} ${(layout[e.from].y + layout[e.to].y) / 2}, ${layout[e.to].x} ${layout[e.to].y - 22}`
              : ''"
            :stroke="`var(--edge-${e.type})`"
            :stroke-dasharray="DASH[e.type]"
            marker-end="url(#topo-arrow)"
          />
          <g
            v-for="n in nodes"
            :key="n.id"
            class="topo-node"
            :class="{ selected: selectedId === n.id }"
            tabindex="0"
            @click="selectedId = n.id"
            @keydown.enter="selectedId = n.id"
          >
            <rect
              v-if="layout[n.id]"
              :x="layout[n.id].x - 78"
              :y="layout[n.id].y - 22"
              width="156"
              height="44"
              rx="10"
              :fill="`var(--node-${n.type}-bg)`"
              :stroke="selectedId === n.id ? 'var(--text-1)' : 'var(--stroke-2)'"
            />
            <template v-if="layout[n.id]">
              <text :x="layout[n.id].x" :y="layout[n.id].y - 2" text-anchor="middle" font-size="13" font-weight="600" font-family="sans-serif" :fill="`var(--node-${n.type}-ink)`">{{ n.label }}</text>
              <text :x="layout[n.id].x" :y="layout[n.id].y + 14" text-anchor="middle" font-size="10" font-family="monospace" :fill="`var(--node-${n.type}-ink)`">{{ n.type }}</text>
            </template>
          </g>
          </svg>
        </div>
        <p class="hint topo-hint">左右滑动查看完整拓扑</p>
        <div class="topo-legend" style="margin-top: 12px">
          <span v-for="t in EDGE_TYPES" :key="t"><i :style="{ borderTopStyle: DASH[t] ? 'dashed' : 'solid' }"></i>{{ t }}</span>
        </div>
      </section>

      <aside class="grid">
        <section class="card" v-if="selected">
          <div class="card-head"><h2>{{ selected.label }}</h2></div>
          <dl class="kv">
            <dt>concept_id</dt><dd>{{ selected.id }}</dd>
            <dt>type</dt><dd>{{ selected.type }}</dd>
            <template v-for="(v, k) in selected.properties" :key="k">
              <dt>{{ k }}</dt><dd>{{ v }}</dd>
            </template>
          </dl>
          <div v-if="selectedEdges.length">
            <h3>出边</h3>
            <div v-for="(e, i) in selectedEdges" :key="i" class="hint mono" style="margin-top: 4px">
              {{ e.type }} → {{ e.to }}
            </div>
          </div>
          <div class="actions" style="margin-top: 14px">
            <button type="button" :disabled="!token || busy" @click="saveSelectedNode"><Save :size="14" /> 保存此节点</button>
            <button type="button" :disabled="!token || busy || !selectedEdges.length" @click="saveSelectedEdges">保存出边</button>
          </div>
        </section>

        <section class="card">
          <div class="card-head"><h2>新增节点 / 边</h2></div>
          <div class="grid">
            <div class="field">
              <label>concept_id</label>
              <input v-model="newNode.id" placeholder="topology/srv-09" />
            </div>
            <div class="grid grid-2">
              <div class="field"><label>type</label><select v-model="newNode.type"><option v-for="t in NODE_TYPES" :key="t">{{ t }}</option></select></div>
              <div class="field"><label>label</label><input v-model="newNode.label" placeholder="srv-09" /></div>
            </div>
            <div class="field"><label>properties（JSON）</label><input v-model="newNode.properties" class="mono" /></div>
            <button type="button" @click="addNode"><Plus :size="14" /> 加入拓扑</button>

            <hr style="border: 0; border-top: 1px solid var(--stroke-1); width: 100%" />

            <div class="field"><label>边起点</label><select v-model="newEdge.from"><option v-for="n in nodes" :key="n.id" :value="n.id">{{ n.label }}</option></select></div>
            <div class="field"><label>边终点</label><select v-model="newEdge.to"><option v-for="n in nodes" :key="n.id" :value="n.id">{{ n.label }}</option></select></div>
            <div class="field"><label>关系类型</label><select v-model="newEdge.type"><option v-for="t in EDGE_TYPES" :key="t">{{ t }}</option></select></div>
            <button type="button" @click="addEdge"><Plus :size="14" /> 加入边</button>
          </div>
        </section>
      </aside>
    </div>
  </div>
</template>
