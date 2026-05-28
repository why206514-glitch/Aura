# Aura CodeGraph 使用手册

> 给接手 Aura 开发的同学：这份文档列出了在 Aura 项目中使用 CodeGraph 的所有高频场景和对应命令。
> 先看完「快速上手」，之后按功能模块查表即可。

---

## 快速上手（3 步）

### 1. 安装 CodeGraph

```bash
npx @colbymchenry/codegraph
```

按提示选择要配置的 Agent（Claude Code / Cursor / Codex CLI 等），安装器会自动写入 MCP 配置。

### 2. 初始化 Aura 项目索引

```bash
cd C:/Users/31352/Desktop/OH-WorkSpace/aura
npx @colbymchenry/codegraph init -i
```

这会生成 `.codegraph/` 目录，包含 `codegraph.db`（知识图谱索引）。之后代码改动 2 秒内自动增量同步，无需手动维护。

**已验证索引规模（2026-05-23）：**
- 46 个文件，642 个节点，1,339 条边
- 39 个 Dart 文件，4 个 Kotlin，2 个 YAML，1 个 Java
- 数据库 1.91 MB，WAL 模式

### 3. 开始用

在 Claude Code / Cursor / Codex 里直接问，Agent 会自动调用 CodeGraph。如果要手动在终端查：

```bash
cd C:/Users/31352/Desktop/OH-WorkSpace/aura

# 基础查询
npx @colbymchenry/codegraph query <关键词>           # 搜符号
npx @colbymchenry/codegraph callers <符号名>         # 谁调了它
npx @colbymchenry/codegraph callees <符号名>         # 它调了谁
npx @colbymchenry/codegraph impact <符号名> --depth 3 # 改它会影响到什么

# 加 --json 输出机器可读格式
npx @colbymchenry/codegraph callers api_service --json
```

---

## 一、日常开发场景（按频率排序）

### 场景 1：改一个文件前，确认影响范围

**最常用。** 只要改的不是纯 UI 布局文件，先跑这个。

```bash
# 改 database_service（影响面最大，6 个 screen 直接调用）
npx @colbymchenry/codegraph impact database_service --depth 3
# 已验证 callers (6): main, diet_screen, exercise_screen, home_screen,
#                      ingredient_screen, schedule_screen

# 改 conversation_manager（对话流程中枢）
npx @colbymchenry/codegraph impact conversation_manager --depth 3
# 已验证 callers (1): main（通过 AppState 注入，aura_assistant_screen / home_screen
#                      通过 Provider 运行时调用，不走 import）

# 改 schedule_engine（日程核心逻辑，被 exercise_planner + meal_planner 引用）
npx @colbymchenry/codegraph impact schedule_engine --depth 2

# 改 api_service（所有外部 API 入口，被 conversation_manager 调用）
npx @colbymchenry/codegraph impact api_service --depth 3

# 改 env_config（所有 API Key 的来源，5 个 service 引用）
npx @colbymchenry/codegraph impact env_config --depth 2
# 已验证 callers (5): api_service, ingredient_service, vision_service,
#                      voice_schedule_service, volcengine_asr_service

# 改 pattern_learner（⚠️ 计频器方案，计划替换为事件日志）
npx @colbymchenry/codegraph impact pattern_learner --depth 2
# 已验证 callers (2): diet_screen, exercise_screen
```

### 场景 2：找某个 Service 被哪些 Screen 调用

```bash
npx @colbymchenry/codegraph callers database_service
# → main, diet_screen, exercise_screen, home_screen, ingredient_screen, schedule_screen

npx @colbymchenry/codegraph callers conversation_manager
# → main（注意：aura_assistant_screen / home_screen 通过 Provider 运行时访问，不走 import）

npx @colbymchenry/codegraph callers api_service
# → conversation_manager（通过 volcengine_asr_service 间接调用 ASR）

npx @colbymchenry/codegraph callers vision_service
# → diet_screen（拍照识食入口）

npx @colbymchenry/codegraph callers notification_service
npx @colbymchenry/codegraph callers schedule_engine
npx @colbymchenry/codegraph callers exercise_planner
npx @colbymchenry/codegraph callers pattern_learner
# → diet_screen, exercise_screen
```

### 场景 3：追踪一个功能的数据流

```bash
# 「对话」全链路：用户说话 → ASR → 大模型 → TTS → 存储
npx @colbymchenry/codegraph callees conversation_manager
# → conversation, conversation_state, audio_input_service, audio_output_service,
#   api_service, conversation_storage

# 「语音建日程」链路：录音 → ASR → LLM 解析 → schedule_engine → 入库
npx @colbymchenry/codegraph callees voice_schedule_service

# 「拍照识食」链路：拍照 → vision_service → food_database → 展示
npx @colbymchenry/codegraph callees vision_service
```

### 场景 4：加新功能前勘探

