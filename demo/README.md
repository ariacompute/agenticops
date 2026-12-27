# AgentHub 演示录屏

用「像真人一样」的操作方式访问 AgentHub 控制台，自动录屏，并配上中文字幕与中文配音解说。

被演示的是 `docker/agenticops` 这套 compose 部署出来的实例（默认
`https://agenthubtest.ariacompute.com`）。演示脚本按侧边栏按钮的顺序走完全部入口：
注册中心 → 任务追踪 → 拓扑视图 → 命名空间 → 上游注册中心 → 演练场 → 审计轨迹 → 管理 → 文档。

## 一键运行

```bash
bash demo/run.sh
```

产物在 `demo/out/`：

| 文件 | 说明 |
| --- | --- |
| `agenthub-demo.mp4` | 成片：H.264 + AAC，中文字幕已烧录进画面 |
| `agenthub-demo.srt` | 中文字幕文件 |
| `narration.md` | 逐句旁白稿与时间码 |
| `narration.wav` | 按实测时间轴拼好的配音轨 |
| `title.mp4` | 片头标题卡（无声音） |
| `title.json` | 标题卡的时长与文案，音画对齐要用 |
| `video.webm` | 原始录屏 |
| `audio/NN-*.mp3` | 逐句配音 |
| `timeline.json` | 每个动作的起止时间，供音画对齐用 |

常用参数：

```bash
bash demo/run.sh --base-url https://agenthubtest.ariacompute.com
bash demo/run.sh --out demo/out --voice zh-CN-YunxiNeural --speed -5%
bash demo/run.sh --promo  # 做 2~3 分钟的短片：卡片 + 无旁白 + 背景音乐
bash demo/run.sh --skip-title  # 复用已生成的标题卡
bash demo/run.sh --skip-narrate  # 复用已生成的配音
bash demo/run.sh --skip-record  # 复用已录制的画面
bash demo/run.sh --dry-run  # 只打印场景与旁白，不真跑
```

改词只需要编辑 `demo/narration.json`，重新运行即可；脚本与选择器都在
`demo/scenario.mjs`，与旁白分开。

## 账号

登录凭据从 `agenthub.env` 里读，按 `AGENTHUB_EXAMPLE_EMAIL` →
`AGENTHUB_BOOTSTRAP_ADMIN_EMAIL` 的顺序取，密码同理。该文件是**数据不是脚本**，
只解析不 source（与 `deploy-demos.sh` 的做法一致）。也可以用环境变量覆盖：

```bash
AGENTHUB_EXAMPLE_EMAIL=me@example.com AGENTHUB_EXAMPLE_PASSWORD=secret bash demo/run.sh
```

## 依赖

`demo/bootstrap.sh` 负责检查与安装，全部装在用户目录里，**不需要 sudo**：

| 依赖 | 来源 |
| --- | --- |
| Playwright + Chromium | 优先复用 `agenthub/e2e/node_modules/playwright`（1.64.1，Chromium 1248 已在 `~/.cache/ms-playwright`） |
| edge-tts | `pip3 install edge-tts`（装进 python3.13） |
| ffmpeg | `npm i @ffmpeg-installer/ffmpeg`（含 libx264 / aac / libass） |
| 中文字体 | 系统自带的 `DroidSansFallbackFull.ttf` |

有头浏览器优先用 `DISPLAY`（WSLg 下就是现成的 X Server），拿不到显示环境时自动回退
`xvfb-run`。

Playwright 钉住的那个 Chromium 版本有时会被清掉，机器上却留着更新的版本。
这时不必重装：`env.mjs` 会自己找机器上最新的 Chromium 并直接用它，
录屏与渲染卡片都用它。

## 脚本分工

