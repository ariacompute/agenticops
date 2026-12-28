const BASE = '/agentmem'

let token = ''

export function setToken(value) {
  token = (value || '').trim()
}

export function getToken() {
  return token
}

async function request(path, { method = 'GET', body } = {}) {
  const headers = {}
  if (token) headers.Authorization = `Bearer ${token}`
  const init = { method, headers, credentials: 'omit', cache: 'no-store' }
  if (body !== undefined) {
    headers['Content-Type'] = 'application/json'
    init.body = JSON.stringify(body)
  }
  const res = await fetch(`${BASE}${path}`, init)
  const text = await res.text()
  let data = null
  try {
    data = text ? JSON.parse(text) : null
  } catch {
    data = { error: text.slice(0, 400) }
  }
  if (!res.ok) {
    const err = new Error(data?.error || `HTTP ${res.status}`)
    err.status = res.status
    err.data = data
    throw err
  }
  return data
}

export const stats = () => request('/v1/graph')
export const schema = () => request('/v1/graph/schema')
export const search = (q, limit = 200) =>
  request(`/v1/graph/search?q=${encodeURIComponent(q)}&limit=${limit}`)
export const node = (id) => request(`/v1/graph/node?id=${encodeURIComponent(id)}`)
export const neighbors = (from, depth = 2) =>
  request(
    `/v1/graph/neighbors?from=${encodeURIComponent(from)}&depth=${depth}&direction=both&limit=200`,
  )

export function putNode(payload) {
  return request('/v1/graph/node', { method: 'PUT', body: payload })
}

export function appendEdges(conceptId, edges) {
  return request('/v1/graph/edges', { method: 'POST', body: { concept_id: conceptId, edges } })
}
