import { readFile } from 'node:fs/promises'
import { resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { defineConfig } from 'vite'
import vue from '@vitejs/plugin-vue'

const here = fileURLToPath(new URL('.', import.meta.url))
const topologyRoot = resolve(here, '../server-topology')

// Serve the shared catalog in `vite dev` the same way nginx does in Compose.
function topologyStatic() {
  return {
    name: 'topology-static',
    configureServer(server) {
      server.middlewares.use('/topology', async (req, res, next) => {
        const name = String(req.url || '').split('?')[0]
        if (name !== '/catalog.json') return next()
        try {
          const body = await readFile(resolve(topologyRoot, 'catalog.json'))
          res.setHeader('Content-Type', 'application/json; charset=utf-8')
          res.end(body)
        } catch {
          next()
        }
      })
    },
  }
}

// Local dev proxies mirror web/nginx.conf.template so the browser always
// reaches /agenthub/* and /agentmem/* on the same origin. Dev runs on the host,
// so it dials the host-published ports of the same in-stack services
// (agenthub:3500 / agentmem:8080) instead of the public Cloudflare domains.
const hubTarget = process.env.AGENTHUB_API_ORIGIN || 'http://127.0.0.1:3500'
const memTarget = process.env.AGENTMEM_API_ORIGIN || 'http://127.0.0.1:8080'

export default defineConfig({
  plugins: [vue(), topologyStatic()],
  server: {
    proxy: {
      '/agenthub': {
        target: hubTarget,
        changeOrigin: true,
        rewrite: (path) => path.replace(/^\/agenthub/, ''),
      },
      '/agentmem': {
        target: memTarget,
        changeOrigin: true,
        rewrite: (path) => path.replace(/^\/agentmem/, ''),
      },
    },
  },
})