```bash
# 先搜有没有相关代码（避免重复造轮子）
npx @colbymchenry/codegraph query notification      # 通知相关
npx @colbymchenry/codegraph query sync              # 同步相关
npx @colbymchenry/codegraph query cache             # 缓存相关
npx @colbymchenry/codegraph query export            # 导出相关

# 查 app_shell 的依赖（导航壳，改路由必看）
npx @colbymchenry/codegraph callees app_shell
# → main.dart, profile_screen.dart

# 查 home_screen 的依赖（首页，新卡片挂载点）
npx @colbymchenry/codegraph callees home_screen
```

---

## 二、按功能模块分类

### 模块 A：对话/AI 助手

| 想知道的 | 命令 |
|---|---|
| conversation_manager 全链路 | `callers conversation_manager` + `callees conversation_manager` |
| 谁在调 conversation_manager | `callers conversation_manager` → main（+ Provider 注入） |
| conversation_manager 内部依赖 | `callees conversation_manager` → 2 models + 4 services |
| chat_screen 被谁引用 | `callers chat_screen` → aura_assistant_screen |
| aura_assistant_screen 依赖 | `callees aura_assistant_screen` |
| api_service 被谁调用 | `callers api_service` |
| 对话存储逻辑 | `callees conversation_storage` |
| 音频输入的上下游 | `callers audio_input_service` + `callees audio_input_service` |
| 音频输出的上下游 | `callers audio_output_service` + `callees audio_output_service` |
| ASR 服务调用链 | `callers volcengine_asr_service` |
| 改 conversation_manager 的影响 | `impact conversation_manager --depth 3` |

### 模块 B：日程/计划

| 想知道的 | 命令 |
|---|---|
| schedule_engine 的调用者 | `callers schedule_engine` |
| schedule_engine 内部逻辑 | `callees schedule_engine` |
| 语音建日程链路 | `callees voice_schedule_service` |
| 日程界面依赖 | `callees schedule_screen` |
| 改 schedule_engine 的影响 | `impact schedule_engine --depth 3` |
| 日程存储入口 | `callers database_service` 筛选 schedule 相关 |

### 模块 C：饮食/营养

| 想知道的 | 命令 |
|---|---|
| meal_planner 算法链路 | `callees meal_planner` |
| 谁在调 meal_planner | `callers meal_planner` |
| vision_service（拍照识食）调用者 | `callers vision_service` → diet_screen |
| 食材数据库结构 | `callees food_database` |
| 食物成分查询逻辑 | `callees food_composition` |
| 食材管理 | `callees ingredient_service` |
| 饮食界面全依赖 | `callees diet_screen` |
| 食材界面依赖 | `callees ingredient_screen` |
| 改 meal_planner 的影响 | `impact meal_planner --depth 2` |
| 行为学习（⚠️ 待替换） | `callers pattern_learner` → diet_screen, exercise_screen |

### 模块 D：运动/健身

| 想知道的 | 命令 |
|---|---|
| exercise_planner 逻辑 | `callees exercise_planner` |
| 谁在调 exercise_planner | `callers exercise_planner` |
| 运动界面全依赖 | `callees exercise_screen` |
| TDEE 计算器调用链 | `callees tdee_calculator` |
| 谁在用 TDEE 计算 | `callers tdee_calculator` |
| behavior tracking | `callers pattern_learner` → diet_screen, exercise_screen |
| 常量定义被谁引用 | `callers constants` |
| 改 exercise_planner 的影响 | `impact exercise_planner --depth 2` |

### 模块 E：个人资料/设置

| 想知道的 | 命令 |
|---|---|
| UserProfile 被哪些文件使用 | `callers UserProfile` |
| profile_screen 依赖 | `callees profile_screen` |
| TDEE 计算入口 | `callers tdee_calculator` |
| 改 UserProfile 的影响（加字段前必看） | `impact UserProfile --depth 2` |

### 模块 F：数据库/存储

| 想知道的 | 命令 |
|---|---|
| database_service 被哪些模块调用 | `callers database_service` → 6 files |
| database_service 操作了哪些 Model | `callees database_service` |
| 改 database_service 的影响（最大影响面） | `impact database_service --depth 3` |
| conversation_storage 的文件存储逻辑 | `callees conversation_storage` |

### 模块 G：导航/路由

| 想知道的 | 命令 |
|---|---|
| app_shell（导航壳）路由图 | `callees app_shell` → main, profile_screen |
| app_shell 的调用者 | `callers app_shell` |
| home_screen 导航到哪些页面 | `callees home_screen` |
| 改 app_shell 的影响 | `impact app_shell --depth 2` |

### 模块 H：环境配置/API Key

| 想知道的 | 命令 |
|---|---|
| 哪些 service 用了 env_config | `callers env_config` → 5 services |
| API 调用的统一入口 | `callers api_service` |
| LLM/ASR Key 来源 | 运行时通过 `--dart-define` 注入，`EnvConfig.fromEnvironment` 读取 |

---

## 三、重构 / Debug 专项场景

### 重构：抽取公共逻辑

```bash
# 1. 找出重复调用某个 service 的 screen（可能可以抽象）
npx @colbymchenry/codegraph callers database_service
# → 6 个 screen 全部调用，已通过 DatabaseService 单例统一，无需再抽象

# 2. 确认某个 service 是不是「孤儿代码」
npx @colbymchenry/codegraph callers pattern_learner
# → 仅 diet_screen + exercise_screen（⚠️ 计频器方案，计划替换为事件日志）
```