```
run.sh        一键串联下面几步
bootstrap.sh  依赖检查与安装，解析账号密码
card.mjs      Anthropic 风格卡片的模板与逐帧渲染（标题卡与分节卡共用）
title.mjs     用无头浏览器渲染片头标题卡，输出 title.mp4 与 title.json
narrate.py    edge-tts 逐句配音；--assemble 把配音按实测时间轴拼成 WAV，并出 SRT 与旁白稿
record.mjs    Playwright 录屏 + 按场景执行动作 + 记录每个动作的起止时间
compose.sh    ffmpeg 把标题卡拼在前面、烧录字幕、合入配音，输出 MP4
human.mjs     拟人动作层：贝塞尔弧线移动鼠标、逐字符输入、分段滚动、随机停顿
driver.mjs    控制台操作层：导航、抽屉、注册类型、管理页签
scenario.mjs  场景定义：每个 beat 是一句旁白加一个动作
scenario-promo.mjs  短片场景：从完整走查里挑出来的二十几个动作
promo.mjs     渲染短片的卡片与背景音乐，写出分段计划
music.mjs     用 WebAudio 离线渲染背景音乐
compose-promo.sh  把卡片与实拍拼起来、铺上音乐，输出短片
promo.json    短片的文案脚本：每段一张卡片的标题、眉标、副标题与时长
```

## 片头标题卡

`title.mjs` 单独渲染一张 1440×900 的标题卡，风格取 Anthropic 那种安静的做法：
骨白底色配珊瑚色与钢蓝的柔光、珊瑚色小星标、字距很宽的 `AGENTHUB` 字标、
一根发丝级分隔线、一行小字眉标、一句衬线体英文标题、一行中文副标题，
底部一行元信息。衬线体用系统的 Nimbus Roman，中文用 Droid Sans Fallback。

帧是逐帧确定地切出来的：所有 CSS 动画先暂停，再由脚本手动设置
`animation.currentTime`，所以每一次跑出来的动效完全一样，不会截到半加载的帧。

标题卡不是贴在片子前面的装饰，而是片子的一部分：`narrate.py` 会读
`title.json` 里的时长，把配音、字幕时间码整体后移同样的秒数，`compose.sh`
再把 `title.mp4` 拼到录屏前面，三者共用一条时间轴。

文案和时长都可以用环境变量改：

```bash
DEMO_TITLE="Every agent, one console." \
DEMO_SUBTITLE="注册、编排、追踪、审计：一次走完智能体中枢控制台。" \
DEMO_EYEBROW="智能体中枢控制台 · WALKTHROUGH" \
DEMO_TITLE_META="AgentHub Console" \
DEMO_TITLE_META_RIGHT="ariacompute" \
DEMO_TITLE_DURATION=5 \
node demo/title.mjs
```

## 宣传短视频

除了那条带旁白的长走查，同一套工具链还能做一条 **2~3 分钟的短片**：没有配音，
实拍画面带中文字幕，背景是一条 128 BPM 的科技感节奏音乐，文案落在骨白排版卡上，
画面是控制台实拍。视觉风格与片头标题卡一致：中文标题 + 英文小号眉标 + 一句衬线体英文副句。

```bash
bash demo/run.sh --promo
```

产物在 `demo/out/promo/`，与长版演示的 `demo/out/` 互不覆盖：

| 文件 | 说明 |
| --- | --- |
| `agenthub-promo.mp4` | 短片成片：1440×900 / 25 fps / H.264 + AAC，中文字幕已烧录，铺着背景音乐 |
| `agenthub-promo.srt` | 实拍段的中文字幕，按成片时间轴排布 |
| `cards/NN-*.mp4` | 每一张卡片 |
| `music.wav` | 程序合成的背景音乐 |
| `promo.json` | 分段计划：卡片与实拍片段的顺序、起止与总时长 |
| `plan.tsv` | 同一份计划，给合成脚本读的表格 |
| `video.webm` | 这一条短片的原始录屏 |

片子是这样拼起来的：

```
[片头卡] [登录实拍] [注册中心卡] [注册中心实拍] … [结尾卡]
```

