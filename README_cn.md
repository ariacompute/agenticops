# AgenticOps

[English](README.md) | [中文](README_cn.md)

AgenticOps 用一个 Docker Compose 文件同时启动 **agent**、**agenthub** 和 **agentmem**。应用镜像只从
Docker Hub 的 `ariacompute` 命名空间拉取 `latest` 标签，不进行本地构建。绝大部分运行配置来自
`docker-compose.yml` 同目录下的三份 env 文件；`agent-cloud` 直连地址与端口、A2A 对外地址、控制台公开
基址与 Cookie 开关、agentmem 的 CORS 白名单和 thinking filter 的宿主地址与端口则改由 Compose 插值注入
（见下文「几个容易踩坑的 Compose 细节」）。

Compose 项目名为 `agenticops`，容器名形如 `agenticops-<service>-1`。

## 服务

| 服务 | 镜像 | 宿主端口 | 说明 |
| --- | --- | --- | --- |
| `agent-cloud` | `ariacompute/agent-cloud:latest` | `127.0.0.1:3000`、`172.17.0.1:8787`（`CLOUD_BIND_HOST` / `CLOUD_PORT` 与 `THINKING_FILTER_HOST` / `THINKING_FILTER_PORT` 默认值） | agent 运行时；直连 API 默认仅回环，thinking filter 无认证且只发布在 Docker 桥网关 |
| `agenthub` | `ariacompute/agenthub:latest` | `3500` | 控制台、A2A 与 `/api/*` |
| `agentmem` | `ariacompute/agentmem-server:latest` | `127.0.0.1:8080` | API 与内嵌控制台 |
| `agent-postgres` | `pgvector/pgvector:pg16` | 不发布（仅内网） | 在 `agent-net` 上别名 `postgres` |
| `agenthub-postgres` | `postgres:16-alpine` | 不发布（仅内网） | 在 `agenthub-data` 上别名 `postgres`，监听 `5434` |
| `agentmem-postgres` | `pgvector/pgvector:pg16` | 不发布（仅内网） | 在 `agentmem-net` 上别名 `postgres` |
| `agenthub-files-init` | `ariacompute/agenthub:latest` | 无 | 一次性修正卷属主（UID/GID `10001`），`up` 后退出 |
| `demo-web` | `nginx:alpine` | `127.0.0.1:8081`（`DEMO_WEB_BIND_HOST` / `DEMO_WEB_PORT` 默认值） | Vue 演示前端（`web/dist`），同源反代公网 agenthub/agentmem API；以 `https://agenticops.ariacompute.com` 对外发布 |

使用 `ariacompute/agent-cloud:latest`、`ariacompute/agenthub:latest` 和
`ariacompute/agentmem-server:latest` 的四个服务都设置了
`pull_policy: ${AGENTICOPS_PULL_POLICY:-always}`，默认每次 `docker compose up` 都会刷新 `latest`
镜像；离线安装会在 `.env` 中设置 `AGENTICOPS_PULL_POLICY=never`，改用预导入的镜像。整个文件没有 `build:` 段。

三个 PostgreSQL 容器刻意分开：每个容器接入独立网络，并在该网络上挂 `postgres` 别名。这样 env 文件里
已经写好的 DSN 主机名（`postgres:5432`、`postgres:5434`）不用改，三套数据也不会串库。三个库都不发布
宿主端口，只能从各自网络上的应用容器访问；需要在宿主用 `psql` / `pg_dump` 时进容器即可，例如
`docker compose exec agenthub-postgres psql -U agenthub -d agenthub`。卷名同样全部唯一：
`agent-pgdata`、`agent-credentials`、`agenthub-pgdata`、`agenthub-backups`、`agenthub-files`、
`agentmem-pgdata`、`agentmem-data`。

> 本套部署**不包含**面向三个核心服务的 TLS 反向代理。`agent-cloud` 直连 API 默认只绑定
> `127.0.0.1:3000`，`agentmem` 只绑定 `127.0.0.1:8080`，因此同机反向代理可以直接访问；若反向代理
> 在另一台主机上，需要在 `.env` 或命令行设置 `CLOUD_BIND_HOST=0.0.0.0`（或其地址）。`agenthub`
> 发布 `3500`。唯一的 nginx 容器是 `demo-web`，用于托管 Vue 演示前端并把 `/agenthub/*` 与
> `/agentmem/*` 反向代理到公网 HTTPS API 域名。部署到 localhost 之外时，请在自己的反向代理或
> Cloudflare Tunnel 上终止 TLS。

## 配置来源

| 文件 | 消费者 | 用途 |
| --- | --- | --- |
| `agent.env` | `agent-postgres`、`agent-cloud` | 数据库的 `POSTGRES_*`；agent 全部运行参数 |
| `agenthub.env` | `agenthub` | 引导管理员、会话、功能开关、`DATABASE_URL`、dsh 回收调度等 |
| `agentmem.env` | `agentmem-postgres`、`agentmem` | `POSTGRES_*`、`AGENTMEM_PG_DSN`、鉴权令牌等 |
| `secrets/agent-cloud-admin-key` | `agenthub`（只读挂载） | dsh 回收管理接口的 Bearer token；由 `agent.env` 的 `AGENT_CLOUD_API_KEY` 生成，未跟踪 |
| `.env`（可选，未跟踪） | Compose 插值 | 宿主级开关：拉取策略、`DOCKER_GID`、对外 URL、代理地址、demo-web API 域名等 |
| `web/dist/`、`web/nginx.conf.template` | `demo-web`（只读挂载） | 预构建 Vue 演示前端与 nginx 模板（启动时 `envsubst` 渲染）；不在本地构建镜像 |
| `server-topology/` | `demo-web`（只读挂载） | `catalog.json` 单一事实源，以及生成的 OKF 文档、SVG 与 HTML 服务器拓扑示例 |

几个容易踩坑的 Compose 细节：

- `env_file` 会把变量注入容器，但 Compose 的 `${...}` 插值**不会**读取这些文件。因此端口在
  `docker-compose.yml` 里大多写成了字面量，只有两个例外：`agent-cloud` 直连 API 发布为
  `${CLOUD_BIND_HOST:-127.0.0.1}:${CLOUD_PORT:-3000}:3000`，thinking filter 发布为
  `${THINKING_FILTER_HOST:-172.17.0.1}:${THINKING_FILTER_PORT:-8787}:8787`。云 API 默认只绑定回环；
  filter 无认证，宿主侧默认只绑定 Docker 桥网关而不是 `0.0.0.0`。若改了 env 文件里的其他端口，也要
  同步改对应的 `ports:`。
- `environment:` 的优先级高于 `env_file`。  本文件只覆盖 env 文件里没有、或容器内必须不同的值：
  `CONTROL_PLANE_URL`（`agent-cloud`）、`PATH`（`agenthub`）、`AGENTMEM_ADDR` / `AGENTMEM_GIT_ROOT`（`agentmem`）。
  这三个服务还会把 `HTTP_PROXY`、`HTTPS_PROXY`、`http_proxy`、`https_proxy` 设置为 Compose 插值变量
  `AGENTICOPS_HTTP_PROXY` / `AGENTICOPS_HTTPS_PROXY`（默认空）的值。
  之所以要显式覆盖，是因为 Docker CLI 的 `proxies` 配置（`~/.docker/config.json`）会注入指向宿主
  回环的代理，而容器内无法访问该地址；上面两个变量则让只能经本机代理上网的宿主把**容器可达**的
  代理交给容器。`NO_PROXY`（默认 `host.docker.internal,localhost,127.0.0.1,agenthub,agent-cloud,agentmem,postgres`）
  保证栈内与宿主网关流量不走代理。WSL2 + Clash 环境下，Clash 通常只监听宿主回环 `127.0.0.1:7897`，
  容器既不能访问 `127.0.0.1`（那是容器自己），也通常访问不到 Windows 宿主地址；此时先在 WSL 上
  启动一个容器可达的转发；归档在 `host/agenthub-egress-relay.py` 的脚本及其 systemd 用户单元
  `host/agenthub-egress-relay.service` 会把 `0.0.0.0:17897` 转发到 `127.0.0.1:7897`（安装步骤见下文），
  再在未跟踪的 `.env` 中填写：
  `AGENTICOPS_HTTP_PROXY=http://host.docker.internal:17897` 与
  `AGENTICOPS_HTTPS_PROXY=http://host.docker.internal:17897`。只有 Clash 已开启 allow-lan 且容器
  确实能直连宿主 `7897` 时，才可直接填 `http://host.docker.internal:7897`。
- 另有八个值刻意走 Compose 插值而不是 env 文件值，因为 `${...}` 读取的是 shell 或未跟踪的
  `.env`，从不读 `env_file`：`CLOUD_BIND_HOST`（`agent-cloud`，默认 `127.0.0.1`，仅回环）、
  `CLOUD_PORT`（`agent-cloud`，默认 `3000`）、`A2A_PUBLIC_URL`（`agent-cloud`，默认
  `http://localhost:3000`）、`AGENTHUB_PUBLIC_BASE_URL`（默认空）、`AGENTHUB_COOKIE_SECURE`
  （默认 `false`）、`AGENTMEM_ALLOWED_ORIGINS`（默认空）、`THINKING_FILTER_HOST`
  （`agent-cloud`，默认 `172.17.0.1`，即 Docker 桥网关）和 `THINKING_FILTER_PORT`
  （默认 `8787`；改动时同步改 `DSH_THINKING_FILTER_URL`（`agent.env` 中），
  因为沙箱是经宿主访问过滤器的）。`A2A_EXTRA_HOSTS`（默认
  `host.docker.internal:host-gateway`）决定 `agent-cloud` 的 `extra_hosts`。在 Compose 下这些键的
  env 文件字面值（包括 `agent.env` 中的 `CLOUD_BIND_HOST` / `CLOUD_PORT`）会被覆盖，请在命令行或
  `.env` 中传值。除此之外不要照搬上游 compose 的 `${KEY:-default}` 默认值块，否则会悄悄把
  `prod` 等 env 文件值覆盖掉。