### Debug：排查数据异常

```bash
# 1. 数据写了但读不出来 → 查 database_service 的写入和读取路径
npx @colbymchenry/codegraph callees database_service

# 2. 热量计算不对 → 追踪 tdee_calculator 到 UserProfile 的数据流
npx @colbymchenry/codegraph callees tdee_calculator
npx @colbymchenry/codegraph callers tdee_calculator

# 3. 对话回复不对 → 追踪 conversation_manager 的输入输出
npx @colbymchenry/codegraph callees conversation_manager

# 4. 拍照识食失败 → 从 vision_service → env_config 查 API Key 注入链路
npx @colbymchenry/codegraph callees vision_service
npx @colbymchenry/codegraph callers env_config
```

### 改 API 接口后的连锁反应

```bash
# api_service 改了方法签名
npx @colbymchenry/codegraph impact api_service --depth 3

# env_config 加了新的 API Key
npx @colbymchenry/codegraph callers env_config
# 确认所有 5 个 service 都知道新 Key 的存在
```

---

## 四、CodeGraph 命令速查卡

| 命令 | 作用 | 示例 |
|---|---|---|
| `query <词>` | 搜符号 | `query database --kind class` |
| `callers <符号>` | 谁调了它 | `callers user_profile` |
| `callees <符号>` | 它调了谁 | `callees conversation_manager` |
| `impact <符号> --depth N` | 改它的影响范围 | `impact schedule_engine --depth 3` |
| `context <任务描述>` | AI 自动收集相关代码 | `context "how does meal planning work"` |
| `files <路径>` | 看目录结构 | `files lib/services --max-depth 2` |
| `status` | 索引统计 | `status` |
| `affected <文件>` | 哪些测试受影响 | `affected lib/services/database_service.dart` |

**常用组合键：**

```bash
# 改之前
npx @colbymchenry/codegraph impact <要改的符号> --depth 3
npx @colbymchenry/codegraph callers <要改的符号>

# 改之后
npx @colbymchenry/codegraph affected lib/services/<改过的文件>.dart
```

---

## 五、Aura 依赖拓扑（已验证）

> 以下拓扑基于 CodeGraph 索引实际数据 + 手动校验 Provider 运行时注入关系。

```
main.dart
  ├── splash_screen → app_shell
  │     ├── home_screen ─→ schedule_screen, diet_screen, exercise_screen,
  │     │                   profile_screen, aura_assistant_screen, ingredient_screen
  │     └── profile_screen
  │
  └── 全局 Provider: database_service, tdee_calculator,
        notification_service, conversation_manager

Services 层核心依赖（已通过 CodeGraph callees 验证）：
  conversation_manager ─→ conversation, conversation_state,
                           audio_input_service, audio_output_service,
                           api_service, conversation_storage
  api_service ─→ env_config, volcengine_asr_service
  database_service ─→ 被 6 个 screen 直接 import
  exercise_planner ─→ schedule_engine, exercise, schedule
  meal_planner ─→ schedule_engine, food_database, user_profile, meal, schedule
  voice_schedule_service ─→ env_config
  vision_service ─→ env_config（caller: diet_screen）
  ingredient_service ─→ env_config
  pattern_learner ─→ shared_preferences（callers: diet_screen, exercise_screen）

Models 层（纯数据，无内部依赖）：
  user_profile, schedule, meal, exercise, water_record, ingredient,
  conversation, conversation_state
```

**依赖中枢 TOP 3**（改它们的时候影响面最大）：

| 排名 | 模块 | 已验证 callers | 影响范围 |
|---|---|---|---|
| 1 | **database_service** | 6 个 screen | 全部数据读写链路 |
| 2 | **env_config** | 5 个 service | 所有 API 调用的 Key 来源 |
| 3 | **schedule_engine** | exercise_planner + meal_planner | 间接影响饮食/运动推荐 |

---

## 六、注意事项

### Provider 运行时注入 vs import 依赖

CodeGraph 只追踪 `import` 声明的静态依赖。以下模块通过 Provider 运行时访问，CodeGraph 的 `callers` 不会列出它们：

- `home_screen` 通过 `context.read<AppState>().conversationManager` 调用 CM
- `aura_assistant_screen` 通过 `context.read<AppState>().conversationManager` 调用 CM
- `main.dart` 初始化 `NotificationService`、`ConversationManager`

改这些模块时需手动确认 Provider 消费者的兼容性。

### pattern_learner 状态

`pattern_learner` 是计频器方案（统计食物/运动出现次数），**计划替换为事件日志方案**（带时间戳的事件流 + LLM 每日洞察）。替换后以下文件需同步更新：

- `lib/services/pattern_learner.dart` → 替换为 `lib/services/event_log.dart`
- `lib/screens/diet_screen.dart` → 改为 `event_log.recordMeal()`
- `lib/screens/exercise_screen.dart` → 改为 `event_log.recordExercise()`
- `docs/codegraph-cheatsheet.md` → 更新引用