- **录**：`record.mjs --scenario scenario-promo.mjs --pace 0.85`。短片场景
  `scenario-promo.mjs` 是完整走查的精简版，二十几个动作覆盖九个入口；
  `--pace` 只压缩「手停下来看」的时间，指针的弧线、缓动与抖动一律不缩。
- **切**：`promo.mjs` 读 `timeline.json`，把每一页实拍从录屏里切出来
  （一个场景 = 该场景第一个动作到最后一个动作），按 `promo.json` 的顺序
  渲染卡片，为每段实拍写出中文字幕，合成背景音乐，并写出分段计划。
- **拼**：`compose-promo.sh` 把卡片与实拍拼成一条流：实拍会做一点暖灰调整
  （`eq` + `vignette`），跟卡片的骨白底色站在一起，再按成片时间轴烧入中文字幕；
  音乐统一到 −18 LUFS，跟片子一起淡入淡出。

文案与时长都在 `demo/promo.json` 里，改完重跑即可：

```json
{
  "title":   { "eyebrow": "AGENTHUB CONSOLE", "title": "Every agent, one console.", "seconds": 5 },
  "sections": [
    { "scene": "registry", "eyebrow": "REGISTRY · 01", "title": "注册中心",
      "kicker": "One registry for every kind of agent.",
      "subtitle": "模型、智能体、MCP 服务、技能与命令行工具，一次登记。",
      "seconds": 3, "maxSeconds": 20 }
  ],
  "outro":   { "eyebrow": "AGENTHUB", "title": "开始使用", "seconds": 4 }
}
```

- `seconds` 是这张卡片停留多久。
- `maxSeconds` 是这一页实拍最长放多久：演练场的模型调用时长不可控，
  超时就到这里截断。整片时长在合成后会打印出来，落在两分钟之外会报警。
- `captions` 给没有卡片的场景（例如登录页）单独写实拍字幕。
- `clipCaps` 给没有卡片的场景单独限额，登录重试拖长时也不会把短片顶过三分钟。

背景音乐是合成的，不是素材：`music.mjs` 在无头浏览器里按 128 BPM 直接
渲染采样——四拍底鼓、二四拍军鼓、十六分踩镲、推动式贝斯、十六分音符琶音，
再铺一层很轻的失谐和弦；每八小节有一次噪声爬升，随机数用定种生成器，
所以每次跑出来的音乐完全一样。想换成自己的曲子，指一个文件就行：

```bash
DEMO_MUSIC=/path/to/music.mp3 bash demo/run.sh --promo
```

## 音画怎么对齐

`narrate.py` 先生成配音，`record.mjs` 再照着每句的时长录制：一句旁白没说完，
录制就停下来等它说完，所以两句永远不会叠在一起。录完拿到 `timeline.json`，
再按实测的起止时间把每句 PCM 摆到波形轨的对应位置，最后由 `compose.sh`
把标题卡拼在前面、把字幕烧进画面。片头标题卡的时长也在同一条时间轴上：
配音与字幕时间码整体后移同样的秒数，首句旁白正好落在标题卡结束的那一刻。

## 注意

- 目标实例在 Cloudflare Tunnel 之后，`/api/auth/*` 每 IP 每分钟只允许 10 次，
  而隧道让全站共用一个 IP 桶。脚本全程用侧边栏点击做客户端导航（不整页刷新），
  一次录制通常只产生 2~3 次身份接口调用。登录失败时会自动退避重试。
- 演练场会真的跑几次任务（走的是离线 mock 适配器，不产生外部调用），
  审计轨迹里会多出对应记录。`删除`、`标记弃用`、`批准/拒绝`、`立即打点`、
  `吊销` 这些会改状态的动作一律不点。
- 目标站点的接口若临时不通，录制会重试；实在过不去的场景会记进
  `timeline.json` 的 `stats.failures`，成片照常产出。