- `group_add` 默认 `998`，与 `DOCKER_GID`（`agent.env` 中）一致。它是 Compose 插值变量，不是
  env 文件变量。若宿主 Docker socket 属组不同，请在命令行覆盖（见下文）。
- `agenthub-postgres` 用 `agenthub` 作为库名/用户名/口令，以匹配 `agenthub.env` 的 `DATABASE_URL`。
  若修改该 DSN，请同步修改数据库服务。
- `agenthub` 与 `agent-cloud` 共享专用网络 `agent-api`，因此
  `AGENTHUB_DSH_RECLAIM_TARGETS=http://agent-cloud:3000` 可直接解析，且不会把任一应用接入对方的
  数据库网络。不要把 `agenthub` 加到 `agent-net`：`agent-net` 与 `agenthub-data` 都带有 `postgres`
  别名，会让 agenthub 自己的 `DATABASE_URL` 产生歧义。
- dsh 回收 token 以只读方式挂载到 `/run/secrets/agent-cloud-admin-key`，由
  `AGENTHUB_DSH_RECLAIM_TOKEN_FILE` 指向。该文件必须对 agenthub 镜像的 UID `10001` 可读；
  `offline/configure.sh` 会从 `AGENT_CLOUD_API_KEY` 生成它，放在 `0700` 的 `secrets/` 目录中、
  文件模式为 `0644`。`AGENT_CLOUD_API_KEY` 变更后需重新生成，且不要把它提交到仓库。

### `.env` 配置

`.env` 是可选的宿主机级 Compose 插值文件，未被 git 跟踪，也不是 `env_file`：其中的键不会
整体注入容器，只有 `docker-compose.yml` 显式引用 `${...}` 的键才会生效。常用配置：

| 键 | 默认 | 说明 |
| --- | --- | --- |
| `AGENTICOPS_PULL_POLICY` | `always` | 离线环境设为 `never`，使用预导入镜像 |
| `DOCKER_GID` | `998` | 宿主 Docker socket 属组；用 `stat -c '%g' /var/run/docker.sock` 查询 |
| `CLOUD_BIND_HOST` | `127.0.0.1` | `agent-cloud` 直连 API 的宿主地址；默认仅回环，只有另一台主机的反向代理需要直连时才设为 `0.0.0.0`（或其地址） |
| `CLOUD_PORT` | `3000` | `agent-cloud` 直连 API 的宿主端口 |
| `THINKING_FILTER_HOST` | `172.17.0.1` | thinking filter 宿主地址；无认证服务只应绑定 Docker 桥网关，不要设为 `0.0.0.0` |
| `THINKING_FILTER_PORT` | `8787` | thinking filter 宿主端口；改动时同步改 `DSH_THINKING_FILTER_URL`（`agent.env`） |
| `A2A_PUBLIC_URL` | `http://localhost:3000` | Agent Card 上宣告的 `agent-cloud` 地址；agenthub 直连长 A2A 回合时使用栈内地址 `http://agent-cloud:3000` |
| `AGENTHUB_PUBLIC_BASE_URL` | 空 | agenthub 对外地址 |
| `AGENTHUB_COOKIE_SECURE` | `false` | 所有浏览器入口均为 HTTPS 时设为 `true` |
| `AGENTMEM_ALLOWED_ORIGINS` | 空 | agentmem CORS 白名单 |
| `AGENTICOPS_HTTP_PROXY` / `AGENTICOPS_HTTPS_PROXY` | 空 | 注入 `agent-cloud`、`agenthub`、`agentmem` 的出站代理，必须是容器可达地址 |
| `AGENTICOPS_NO_PROXY` | `host.docker.internal,localhost,127.0.0.1,agenthub,agent-cloud,agent-cloud-tls,agentmem,postgres` | 绕过该代理的主机列表；`agent-cloud` 栈内流量须保持直连 |
| `DEMO_WEB_BIND_HOST` / `DEMO_WEB_PORT` | `127.0.0.1` / `8081` | Vue 演示前端（`demo-web`）的宿主绑定地址与端口 |
| `AGENTHUB_API_ORIGIN` | `https://agenthubtest.ariacompute.com` | `demo-web` 在 `/agenthub/*` 同源反代的公网 HTTPS API 域名 |
| `AGENTMEM_API_ORIGIN` | `https://agentmemtest.ariacompute.com` | `demo-web` 在 `/agentmem/*` 同源反代的公网 HTTPS API 域名 |

修改 `.env` 后需要重建对应容器才会生效（`environment:` 在容器创建时读取）：

```bash
docker compose up -d --force-recreate agenthub agent-cloud agentmem
```

验证代理已进入容器，且模型网关可从容器内经代理访问（模型探测依赖这条链路）：

```bash
docker exec agenticops-agenthub-1 env | grep -i proxy
docker exec agenticops-agenthub-1 sh -c 'for i in 1 2 3; do wget -q -O /dev/null --timeout=10 https://gateway.ariacompute.com/v1/models && echo ok || echo fail; done'
```

### 宿主出站转发（WSL2 + Clash）

```bash
mkdir -p ~/.local/bin ~/.config/systemd/user
install -m 0755 host/agenthub-egress-relay.py ~/.local/bin/agenthub-egress-relay.py
install -m 0644 host/agenthub-egress-relay.service ~/.config/systemd/user/agenthub-egress-relay.service
systemctl --user daemon-reload
systemctl --user enable --now agenthub-egress-relay
systemctl --user is-active agenthub-egress-relay
```

脚本以 5 秒连接超时拨号 Clash，连接后必须清掉超时（`upstream.settimeout(None)`）：如果连接超时
留在已建立的 socket 上，空闲超过五秒的 SSE 流（模型思考或工具调用停顿）会被断开，在 agenthub
任务追踪里表现为 `resource_unreachable`。该服务单元会自动重启转发进程（`Restart=always`）。

### 模型网关地址

`agent.env` 中的 `GATEWAY_BASE_URL` 会按 dsh 默认 `deepseek-official` provider 的规则归一化：
先去掉末尾的 `/v1`，再追加 `/anthropic/v1`，除非值本身已以 `/anthropic/v1` 结尾。它应指向
Anthropic 兼容接口根路径，而不是 OpenAI 兼容的 `compatible-mode` 地址。DashScope 使用
`GATEWAY_BASE_URL=https://dashscope.aliyuncs.com/apps/anthropic/v1`；若写成
`https://dashscope.aliyuncs.com/compatible-mode`，实际请求会变成
`/compatible-mode/anthropic/v1/messages` 并在任务追踪中返回 HTTP 404。

### thinking filter 的 max_tokens 上限

dsh 的默认 `deepseek-official` adapter 每次请求都发送 `max_tokens: 256000`。对每模型上限更低的
网关（例如 DashScope 的 `qwen-flash-2025-07-28` 上限为 `32768`）会返回
`INVALID_REQUEST ... Range of max_tokens should be [1, 32768]`。在 `agent.env` 中设置
`DSH_THINKING_FILTER_MAX_TOKENS=32768`，由 thinking filter 代理把超限的值降到此上限；不设置则
保持 dsh 原值。若上游截断 `high` 强度的长思考流（`STREAM_CLOSED`），再设置
`DSH_THINKING_FILTER_REASONING_EFFORT=medium` 缩短思考长度。本地连续跑多用例时，建议设置
`DSH_POOL_DYNAMIC=0`、`DSH_POOL_MAX=16`、`DSH_IDLE_TTL_SEC=120`，避免宿主内存瞬时升高把 dsh
池缩到只剩 1 个 runtime。当模型网关长时间停顿或截断 SSE 流（缺少 `message_stop`，
报 `STREAM_CLOSED`）时，设置 `DSH_THINKING_FILTER_STREAM_RETRIES=3`，由代理先缓冲并重试上游流，
再交给 dsh。

## 启动前准备

