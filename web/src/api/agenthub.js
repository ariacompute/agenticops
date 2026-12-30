const BASE = '/agenthub'
const MAX_A2A_BODY = 1024 * 1024 // POST /a2a hard cap in agenthub/internal/handlers/a2a.go

let apiKey = ''

export function setApiKey(value) {
  apiKey = (value || '').trim()
}

function headers(json = false) {
  const out = {}
  if (json) out['Content-Type'] = 'application/json'
  if (apiKey) out.Authorization = `Bearer ${apiKey}`
  return out
}

async function request(path, options = {}) {
  const res = await fetch(`${BASE}${path}`, {
    credentials: 'include',
    ...options,
    headers: { ...headers(options.json), ...(options.headers || {}) },
  })
  const text = await res.text()
  let data = null
  try {
    data = text ? JSON.parse(text) : null
  } catch {
    data = { message: text.slice(0, 400) }
  }
  if (!res.ok) {
    const code = data?.code || data?.error || `HTTP ${res.status}`
    const err = new Error(typeof code === 'string' ? code : JSON.stringify(code))
    err.status = res.status
    err.data = data
    throw err
  }
  return data
}

export function login(email, password) {
  return request('/api/auth/login', {
    method: 'POST',
    json: true,
    body: JSON.stringify({ email, password }),
  })
}

export function me() {
  return request('/api/auth/me')
}

export function logout() {
  return request('/api/auth/logout', { method: 'POST' })
}

export function listResources() {
  return request('/api/resources?limit=200')
}

export function uploadFile(file) {
  const form = new FormData()
  form.append('file', file)
  return request('/api/files', { method: 'POST', body: form })
}

export function filesUrl(id) {
  return `${BASE}/api/files/${encodeURIComponent(id)}/content`
}

/** Chunked ArrayBuffer -> base64 to avoid Function.apply stack overflow. */
export async function fileToBase64(file) {
  const bytes = new Uint8Array(await file.arrayBuffer())
  let binary = ''
  const chunk = 0x8000
  for (let i = 0; i < bytes.length; i += chunk) {
    binary += String.fromCharCode(...bytes.subarray(i, i + chunk))
  }
  return btoa(binary)
}

function mergeArtifact(artifacts, incoming) {
  if (!incoming?.artifactId) return [...artifacts, incoming]
  const index = artifacts.findIndex((a) => a.artifactId === incoming.artifactId)
  if (index < 0) return [...artifacts, incoming]
  const current = artifacts[index]
  const append = incoming.append === true || (incoming.append == null && incoming.lastChunk === false)
  const merged = append
    ? { ...current, ...incoming, parts: [...(current.parts || []), ...(incoming.parts || [])] }
    : incoming
  return [...artifacts.slice(0, index), merged, ...artifacts.slice(index + 1)]
}

/** Consumes the agenthub A2A SSE stream and calls onEvent for each frame. */
async function streamA2A(body, onEvent) {
  const res = await fetch(`${BASE}/a2a`, {
    method: 'POST',
    credentials: 'include',
    headers: { ...headers(true), Accept: 'text/event-stream' },
    body,
  })
  if (!res.ok) {
    const text = await res.text()
    let data = null
    try {
      data = text ? JSON.parse(text) : null
    } catch {
      data = { message: text.slice(0, 400) }
    }
    const code = data?.code || data?.error || `HTTP ${res.status}`
    const err = new Error(typeof code === 'string' ? code : JSON.stringify(code))
    err.status = res.status
    err.data = data
    throw err
  }
  if (!res.body) throw new Error('stream_unavailable')
  const reader = res.body.getReader()
  const decoder = new TextDecoder()
  let buffer = ''
  for (;;) {
    const { value, done } = await reader.read()
    if (done) break
    buffer += decoder.decode(value, { stream: true }).replace(/\r\n/g, '\n')
    const chunks = buffer.split('\n\n')
    buffer = chunks.pop() || ''
    for (const chunk of chunks) {
      const event = /^event:\s*(.+)$/m.exec(chunk)?.[1]?.trim()
      const dataLine = /^data:\s*(.+)$/m.exec(chunk)?.[1]
      if (!dataLine) continue
      let payload
      try {
        payload = JSON.parse(dataLine)
      } catch {
        continue
      }
      if (payload?.error) {
        await reader.cancel().catch(() => {})
        const code = payload.error.data?.code ||
          (typeof payload.error.code === 'string' ? payload.error.code : '') ||
          payload.error.message || 'internal_error'
        const err = new Error(code)
        err.data = payload.error
        throw err
      }
      onEvent({ event, data: payload?.result ?? payload })
    }
  }
}

/**
 * Runs a task over `message/stream` (SSE). Streaming avoids Cloudflare's 100s
 * origin response-header timeout on the synchronous `message/send` path, which
 * surfaced as HTTP 524 for long tasks through the Cloudflare Tunnel.
 */
export async function sendA2AMessage({ text, resourceId, files = [] }, onUpdate) {
  const parts = [{ type: 'text', text }]
  for (const file of files) {
    parts.push({
      type: 'file',
      file: {
        name: file.name,
        mimeType: file.type || 'application/octet-stream',
        bytes: await fileToBase64(file),
      },
    })
  }
  const payload = {
    jsonrpc: '2.0',
    id: `demo-${Date.now()}`,
    method: 'message/stream',
    params: {
      message: {
        kind: 'message',
        role: 'user',
        messageId: `msg-${Date.now()}`,
        parts,
      },
      metadata: resourceId ? { resourceId } : {},
    },
  }
  const body = JSON.stringify(payload)
  const size = new TextEncoder().encode(body).length
  if (size > MAX_A2A_BODY) {
    throw new Error(
      `A2A 请求体 ${(size / 1024).toFixed(0)} KiB 超过 1 MiB 上限；请把大文件先上传到 /api/files 并在提示词中引用文件 ID。`,
    )
  }
  const task = { id: '', status: { state: 'working' }, artifacts: [] }
  await streamA2A(body, ({ data }) => {
    if (data?.taskId) task.id = data.taskId
    if (data?.status?.state) task.status = { ...task.status, ...data.status }
    if (data?.artifact) task.artifacts = mergeArtifact(task.artifacts, data.artifact)
    // The terminal `message` frame repeats the full answer already collected
    // from artifact chunks; only use it when the agent emitted no text artifact.
    const hasTextArtifact = task.artifacts.some((a) => (a.parts || []).some((p) => p?.type === 'text'))
    if (data?.kind === 'message' && data?.role === 'agent' && !hasTextArtifact) {
      task.history = [...(task.history || []), data]
    }
    if (onUpdate) onUpdate(task)
  })
  return task
}

/** Flatten readable text from A2A task artifacts and history. */
export function taskText(task) {
  const chunks = []
  const visit = (parts) => {
    for (const part of parts || []) {
      if (part?.type === 'text' && part.text) chunks.push(part.text)
    }
  }
  for (const art of task?.artifacts || []) visit(art.parts)
  for (const msg of task?.history || []) {
    if (msg?.role === 'agent') visit(msg.parts)
  }
  return chunks.join('\n\n')
}
