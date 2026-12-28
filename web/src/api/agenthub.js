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

export async function sendA2AMessage({ text, resourceId, files = [] }) {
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
    method: 'message/send',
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
  const envelope = await request('/a2a', {
    method: 'POST',
    json: true,
    body,
  })
  if (envelope?.error) {
    throw new Error(`JSON-RPC ${envelope.error.code}: ${envelope.error.message}`)
  }
  let task = envelope?.result || {}
  const deadline = Date.now() + 120000
  while (['submitted', 'working'].includes(task?.status?.state) && task?.id && Date.now() < deadline) {
    await new Promise((r) => setTimeout(r, 1200))
    const poll = await request('/a2a', {
      method: 'POST',
      json: true,
      body: JSON.stringify({
        jsonrpc: '2.0',
        id: `poll-${Date.now()}`,
        method: 'tasks/get',
        params: { id: task.id },
      }),
    })
    task = poll?.result || task
  }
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