1. 安装 Docker Engine 与 Compose v2（`docker compose version`）。WSL2 下若需要 Docker Hub 代理，
   参见 [docker 仓库 README](https://github.com/ariacompute/docker)。
2. 确认宿主端口 `3000`（默认绑定 `127.0.0.1:3000`，见 `CLOUD_BIND_HOST` / `CLOUD_PORT`）、
   thinking filter 的 `172.17.0.1:8787`（或 `THINKING_FILTER_HOST` / `THINKING_FILTER_PORT`）、
   `3500`、`127.0.0.1:8080` 未被占用。Ubuntu 可用 `ss` 检查：

   ```bash
   sudo ss -ltnp '( sport = :3000 or sport = :8787 or sport = :3500 or sport = :8080 )'
   ```

   无输出表示这些端口均未被监听；若输出中出现 `127.0.0.1:8080`，说明该回环端口已被占用。
   这里不包含任何数据库端口：三个库都不发布宿主端口，宿主自带的 PostgreSQL 可以继续占用 `5432`。
3. 创建 skills 目录，并让镜像用户（UID `10001`）可写：

   ```bash
   mkdir -p ~/.ariacompute/skills
   sudo chown -R 10001:10001 ~/.ariacompute/skills
   ```

4. 正式部署前替换 env 文件中的占位值：

   - `agent.env`：`GATEWAY_API_KEY`、`AGENT_CREDENTIAL_MASTER_KEY`、`AGENT_CLOUD_API_KEY`。
   - `agenthub.env`：`AGENTHUB_BOOTSTRAP_ADMIN_PASSWORD`；取消注释并设置
     `AGENTHUB_ENCRYPTION_KEY`（至少 32 字节）与 `AGENTHUB_PUSH_SECRET`（至少 16 字节）。
     `AGENTHUB_ENV=prod` 下缺这些会拒绝启动。要使用 agentmem MCP 演示，还需取消注释并设置
     `AGENTMEM_MCP_TOKEN` 为原始集成 token。
   - `agentmem.env`：`POSTGRES_PASSWORD`、`AGENTMEM_PG_DSN` 中的口令，以及
     `AGENTMEM_AUTH_TOKENS`——用**两条**摘要记录替换占位值（控制台 token 与 `AGENTMEM_MCP_TOKEN`
     的摘要），写法见该文件注释。只留控制台一条时，agenthub 的 MCP connector 会收到 401，演示记录
     也会探测为 `degraded`。

   `offline/configure.sh` 会自动处理这两个 agentmem token：分别生成控制台 token 与 MCP token，
   把两条 SHA-256 摘要写入 `AGENTMEM_AUTH_TOKENS`，并取消注释、在 `agenthub.env` 中写入
   `AGENTMEM_MCP_TOKEN`。手工部署也必须完成同样配置，之后 `deploy-demos.sh start` 才能调用
   agentmem 的 MCP 端点。

   agenthub 的 dsh 回收调度默认在 `agenthub.env` 中启用，并与 `agent-cloud` 使用同一个管理员
   key 鉴权。设置好 `agent.env` 的 `AGENT_CLOUD_API_KEY` 后，需要生成只读 token 文件（agenthub
   以 UID `10001` 运行，因此文件权限必须是 `0644`；目录 `0700` 阻止宿主机其他用户进入）：

   ```bash
   install -d -m 0700 secrets
   (umask 022; sed -n 's/^AGENT_CLOUD_API_KEY=//p' agent.env | head -n1 > secrets/agent-cloud-admin-key)
   chmod 0644 secrets/agent-cloud-admin-key
   ```

   `offline/configure.sh` 会自动生成该文件。Compose 把它只读挂载到 agenthub 内的
   `/run/secrets/agent-cloud-admin-key`；文件缺失时 Compose 会直接报错，而不是在宿主上创建同名
   目录。

   `agenthub.env` 的 `AGENTHUB_COOKIE_SECURE` 不是占位值而是一个选择：所有浏览器入口都是 HTTPS
   域名时保持 `true`；还要在浏览器里登录 `http://<host>:3500` 时设 `false`，因为明文 HTTP 上
   `Secure` Cookie 会被丢弃。本仓库为 `false`，Compose 读取的是 `${AGENTHUB_COOKIE_SECURE:-false}`；
   所有入口都是 HTTPS 时，请在命令行或 `.env` 中传 `AGENTHUB_COOKIE_SECURE=true`。

5. `agent-cloud` 运行时会创建沙箱容器，Compose 不会替你拉这个镜像：

   ```bash
   docker pull ariacompute/agent-dsh-sandbox:latest
   ```

   当前默认的 `AGENT_EGRESS_ENFORCEMENT=off`（配合 `AGENT_ALLOW_UNENFORCED_EGRESS=1`）不需要出网
   sidecar；切到 `proxy` 模式必须提供可达的 `AGENT_EGRESS_PROXY_URL`（缺失或不可达时启动失败），
   切到 `network` 模式还需要拉取 `ariacompute/agent-egress-proxy:latest` 并打 `:local` 标签。浏览器
   镜像仅在配置了 `ARIACOMPUTE_BROWSER_ENGINE` 时才需要。
6. sandbox 的 docker provider 通过 `docker` CLI 调用宿主守护进程，而 agenthub 镜像不带该 CLI。
   启动前把静态 CLI 放进 files 卷（compose 的 `PATH` 已优先指向它）：

   ```bash
   DOCKER_CLI_VERSION=29.10.1
   curl -fsSL "https://download.docker.com/linux/static/stable/x86_64/docker-${DOCKER_CLI_VERSION}.tgz" -o /tmp/docker-cli.tgz
   mkdir -p /opt
   tar -xzf /tmp/docker-cli.tgz -C /opt docker/docker
   docker run --rm \
     -v agenticops_agenthub-files:/data \
     -v /opt/docker:/src/docker:ro \
     debian:bookworm-slim \
     sh -c 'mkdir -p /data/docker-bin && install -m 0755 /src/docker/docker /data/docker-bin/docker && chown 10001:10001 /data/docker-bin /data/docker-bin/docker'
   ```

   `agenticops_agenthub-files` 的实际名称是 `<project>_agenthub-files`，可用 `docker volume ls`
   确认。缺这个 CLI 时启动日志会告警，所有 sandbox / computer 请求都以 `sandbox_unsupported`
   被拒。事后补装可重启 `agenthub` 或调用 `POST /api/sandbox-providers/refresh`，并用
   `docker compose exec agenthub docker info` 确认能连上宿主守护进程（socket 与 `DOCKER_GID`
   已在 compose 中接好）。
7. `agent-cloud` 默认总带 `host.docker.internal:host-gateway` 映射，而 Compose 的
   `A2A_PUBLIC_URL` 默认是 `http://localhost:3000`。若调用方通过宿主网关访问，就把对外地址指向它：

   ```bash
   A2A_PUBLIC_URL=http://host.docker.internal:3000 docker compose up -d --force-recreate
   ```

   `A2A_EXTRA_HOSTS` 可覆盖映射本身（默认 `host.docker.internal:host-gateway`），不要传空值。

## 部署

在本目录执行：

```bash
# 1. 静态检查：服务、镜像、确认没有本地构建
#    Vue 演示前端以预构建产物 web/dist 提交；仅在修改 web/src 时执行
#    `cd web && npm install && npm run build` 刷新。
docker compose config --services
docker compose config --images
docker compose config | grep -nE '^[[:space:]]*build:' || true  # 应无输出

# 2. 拉取最新应用镜像
docker compose pull
docker pull ariacompute/agent-dsh-sandbox:latest

# 3. 生成供 agent-cloud 只读挂载的 dsh 基线 profile seed
rm -rf dsh-plugin-seed dsh-plugins
mkdir -p dsh-plugins dsh-plugin-seed/profiles
docker run --rm --user "$(id -u):$(id -g)" \
  -v "$PWD/dsh-plugin-seed:/seed" \
  --entrypoint /opt/dsh/bin/dsh -e DSH_HOME=/seed/.baseline \
  ariacompute/agent-cloud:latest --profile sdk --dump-default-config >/dev/null
cp -R dsh-plugin-seed/.baseline/profiles/sdk dsh-plugin-seed/profiles/
rm -rf dsh-plugin-seed/.baseline
chmod -R a+rX dsh-plugin-seed dsh-plugins

# 4. 启动全部服务（force-recreate 让 env_file 改动生效）
docker compose up -d --force-recreate

# 若宿主 /var/run/docker.sock 的属组不是 998：
DOCKER_GID=$(stat -c '%g' /var/run/docker.sock) docker compose up -d --force-recreate
```

`AGENTHUB_COOKIE_SECURE` 决定会话 Cookie 是否带 `Secure`，它与 `AGENTHUB_PUBLIC_BASE_URL` 是两件事：
只要还需要从浏览器访问 `http://<host>:3500` 就保持 `false`（浏览器会丢弃明文 HTTP 上的 `Secure`
Cookie，登录会循环跳转），所有浏览器入口都是 HTTPS 时才设 `true`。本仓库为 `false`；Compose 从
shell 或 `.env` 读取该值，不读 `agenthub.env`。

## 内网离线安装

在联网机（已装 Docker Engine 与 Compose v2）上生成离线包，再拷贝到内网机。目标机只要求 Docker 与
Compose，离线包不带 Engine。

```bash
# 联网机，在本目录执行
./offline/build-bundle.sh --arch amd64
# 产物：offline/dist/agenticops-offline-<version>-linux-amd64.tar.gz（以及 .sha256）
```

把两个文件拷到内网机，校验、解包并以 root 安装：

```bash
sha256sum -c agenticops-offline-<version>-linux-amd64.tar.gz.sha256
tar xzf agenticops-offline-<version>-linux-amd64.tar.gz
cd agenticops-offline-<version>-linux-amd64
sudo ./install.sh
```

`install.sh` 会校验 `SHA256SUMS`、CPU 架构、Docker/Compose 版本、磁盘余量与已发布端口；导入
`images/images.tar` 并按 `images/manifest.tsv` 校验每个镜像 ID；把本 compose 文件与三份 env 文件复制到
`/opt/agenticops`；写入 `.env`（`AGENTICOPS_PULL_POLICY=never`、探测到的 `DOCKER_GID`、
`THINKING_FILTER_HOST` / `THINKING_FILTER_PORT`、对外 URL）；把静态 `docker` CLI 注入
`agenticops_agenthub-files` 卷；最后用
`docker compose up -d --force-recreate` 启动并轮询三个 `/healthz`。

常用参数：`--dir <path>`（默认 `/opt/agenticops`）、`--config-dir <path>`（使用预先准备好的 env）、
`--set KEY=VALUE`（可重复）、`--non-interactive`、`--skip-start`、`--skip-verify`、
`--skip-port-check`、`--dry-run`、`--upgrade`。自动生成的密钥只打印一次。之后可用
`sudo /opt/agenticops/configure.sh --dir /opt/agenticops` 重新配置。

离线升级：解包新版本包后执行 `sudo ./install.sh --upgrade`，保留现有 env 文件，重新导入镜像并重建容器。

限制：离线包架构必须与目标机一致；`GATEWAY_BASE_URL` 与 `ARIA_WEB_SEARCH_URL` 要指向内网服务
（公网网关在内网不可达）；最小包不含浏览器与 egress-proxy 镜像；内网 TLS CA 需要自行给 `agent-cloud`
增加 `DSH_CA_CERT` 挂载；`deploy-demos.sh` 依赖 npm/pip/git 下载，不属于离线路径。

### 外部 dsh 插件与 agentskill 技能

`build-bundle.sh` 会自动发现 `../agent/vendor/dsh-plugins` 中的本地 `dsh` 插件包（`../agent/dist/dsh-plugin-seed`
中已有的 golden seed 优先）以及 `../agentskill` 仓库；可通过 `--dsh-plugins-dir`、
`--dsh-plugin-seed`、`--dsh-plugin-specs`、`--dsh-plugin-pnpm`、`--agentskill-dir` 覆盖，
或用 `--skip-dsh-plugins` / `--skip-agentskill` 跳过。

`file:` 插件包的 golden `profiles/sdk` seed 在**联网构建机**上通过 `ariacompute/agent-cloud:latest`
镜像（内置 `dsh` 与 `offline_bundle.py`）以 `--network none` 预装；`--dsh-plugin-specs` 中的
registry spec 需要网络与 pnpm（`--dsh-plugin-pnpm` / `DSH_PRIMARY_RUNTIME`）。即使没有插件，
离线包也会附带一份基线 seed。`install.sh` 将 `dsh-plugins/` 与 `dsh-plugin-seed/` 安装到
`/opt/agenticops`，以只读方式挂载到 `agent-cloud` 的 `/opt/dsh-plugins` 与 `DSH_PLUGIN_SEED`；
启动时直接加载 seed，无需运行时 pnpm 或网络（ADR-0030、`agent/docs/intranet-deployment.md` §3b）。

`agentskill/skills` 会同时写入 `~/.ariacompute/skills`（agent 的 `AGENT_RSI_SKILLS_DIR`）和
`agenticops_agenthub-files` 卷的 `/var/lib/agenthub/files/agentskill/skills`，并把
`agentskill/registry` 与 `agentskill-register.sh` 复制到 `/opt/agenticops`。如需在内网把技能
注册进 agenthub，设置 `AGENTHUB_EMAIL`/`AGENTHUB_PASSWORD`（或 `AGENTHUB_API_KEY`）后执行：

```bash
sudo /opt/agenticops/agentskill-register.sh --dry-run
sudo /opt/agenticops/agentskill-register.sh
```

## 验证

```bash
docker compose ps
curl -fsS http://127.0.0.1:3000/healthz
curl -fsS http://127.0.0.1:3500/healthz
curl -fsS http://127.0.0.1:8080/healthz
curl -fsS http://127.0.0.1:8081/healthz
```

预期结果：

- `agent-cloud`、`agenthub`、`agentmem`、`demo-web` 与三个数据库服务均为 `running`（且 `healthy`）。
- `agenthub-files-init` 显示 `Exited (0)`，这是一次性初始化容器的正常状态。
- 四条 `curl` 都成功返回（HTTP 200，响应体可能为空、为健康检查 JSON，或 `demo-web` 的 `ok`）。

可选的深度探测：

```bash
curl -fsS -H "Authorization: Bearer $AGENT_CLOUD_API_KEY" http://127.0.0.1:3000/v1/governance/status
curl -fsS http://127.0.0.1:3000/.well-known/agent-card.json
```

`AGENT_CLOUD_API_KEY` 即 `agent.env` 中设置的值；该值非空时所有 `/v1/*` 请求都必须携带
`Authorization: Bearer <key>`，否则裸 `curl` 会得到 `401`，`-f` 会把它变成退出码 `22`。可先导出：
`export AGENT_CLOUD_API_KEY=$(grep -E '^AGENT_CLOUD_API_KEY=' agent.env | cut -d= -f2-)`。

查看日志：

```bash
docker compose logs -f agent-cloud agenthub agentmem
```

## 示例 demo

`deploy-demos.sh` 是宿主机上的一键脚本：部署 CLI / MCP / Skill / A2A Agent 各一个 demo，然后通过 agenthub API 注册六条资源。它**不修改** `docker-compose.yml`、任何 `.env` 或其它配置文件；skill 目录在运行期被复制进已有的 `agenthub-files` 卷，供容器内 agenthub 读取。

```bash
export AGENTHUB_EXAMPLE_API_KEY='<网关 key>'  # 也可在 agenthub.env 中设置；不会回显
# 可选：--model-id <id> 与 --api-base <url> 覆盖 env / agenthub.env 中的值。
./deploy-demos.sh --dry-run  # 只打印解析后的计划
./deploy-demos.sh start
./deploy-demos.sh status
./deploy-demos.sh smoke
./deploy-demos.sh stop  # 只停本地 demo，保留注册记录
```

前置条件：compose 栈已运行；宿主机有 `git`、`npx`、`python3`、`curl` 和 `docker`。脚本已自包含——四个部署流程和六条资源 payload 都写在脚本里。可用 `AGENTHUB_SESSION_TOKEN` 跳过 API 登录；`--agenttest-url` 覆盖远端 agent 地址，`--agenttest-card-url` 覆盖 `/probe` 在 `agenthub` 容器内抓取的卡片地址。google-adk gateway agent 用 `--model-id`、`--api-base` 和 `--api-key` 配置；前两项还从环境变量或 `agenthub.env` 读取 `AGENTHUB_EXAMPLE_MODEL_ID`、`AGENTHUB_EXAMPLE_API_BASE`，优先级为 flag > 导出变量 > 文件。LiteLLM provider 前缀固定为 `openai/`，模型配置只保留 `AGENTHUB_EXAMPLE_MODEL_ID`。`--api-base` 必须带版本路径（例如 `https://dashscope.aliyuncs.com/compatible-mode/v1`）：LiteLLM 会追加 `/chat/completions`，裸域名根路径会返回 404。key 也遵循同样优先级（`--api-key` > 导出变量 > `agenthub.env`），但不落盘、不回显。agent 运行在宿主机上并继承宿主 shell 的 `HTTP(S)_PROXY`；脚本会把网关主机追加到 agent 进程的 `NO_PROXY`/`no_proxy`，使 LiteLLM 的 aiohttp 客户端直连网关，不再经宿主回环代理做 CONNECT 隧道（该隧道会重置 TLS 握手，报 `litellm.InternalServerError ... OpenAIException - Connection error`）。设置 `AGENT_GATEWAY_NO_PROXY=0` 可恢复对网关走代理。

| 类型 | 本地 demo | 注册端点 |
| --- | --- | --- |
| CLI | `echo`（sandbox 镜像自带的 coreutils 二进制，且在服务端 allowlist 内） | 无端点；命令 `echo` |
| MCP | filesystem 桥接，监听 `0.0.0.0:8002` | `http://host.docker.internal:8002/mcp/filesystem`，并配同名 `egress_allowlist` |
| Skill | `anthropics-pdf`，检出到 `$HOME/.local/share/agenticops-demos/skills` | `file:///var/lib/agenthub/files/demo-skills/pdf`（运行期用 `docker cp` 写入既有卷） |
| Agent | google-adk gateway 变体，监听 `0.0.0.0:8001` | `http://host.docker.internal:8001`，Agent Card 广告为 `http://host.docker.internal:8001/.well-known/agent-card.json` |
| Agent（远端） | **无** —— `agenttest` 已部署在别处 | `https://agenttest.ariacompute.com`；A2A 调用走卡片里的公网地址，但 `/probe` 在 `agenthub` 容器内抓取 `http://host.docker.internal:3000/.well-known/agent-card.json`（可用 `--agenttest-card-url` 覆盖），使探针不依赖公网 tunnel |
| MCP（知识库） | **无** —— 直连同栈的 agentmem | `http://agentmem:8080/mcp`（`agenticops-demo-mcp-agentmem`，18 个读写工具，Bearer 凭据只留在 agenthub 进程环境） |

六条记录的 namespace 均为 `agenticops-demo`，id 分别是 `agenticops-demo-cli-echo`、`agenticops-demo-mcp-filesystem`、`agenticops-demo-skill-anthropics-pdf`、`agenticops-demo-agent-google-adk`、`agenticops-demo-agenttest` 和 `agenticops-demo-mcp-agentmem`。重复执行 `start` 会就地更新（先 POST，遇到已存在再 PUT），并删除旧的 `agenticops-demo-cli-modelscope` 记录（若存在）；`start` 只在四个本地 demo 全部成功后才注册；`stop` 不会注销记录。

注意：`0.0.0.0` 只是为了让容器经宿主网关访问，局域网也能连到，请加防火墙限制。网关 key 只通过 `--api-key`、导出的 `AGENTHUB_EXAMPLE_API_KEY` 或 `agenthub.env` 传给 agent 进程，不落盘；命令行形式的 key 在 `ps` 中可见。skill 副本在具名卷里，容器重启仍有效；卷被删除后需要重新创建。`agenttest` 仅注册、不部署：脚本不会重建 tunnel。它的 `/probe` 默认抓取栈内 agent-cloud 的本地卡片（`--agenttest-card-url` 可覆盖），因此健康检查不依赖公网 tunnel——只有真正的 A2A 调用才会，因为卡片里公布的是公网地址。脚本自己的连通性检查在宿主上针对该公网地址运行，而 `/probe` 在 `agenthub` 容器内针对本地卡片运行，两者刻意测量不同对象：`warning: ... card is not reachable` 只表示 tunnel 异常时 A2A 调用可能失败，并不代表 probe 会 unhealthy。probe 返回 `resource_unreachable` 表示容器没从配置的卡片地址拿到 HTTP 应答；使用默认本地卡片时，指向的是 agent-cloud 自身。CLI 的 probe 在默认 sandbox 镜像里执行 `echo`，预期为 healthy。首次启动的 npx / pip / git clone 下载可能需要几分钟。

## 通过 A2A 访问 agentmem 知识 MCP

`agenticops-demo-mcp-agentmem` 资源通过 agenthub 的 MCP connector 暴露 agentmem 的全部 18 个工具
（13 个读、5 个写）。经 agenthub A2A 调用的 agent 会从
`message.metadata["agenthub.distribution"]["mcp"]` 收到绑定，再以 `hub__<resource>__<tool>`
调用工具；agenthub 把它们解析成显式的 `mcpTool`/`mcpArgs` 调用：

```text
caller → agenthub /a2a (resourceId=agenttest)
       → agent-cloud /a2a (MCP binding in message.metadata["agenthub.distribution"])
       → agent tool hub__<agentmem>__<tool>
       → agenthub /a2a (metadata.mcpTool / mcpArgs)
       → agenthub MCP connector → http://agentmem:8080/mcp (Bearer)
```

网络与凭据：

- Compose 把 `agentmem` 加入 `agenthub-edge`，因此 agenthub 通过 Docker DNS
  `agentmem:8080` 访问 MCP；资源的 `egress_allowlist` 放行该主机名。agent 位于不同网络，
  通过 `host.docker.internal:3500` 回连 agenthub。
- `agenthub.env` 的 `AGENTMEM_MCP_TOKEN` 是 agenthub 集成用的原始 token（仓库模板中该行默认
  注释）；`agentmem.env` 的 `AGENTMEM_AUTH_TOKENS` 只保存摘要。该数组需要**两条**记录：控制台
  token 与 `AGENTMEM_MCP_TOKEN` 的摘要，且两条都使用 `subject: "console"`。`offline/configure.sh`
  会分别生成两个随机 token、写入两条摘要，并取消注释且在 `agenthub.env` 中设置
  `AGENTMEM_MCP_TOKEN`，之后 `deploy-demos.sh start` 无需手工改 token 即可工作。手工配置时需补上
  第二条摘要，例如 `printf %s 'agentmem-agenticops-local-token' | sha256sum` =
  `7500959ca0ef47bda2ec407bef7a25e62546a032a43982b94e020d9f5bd7b709`。只留控制台一条时，
  agenthub 的 MCP connector 会被 `agentmem:8080/mcp` 返回 401，该记录的 probe 变成 `degraded`。
  两条记录都使用 `subject: "console"`，所以 agent 写入的 private 知识控制台可读，控制台写入的
  private 知识 agent 也可读。token 变更时对应摘要也要重新生成。
- `deploy-demos.sh` 创建带 `resources:read` / `tasks:read` / `tasks:write` 的 agenthub API
  key，给该 key 的用户授予 `agenticops-demo-mcp-agentmem` 的写级授权（否则受限资源对 key
  表现为 404，agent 发现不到任何工具），并写入 agent-cloud 内的
  `/app/.aria/credentials/agenthub.key`。agent 按需读取，无需重启。`agenttest` 记录通过
  `credential_env=AGENT_REAL_A2A_KEY` 把 agent 的 A2A key 留在 agenthub 进程环境里。

写操作走 agent 的审批 seam：`read_only` 不注册写工具，更严格的预设会让任务停在
`input-required` 等待批准，`danger_full_access` 立即放行。可用
`GET /api/resources/agenticops-demo-mcp-agentmem/mcp/tools` 核对实际暴露的工具（写工具需要
`AGENTMEM_MCP_WRITE=true`）。

## Ubuntu 故障模拟与根因分析用例

`ubuntu-rca/` 提供可复现的 Ubuntu 故障注入靶机与 14 个根因分析用例。
`catalog.json` 是唯一事实源，同时派生静态 OKF 知识节点
（`demo/agentmem-bundle/ubuntu-*.md`）、A2A 用例（`ubuntu-rca/cases/*.json`）
与靶机注入规格。agentskill 的四份手册（`fault-scoping`、`joint-diagnosis`、
`report-draft`、`knowledge-qa`）原样复用；故障注入与遥测入库由测试框架完成，
根因分析侧只使用 AgentMem 的 7 个只读 MCP 工具。

| 类别 | 场景 |
| --- | --- |
| CPU 与负载 | `ubuntu-cpu-load`、`ubuntu-cpu-softirq` |
| 内存与 OOM | `ubuntu-mem-oom`、`ubuntu-mem-swap` |
| 磁盘与 I/O | `ubuntu-disk-full`、`ubuntu-disk-inode`、`ubuntu-io-iowait` |
| 网络与服务 | `ubuntu-net-ports`、`ubuntu-sys-systemd` |
| 系统软件 | `ubuntu-sw-db`、`ubuntu-sw-mq`、`ubuntu-sw-web`、`ubuntu-sw-container`、`ubuntu-sw-local-app` |

生成/校验静态语料，并针对已播种的语料运行用例：

```bash
python3 ubuntu-rca/generate.py
python3 ubuntu-rca/generate.py --check
./deploy-demos.sh start
AGENTHUB_SKILL_AGENT=agenttest ./offline/agentskill-register.sh
./ubuntu-rca/run.sh --static --case ubuntu-cpu-load
```

live 模式会在独立 Docker 网桥（`agenticops-ubuntu-rca-net`，绝不加入
`agenthub-edge`）上构建并启动隔离的 `ubuntu:22.04` 靶机，限制为 2 CPU /
1 GiB 内存 / 256 进程，无需宿主 sudo，默认不使用 privileged 模式。每个用例依次
注入故障、采集真实 `/proc`、`df`、`iostat`、`ss`、`syslog` 与应用遥测，经
agentmem HTTP 写接口入库，再以 `resourceId=agenticops-demo-agenttest` 调用
`POST /a2a`，断言四要素根因契约与证据引用，最后清理故障并清除 live 节点：

```bash
./ubuntu-rca/simulate.sh start
./ubuntu-rca/simulate.sh status
./ubuntu-rca/run.sh --live --case ubuntu-cpu-load
./ubuntu-rca/run.sh --live --category disk
./ubuntu-rca/run.sh --live --all
./ubuntu-rca/collect.py --purge <run-id>
./ubuntu-rca/simulate.sh stop
```

执行前可用 `--dry-run` 预览，`--stream` 切换 `message/stream`（SSE），
`--report <path>` 输出 JSON 报告，`--keep-evidence` 保留遥测与 agentmem 节点。
`simulate.sh --allow-caps` 为 loop 挂载、swap 与流量控制场景开启
`CAP_SYS_ADMIN` / `CAP_NET_ADMIN`；在禁止 loop 挂载的 WSL2 上，磁盘与 inode
场景使用有界的用户态回退，同样产出 ENOSPC 证据且不会写满宿主磁盘。
`agenttest` 仅注册、不在本地部署，live A2A 使用栈内卡片地址
（`A2A_PUBLIC_URL=http://agent-cloud:3000`，并加入 `egress_allowlist`）、
`AGENT_REAL_A2A_KEY` 与模型网关 key。长耗时的同步 `message/send` 若走公网
Cloudflare 隧道会在约 120 秒被截断并报 `-32007 resource_unreachable`，
因此卡片宣告地址应保持栈内。

## 服务器拓扑图示例

`server-topology/` 提供通用机房拓扑示例：2 台核心交换机、4 台接入交换机、4 个机架、
8 台物理服务器和 6 个业务服务（24 节点、37 边）。`server-topology/catalog.json` 是单一事实源，
同时派生三份使用相同概念 ID（`topology/...`）与类型化关系的产物：

- `demo/agentmem-bundle/topology/*.md` 中的 OKF 图谱文档（含附带 Mermaid flowchart 的 `topology/overview.md`），由 `deploy-demos.sh start` 播种进 agentmem；
- `server-topology/server-topology.svg` 与 `server-topology/server-topology.html`，黑白灰单色分层可视化（核心 → 接入 → 机架 → 服务器 → 服务），点击节点可查看属性；
- `demo-web` 向 Vue 演示前端提供的 `/topology/catalog.json`。

`demo/agentmem-bundle/ontology.md` 与 `ubuntu-rca/generate.py`（`NODE_TYPES` / `EDGE_TYPES`，drift
守卫位于 `ubuntu-rca/generate.py:407`）声明节点类型 `switch`、`rack`、`server`、`service`，以及
边类型 `uplinks_to`（switch→switch）、`connected_to`（switch→server）、`mounted_in`
（server→rack）、`hosts`（server→service）、`depends_on`（service→service）。`deploy-demos.sh`
播种后会校验 `核心交换机 接入交换机 机架 服务器 拓扑` 的可回答性。

```bash
python3 server-topology/generate.py
python3 server-topology/generate.py --check
python3 ubuntu-rca/generate.py --check
./deploy-demos.sh start
```

在 `https://agentmemtest.ariacompute.com/?view=graph` 查看图谱，或打开
`server-topology/server-topology.html` / `server-topology/server-topology.svg` 查看分层绘图。
本机也可访问 `http://127.0.0.1:8080/?view=graph`。

## Web 演示前端

`web/` 是 Vue 3 + Vite 演示控制台，风格对齐 `agenthub/web`（黑白灰单色、复用 Aria Compute
`BrandMark` 页面 logo 与 `favicon.svg` / `favicon-dark.svg` 浏览器 tab logo）。它由 `demo-web`
（`nginx:alpine`）托管已提交到仓库的预构建产物 `web/dist`，不在本地构建镜像，并通过
Cloudflare Tunnel 以 `https://agenticops.ariacompute.com` 对外发布。

- **AgentHub 对话**：通过 `POST /api/auth/login`（或 `ahk_` API Key）登录，从 `GET /api/resources` 选择资源，再用 `POST /a2a` `message/stream`（SSE；内联 base64 文件 part，请求体上限 1 MiB，原始文件约 ~700 KiB）一次发送提示词与文件附件。大文件可先用 `POST /api/files` 上传并在提示词中引用文件 ID。

  文件附件有两种，生命周期彼此独立。通过 `POST /api/files` 上传的**共享文件**由 `shared_files`（元数据）与 `agenthub-files` 卷（`AGENTHUB_FILES_STORE=local`，`/var/lib/agenthub/files`）保存，只在显式调用 `DELETE /api/files/{id}` 时删除（先删行再删字节），没有 TTL。A2A `file` part（内联 base64 或本地 `/api/files/{id}` 引用）被 `agent-cloud` 解码后，`SandboxTransport::stage_files` 把它打成 tar 上传到会话卷 `/aria/session/cwd`（在 `prompt` 之前），形成**沙箱暂存副本**。agenthub 的 dsh 回收调度（`AGENTHUB_DSH_RECLAIM_INTERVAL_SEC=60`）与 `agent-cloud` 的本地扫描（`DSH_RECLAIM_INTERVAL_SEC=300`）只销毁带标签的会话容器与会话卷：暂存副本随沙箱一起清理，agenthub 中的原始共享文件仍会保留。
- **AgentMem 拓扑图**：加载 `/topology/catalog.json` 并渲染分层 SVG，使用页面输入的 Bearer token 经 `PUT /v1/graph/node` 与 `POST /v1/graph/edges` 写入节点/边。写入分两阶段（先全部节点、再按起点聚合边）以避免 `dangling_edge` 告警，并回读 `GET /v1/graph`、`/v1/graph/node` 与 `/v1/graph/neighbors`。

两个公网 API 域名均不下发 CORS 头（agentmem 对非白名单 Origin 还会返回 `403 origin not allowed`），
因此 `demo-web` 在清空 `Origin` 后将 `/agenthub/*` 同源反代至 `https://agenthubtest.ariacompute.com`，
将 `/agentmem/*` 反代至 `https://agentmemtest.ariacompute.com`。凭据只存于浏览器 `sessionStorage`，
不会写入 `web/dist`。

```bash
cd web
npm install
npm run build  # 仅在修改 web/src 时刷新 web/dist
npm run dev    # 本地开发 http://127.0.0.1:5173
```

本地打开 `http://127.0.0.1:8081/`（配置 Cloudflare Tunnel 后访问
`https://agenticops.ariacompute.com/`）。演示使用 `message/stream`（SSE）发送 A2A 请求，
响应头立即返回，长耗时任务不会触发 Cloudflare 100s 源站超时（`HTTP 524`）；
`demo-web` 保持 `proxy_buffering off` 并设置 3600s 读取超时。

## 使用 Cloudflare Tunnel 内网穿透

[cloudflared](https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/)
只向 Cloudflare 发起出站连接，AgenticOps 主机因此无需公网 IP、入站端口或防火墙放行。TLS 由
Cloudflare 终止，并按 Host 把请求转发到内网 `3500`（agenthub）、`3000`（agent-cloud）或
`8080`（agentmem），与下面的 tailscale 方案一致；未配置 Cloudflare Access 时边缘不做应用鉴权，
鉴权仍由各服务自己负责。

| 公网域名 | 本地上游 |
| --- | --- |
| `agenthubtest.ariacompute.com` | `http://127.0.0.1:3500` |
| `agenttest.ariacompute.com` | `http://127.0.0.1:3000` |
| `agentmemtest.ariacompute.com` | `http://127.0.0.1:8080` |
| `agenticops.ariacompute.com` | `http://127.0.0.1:8081` |

1. 在 **AgenticOps 主机**上安装 `cloudflared`。主机只需能出站访问 Cloudflare（隧道的
   UDP/TCP `7844`）：

```bash
curl -fsSLO https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-amd64.deb
sudo dpkg -i cloudflared-linux-amd64.deb
cloudflared --version
```

2. 登录 `ariacompute.com` 所在的 Cloudflare 账户、创建隧道并创建三条 DNS 记录。`tunnel route dns`
   会写入指向 `<TUNNEL-UUID>.cfargotunnel.com` 的代理 `CNAME`，因此需先删除这些域名上已有的
   `A`/`AAAA`/`CNAME` 记录。`tunnel login` 会打开浏览器；无图形界面的主机可在完成登录的机器上
   复制 `~/.cloudflared/cert.pem`。

```bash
cloudflared tunnel login
cloudflared tunnel create agenticops
cloudflared tunnel route dns agenticops agenthubtest.ariacompute.com
cloudflared tunnel route dns agenticops agenttest.ariacompute.com
cloudflared tunnel route dns agenticops agentmemtest.ariacompute.com
cloudflared tunnel route dns agenticops agenticops.ariacompute.com
```

`tunnel create` 会打印隧道 UUID，并写出 `~/.cloudflared/<TUNNEL-UUID>.json`，下一步两处都要用到。

3. 写入 `/etc/cloudflared/config.yml`。ingress 自上而下匹配，末尾的 `http_status: 404` 兜底规则
   必须保留，缺少时 `cloudflared` 会拒绝启动：

```yaml
tunnel: <TUNNEL-UUID>
credentials-file: /etc/cloudflared/<TUNNEL-UUID>.json
ingress:
  - hostname: agenthubtest.ariacompute.com
    service: http://127.0.0.1:3500
  - hostname: agenttest.ariacompute.com
    service: http://127.0.0.1:3000
  - hostname: agentmemtest.ariacompute.com
    service: http://127.0.0.1:8080
  - hostname: agenticops.ariacompute.com
    service: http://127.0.0.1:8081
  - service: http_status:404
```

```bash
sudo mkdir -p /etc/cloudflared
sudo cp ~/.cloudflared/<TUNNEL-UUID>.json ~/.cloudflared/cert.pem /etc/cloudflared/
sudo chmod 0600 /etc/cloudflared/<TUNNEL-UUID>.json /etc/cloudflared/cert.pem
sudo cloudflared --config /etc/cloudflared/config.yml service install
```

4. 启动服务并查看日志：

```bash
sudo systemctl enable --now cloudflared
sudo journalctl -u cloudflared -f
```

日志出现 `Registered tunnel connection` 说明隧道已就绪；修改 `/etc/cloudflared/config.yml` 后执行
`sudo systemctl restart cloudflared`。WSL2 主机请额外按本节下方「WSL2：修复外部访问间歇失败」设置
传输协议：默认的 QUIC/UDP 在 WSL2 网络下容易反复掉线。

5. 让容器栈使用对外域名并重建，使会话 Cookie、`A2A` 卡片与 CORS 使用 HTTPS 域名。这四个值由
   Compose 插值提供，请在命令行（或未跟踪的 `.env`）中传，env 文件里的字面值在 Compose
   下会被覆盖。TLS 在 Cloudflare 边缘终止，浏览器访问该域名时已经是 HTTPS：只从隧道入口访问就用
   `AGENTHUB_COOKIE_SECURE=true`；只有当还要保留浏览器对宿主 `http://<host>:3500` 的访问时才用
   `false`：

```bash
DOCKER_GID=$(stat -c '%g' /var/run/docker.sock) \
A2A_PUBLIC_URL=https://agenttest.ariacompute.com \
AGENTHUB_PUBLIC_BASE_URL=https://agenthubtest.ariacompute.com \
AGENTHUB_COOKIE_SECURE=true \
AGENTMEM_ALLOWED_ORIGINS=https://agentmemtest.ariacompute.com \
  docker compose up -d --force-recreate
```

`A2A_EXTRA_HOSTS` 保持不设置即可：文档中的隧道路径不会解析宿主网关，默认的
`host.docker.internal:host-gateway` 映射只是闲置（Compose 不接受空值）。

6. 打开 `https://agentmemtest.ariacompute.com/`，进入 **API 文档**，展开任意接口，把
   `configure.sh`（安装后位于 `/opt/agenticops/configure.sh`，源码目录为 `offline/configure.sh`）
   生成时打印的 `agentmem API token` 粘贴到 **Access token**。图谱与备份页自身没有令牌输入框，
   它们复用这个会话令牌；令牌只存在当前标签页的 `sessionStorage`（键 `agentmem.token`），
   关闭标签页或换域名都需要重新输入。若令牌丢失，重新执行
   `sudo /opt/agenticops/configure.sh --dir /opt/agenticops --regenerate-secrets` 并保存新打印的令牌
   （旧令牌随即失效）。
   不要给该域名开启 Cloudflare Access 的 Cookie 鉴权：控制台请求使用 `credentials: 'omit'`，
   且 agentmem 只认 `Authorization: Bearer`，不会读取 CF 身份头。

7. 从公网验证三个域名（`/v1/governance/status` 需要 `agent.env` 中的 `AGENT_CLOUD_API_KEY`）：

```bash
curl -fsS https://agenthubtest.ariacompute.com/healthz
curl -fsS -H "Authorization: Bearer $AGENT_CLOUD_API_KEY" https://agenttest.ariacompute.com/v1/governance/status
curl -fsS https://agentmemtest.ariacompute.com/healthz
curl -fsS https://agenticops.ariacompute.com/healthz
```

然后访问 `https://agenthubtest.ariacompute.com/`、`https://agentmemtest.ariacompute.com/` 与
`https://agenticops.ariacompute.com/`（Vue 演示前端）。

### WSL2：修复外部访问间歇失败

在 WSL2 上，`cloudflared` 默认的 QUIC 传输（UDP `7844`）会被宿主网络/NAT 打断：日志里每隔几秒到
几分钟出现 `write udp [::]:...-><CF edge>:7844: sendmsg: network is unreachable`，4 条隧道连接轮流
断开/重连，请求正好落在重连窗口时浏览器就会间歇性报访问失败，而本地服务始终健康。WSL2 的
IPv6（例如 `deprecated` 的 `240e:` 地址）同样不可靠，因此同时固定走 IPv4 边缘节点。

1. 先确认是不是这个问题：

```bash
sudo journalctl -u cloudflared --since "2 hours ago" --no-pager | grep -c "network is unreachable"
sudo journalctl -u cloudflared --no-pager | grep "Registered tunnel connection" | tail -4
```

计数远大于 0、且注册行里是 `protocol=quic`，即为 QUIC/UDP 掉线。本地来源可用
`curl --noproxy '*' http://127.0.0.1:3500/healthz`（`8080`、`3000` 同理）确认服务本身正常：
宿主 shell 里的 `HTTP_PROXY`（例如 Clash 的 `http://127.0.0.1:7897`）会让不带 `--noproxy '*'`
的 curl 对回环地址返回 502，那是代理造成的假象。

2. 备份后，在第 3 步的 `/etc/cloudflared/config.yml` 顶部加两行，强制 HTTP/2 over TCP 并固定走 IPv4
   边缘节点：

```bash
sudo cp /etc/cloudflared/config.yml /etc/cloudflared/config.yml.bak
```

```yaml
protocol: http2
edge-ip-version: "4"
tunnel: <TUNNEL-UUID>
credentials-file: /etc/cloudflared/<TUNNEL-UUID>.json
ingress:
  - hostname: agenthubtest.ariacompute.com
    service: http://127.0.0.1:3500
  - hostname: agenttest.ariacompute.com
    service: http://127.0.0.1:3000
  - hostname: agentmemtest.ariacompute.com
    service: http://127.0.0.1:8080
  - service: http_status:404
```

`edge-ip-version` 必须写成带引号的 `"4"`，写成裸 `4` 会报 `expected string found int`。
ingress 的 `127.0.0.1` 不用改：`cloudflared` 和容器栈同在 WSL2 内，回环地址就是正确上游，
agentmem 只监听 `127.0.0.1:8080` 也不是问题。切换前确认 TCP `7844` 出站可达，例如
`timeout 5 bash -c 'cat < /dev/null > /dev/tcp/198.41.200.43/7844'`。

3. 重启并验证：

```bash
sudo systemctl restart cloudflared
sudo journalctl -u cloudflared -f
```

日志应出现 4 条 `Registered tunnel connection ... protocol=http2`，且不再有
`network is unreachable`。随后从公网连续压测，全部返回 `200` 才算修复：

```bash
for i in $(seq 1 30); do
  printf "%s " "$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 https://agenthubtest.ariacompute.com/healthz)"
  printf "%s\n" "$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 https://agentmemtest.ariacompute.com/healthz)"
done
```

10 分钟后确认错误归零：

```bash
sudo journalctl -u cloudflared --since "10 min ago" | grep -c "network is unreachable"
```

如需回滚：`sudo cp /etc/cloudflared/config.yml.bak /etc/cloudflared/config.yml && sudo systemctl restart cloudflared`。

## 使用 tailcat 内网穿透

[aria-tailcat](https://github.com/ariacompute/tailcat) 在 AgenticOps 主机上部署
[tailcat](https://github.com/tailscale/tailcat) 的服务端，并打印一个 `tcp...` 地址。任意能访问 DERP 的
机器上的对端通过该地址连接，即可直接访问内网 AgenticOps 服务——不需要公网 IP、公网主机或入站防火墙
规则。tailcat 本身只是 L4 的 WireGuard/DERP 隧道，不提供 HTTPS、域名路由或 TLS 终止。

1. 在 **AgenticOps 主机**上安装 launcher 并转发服务端口。以下以 `agenthub` 的 `3500` 端口为例：

```bash
sudo dpkg -i aria-tailcat_*.deb
sudo apt-get install -f
sudoedit /etc/aria-tailcat/config.yaml
```

```yaml
serve:
  mode: forward
  forward: "3500"
  full_address: true
  allow: []
  psk: true
```

```bash
sudo systemctl enable --now aria-tailcat
sudo journalctl -u aria-tailcat -f
```

在日志中找到 `aria-tailcat: serving tailcat address: tcp...`，原样复制该地址。如需暴露 `3000`
（agent-cloud）或 `8080`（agentmem），重复上述步骤即可；`8080` 只绑定在 `127.0.0.1`，因此 `serve`
必须与 AgenticOps 运行在同一台主机上。

2. 在**访问端机器**上安装上游 `tailcat` CLI（按需把 `linux_amd64` 换成 `linux_arm64` / `linux_armv7`，
   见[安装说明](https://github.com/tailscale/tailcat/blob/main/INSTALL.md)）：

```bash
TAILCAT_VERSION=0.8.0
ARCH=amd64
curl -fsSLO "https://github.com/tailscale/tailcat/releases/download/v${TAILCAT_VERSION}/tailcat_${TAILCAT_VERSION}_linux_${ARCH}.tar.gz"
tar -xzf "tailcat_${TAILCAT_VERSION}_linux_${ARCH}.tar.gz"
sudo install -m 0755 tailcat /usr/local/bin/tailcat
tailcat version
```

然后通过隧道打开本地监听并保持运行：

```bash
tailcat ping --timeout=15s <tcp-address>
tailcat forward <tcp-address> 18080:3500
curl -fsS http://127.0.0.1:18080/healthz
```

访问 `http://127.0.0.1:18080/`；仓库出厂的 `AGENTHUB_COOKIE_SECURE=false` 会让会话 Cookie 在明文
HTTP 上照常可用，因此通过这个端口登录无需额外设置（见下方说明）。`tailcat forward` 默认绑定
`127.0.0.1`，因此不会暴露给本地网络。

3. 若访问端机器的反向代理对外提供转发端口，把容器栈指向该代理实际服务的源。这四个值由 Compose 插值
   提供，请在命令行（或未跟踪的 `.env`）中传，env 文件字面值会被覆盖。请把下面的域名换成
   代理实际服务的域名：

```bash
DOCKER_GID=$(stat -c '%g' /var/run/docker.sock) \
A2A_PUBLIC_URL=https://agenttest.ariacompute.com \
AGENTHUB_PUBLIC_BASE_URL=https://agenthubtest.ariacompute.com \
AGENTHUB_COOKIE_SECURE=true \
AGENTMEM_ALLOWED_ORIGINS=https://agentmemtest.ariacompute.com \
  docker compose up -d --force-recreate
```

只有代理终止 TLS 时才设 `AGENTHUB_COOKIE_SECURE=true`；若是明文 HTTP 代理，改用 `http://`
源并设 `AGENTHUB_COOKIE_SECURE=false`。直接浏览转发的 `http://127.0.0.1:18080` 无需覆盖。

> `tcp...` 地址就是凭据：拿到它就能连接。不要提交到仓库，也不要贴到公开渠道。`allow: []` 表示任何
> 知道地址的对端都会被接受；如需更严格控制，可用 `tailcat genkey --client --key=client-default`
> 生成客户端 nodekey，并写入 `/etc/aria-tailcat/config.yaml` 的 `allow:`。WireGuard PSK 默认包含在
> 地址中，不要关闭。两端都需要访问 DERP map（默认 `https://tailcat.dev/derpmap.json`）；
> `full_address: true` 会把 DERP 信息写进地址，客户端无需再拉取 map。
>
> 直接通过 tailcat 转发的 `http://127.0.0.1:18080` 访问时保持 `AGENTHUB_COOKIE_SECURE=false`（`Secure`
> Cookie 在明文 HTTP 上会被丢弃）；只有在访问端终止 TLS、仅用 `https://` 访问时才设 `true`。
>
> `A2A_EXTRA_HOSTS` 保持默认 `host.docker.internal:host-gateway` 即可；文档中的 tailcat 转发路径不会
> 解析宿主网关，无需覆盖。

停止访问：

```bash
sudo systemctl disable --now aria-tailcat
```

在访问端机器的 `tailcat forward` 终端按 Ctrl-C，关闭本地监听。

## 使用 tailscale 内网穿透

[aria-tailscale](https://github.com/ariacompute/tailscale) 在 AgenticOps 主机上运行基于
[Tailscale Funnel](https://tailscale.com/kb/1223/funnel) 的 Host 路由反向代理，把公网 HTTPS
请求按 `Host` 头转发到内网 `3000`（agent-cloud）、`3500`（agenthub）或 `8080`（agentmem）。
无需公网 IP 或入站防火墙规则；TLS 证书由 Tailscale 签发。Funnel 节点不做鉴权，未知 Host 返回
`404`，鉴权仍由各服务自己负责。

1. 在 Tailscale 管理后台完成准备：

   - **Settings → HTTPS → Enable HTTPS**；并为运行 aria-tailscale 的节点开启 Funnel
     （**Machines → 节点 → Funnel**，或在 ACL 策略的顶层 `nodeAttrs` 中授予 `funnel`）。
   - 若用自定义域名，在 **DNS → Custom domains** 添加该域名，并在 DNS 服务商处把 `CNAME`
     指向 `ariacompute-funnel.<tailnet>.ts.net`；证书由 Tailscale 自动签发/续期。
   - 在 **Settings → Keys → Authentication keys** 生成 `Reusable`、非 `Ephemeral` 的 auth key。

2. 在 **AgenticOps 主机**上下载 Debian 包并安装，把上一步的 auth key 写入
   `/etc/aria-tailscale/ts_authkey`（`sudo chmod 0600 /etc/aria-tailscale/ts_authkey`），然后配置
   `/etc/default/aria-tailscale` 与路由。Debian 包通过命令行传参，优先级高于 YAML，因此只改
   `/etc/aria-tailscale/config.yaml` 里的 `listen` 不会生效。

```bash
ARIA_TAILSCALE_VERSION=1.1.1
curl -fsSLO "https://github.com/ariacompute/tailscale/releases/download/v${ARIA_TAILSCALE_VERSION}/aria-tailscale_${ARIA_TAILSCALE_VERSION}_amd64.deb"
sudo dpkg -i aria-tailscale_${ARIA_TAILSCALE_VERSION}_amd64.deb
sudo apt-get install -f
sudoedit /etc/default/aria-tailscale
sudoedit /etc/aria-tailscale/config.yaml
```

```dotenv
ARIA_TAILSCALE_LISTEN=:443
TS_AUTHKEY_FILE=/etc/aria-tailscale/ts_authkey
```

```yaml
tailscale: funnel
listen: ":443"
hostname: ariacompute-funnel
state_dir: /var/lib/aria-tailscale/tsnet
routes:
  - host: agenthubtest.ariacompute.com
    upstream: http://127.0.0.1:3500
  - host: agenttest.ariacompute.com
    upstream: http://127.0.0.1:3000
  - host: agentmemtest.ariacompute.com
    upstream: http://127.0.0.1:8080
```

`ARIA_TAILSCALE_LISTEN=:443` 与 `listen: ":443"` 避开 AgenticOps 已占用的 `8787`；默认值
`:8787` 会额外绑定本地 `8787`，与 `agent-cloud` 冲突。只需暴露 agenthub 时，保留
`agenthubtest.ariacompute.com` 一条路由即可。

```bash
sudo systemctl enable --now aria-tailscale
sudo journalctl -u aria-tailscale -f
```

日志出现 `aria-tailscale on Tailscale: https://...` 即已接入；修改 ACL 或节点属性后执行
`sudo systemctl restart aria-tailscale`（属性同步可能需要几秒）。

3. 让容器栈使用对外域名并重建，使会话 Cookie、`A2A` 卡片与 CORS 使用 HTTPS 域名。这四个值由
   Compose 插值提供，请在命令行（或未跟踪的 `.env`）中传。Funnel 提供 TLS，浏览器经
   Funnel 域名访问时就是 HTTPS：只走 Funnel 时用 `AGENTHUB_COOKIE_SECURE=true`；只有当宿主本机
   明文端口也要能登录时才用 `false`：

```bash
DOCKER_GID=$(stat -c '%g' /var/run/docker.sock) \
A2A_PUBLIC_URL=https://agenttest.ariacompute.com \
AGENTHUB_PUBLIC_BASE_URL=https://agenthubtest.ariacompute.com \
AGENTHUB_COOKIE_SECURE=true \
AGENTMEM_ALLOWED_ORIGINS=https://agentmemtest.ariacompute.com \
  docker compose up -d --force-recreate
```

`A2A_EXTRA_HOSTS` 保持不设置即可：文档中的 Funnel 路径不会解析宿主网关，默认的
`host.docker.internal:host-gateway` 映射只是闲置（Compose 不接受空值）。

4. 从公网验证三个域名（DNS 未生效时可改用 `curl -H 'Host: agenthubtest.ariacompute.com' https://<funnel-host>/healthz`
   指向 Funnel 主机；`/v1/governance/status` 需要 `agent.env` 中的 `AGENT_CLOUD_API_KEY`）：

```bash
curl -fsS https://agenthubtest.ariacompute.com/healthz
curl -fsS -H "Authorization: Bearer $AGENT_CLOUD_API_KEY" https://agenttest.ariacompute.com/v1/governance/status
curl -fsS https://agentmemtest.ariacompute.com/healthz
```

然后访问 `https://agenthubtest.ariacompute.com/`。agentmem 只监听 `127.0.0.1`，但路由与 AgenticOps 在同一台主机，
因此 `http://127.0.0.1:8080` 可以正常转发。

> `aria-tailscale` 只按 Host 转发、不添加鉴权，未知 Host 返回 `404`。不要把 auth key 写进仓库或
> 命令行 `--auth-key`（会出现在 `ps` / `/proc`）；节点加入 tailnet 后可删除该 key，身份会保存在
> `/var/lib/aria-tailscale/tsnet`。会话 Cookie 仅在 `AGENTHUB_COOKIE_SECURE=true` 时带 `Secure`；
> 只通过 HTTPS 对外暴露时应开启该值。

停止访问：

```bash
sudo systemctl disable --now aria-tailscale
```

## 日常操作

```bash
# 刷新 latest 镜像并重建所有容器
docker compose pull
docker compose up -d --force-recreate

# 修改任意 env 文件后，务必重建
docker compose up -d --force-recreate

# 停止服务但保留数据
docker compose down

# 连同数据一起删除（危险：会清掉所有具名卷）
docker compose down -v
```

`docker compose down -v` 会删除全部 PostgreSQL 数据、凭据、备份与共享文件，仅在确实需要从零开始时
使用。

## 飞书云文档更新

部署记录维护在飞书云文档：
<https://ariacompute.feishu.cn/file/HWZBbzCPNo793xxskS2c9h0jnnh>。

```bash
export FEISHU_APP_ID=cli_ab840e30f6f89cfa
export FEISHU_APP_SECRET=<飞书自建应用 App Secret>
export FEISHU_FILE_TOKEN=HWZBbzCPNo793xxskS2c9h0jnnh
# 在飞书中打开该文件所在文件夹，从地址栏复制 token：
# https://ariacompute.feishu.cn/drive/folder/<folder-token>
export FEISHU_FOLDER_TOKEN=<所在文件夹-token>
export FEISHU_DOC=./AgenticOps.pptx
```

应用需开通 **查看、评论、编辑和管理云空间中所有文件** 或 **上传、下载文件到云空间** 权限，并且对目标
文件夹有编辑权限，否则上传会返回 `1061004`。

获取 `tenant_access_token`、备份当前文件、覆盖上传：

```bash
# 1. 获取 tenant_access_token（有效期 2 小时，需要 jq）
TOKEN=$(curl -fsS -X POST 'https://open.feishu.cn/open-apis/auth/v3/tenant_access_token/internal' \
  -H 'Content-Type: application/json; charset=utf-8' \
  -d "{\"app_id\":\"$FEISHU_APP_ID\",\"app_secret\":\"$FEISHU_APP_SECRET\"}" \
  | jq -r '.tenant_access_token')
test -n "$TOKEN" && test "$TOKEN" != null

# 2. 先下载当前版本留底
curl -fL -H "Authorization: Bearer $TOKEN" \
  "https://open.feishu.cn/open-apis/drive/v1/files/$FEISHU_FILE_TOKEN/download" \
  -o /tmp/AgenticOps.backup.pptx

# 3. 覆盖上传（带 file_token 才会保留原链接）
SIZE=$(stat -c %s "$FEISHU_DOC")   # macOS 用：stat -f%z "$FEISHU_DOC"
curl -fsS -X POST 'https://open.feishu.cn/open-apis/drive/v1/files/upload_all' \
  -H "Authorization: Bearer $TOKEN" \
  -F "file_name=$(basename "$FEISHU_DOC")" \
  -F 'parent_type=explorer' \
  -F "parent_node=$FEISHU_FOLDER_TOKEN" \
  -F "size=$SIZE" \
  -F "file_token=$FEISHU_FILE_TOKEN" \
  -F "file=@$FEISHU_DOC"
```

验证更新结果：

```bash
curl -fsS -H "Authorization: Bearer $TOKEN" \
  "https://open.feishu.cn/open-apis/drive/v1/files/$FEISHU_FILE_TOKEN/download" \
  -o /tmp/AgenticOps.verify.pptx
sha256sum "$FEISHU_DOC" /tmp/AgenticOps.verify.pptx
```

上传响应应为 `code: 0`，两个 SHA-256 应完全一致。如果省略 `file_token`，接口会新建文件并生成新
链接，而不是覆盖原文档。
