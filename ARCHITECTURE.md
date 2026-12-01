# 凝神 · 架构说明

采用华为推荐的**三层架构**：公共基础层（common）、功能层（features）、产品层（products）。每个功能是一个独立的 HAR 模块，模块之间只通过对外导出的接口和**命名路由**打交道。这样改一个功能只动它自己的目录，多人（多个 Codex）可以同时做不同功能。

## 模块一览

| 模块 | 包名 | 目录 | 负责什么 |
|---|---|---|---|
| core | `@ns/core` | `common/core` | 状态键与持久化 `AppState`、修行规则 `Practice`、`Routes` 路由名、系统栏、振动、声音、上次结算 `SessionResult` |
| data | `@ns/data` | `common/data` | 学习记录 `StudyStore`、狐谱 `FoxArchive`、假期 `LeaveBook`、装扮解锁 `unlockedTails`、桌面卡片数据 `WidgetStore`/`WidgetSync` |
| uikit | `@ns/uikit` | `common/uikit` | **全部颜色资源**（浅色 / 深色）、阿凝组件 `AningFox`、装扮外观 `Decor` |
| home | `@ns/home` | `features/home` | 首页 `HomeView`、选科目和时长 `PickerSheet`、考试倒计时 |
| focus | `@ns/focus` | `features/focus` | 专注页、走神检测 `detection/`、结算、休息、长新尾、纪念卡 |
| practice | `@ns/practice` | `features/practice` | 修行页 `PracticeView`、狐谱、假期、书斋装扮 |
| report | `@ns/report` | `features/report` | 学习报告（日 / 周 / 月） |
| settings | `@ns/settings` | `features/settings` | 我的 `MeView`、引导、隐私政策页、每日提醒 |
| shop | `@ns/shop` | `features/shop` | 书斋商店：用灵石兑换毛色、蒲团、摆件（灵石规则在 `@ns/data` 的 `Stones`） |
| entry | — | `products/phone` | 应用入口（HAP）：`EntryAbility`、三个标签的外壳 `pages/Index`、桌面卡片、应用名 / 图标 / 权限 / 声音 / 隐私政策文本 |

## 依赖规则

```
products/phone ──► features/* ──► common/data ──► common/core
                         │    └──► common/uikit ─► common/core
                         └──────► common/core
```

1. 只能往下依赖：`products → features → common`。
2. **功能模块之间不能互相 import。** 要跳到别的功能的页面，用 `@ns/core` 的 `Routes`：
   `router.pushNamedRoute({ name: Routes.SHOP })`。
3. `common/data`、`common/uikit` 只能依赖 `common/core`；`common/core` 不依赖任何模块。
4. 每个模块只通过根目录的 `Index.ets` 对外导出；用到别的模块时 import 包名（`'@ns/core'`），不要写跨模块的相对路径。
5. 用到哪个模块，就要在本模块的 `oh-package.json5` 里声明依赖。

每次合并前运行检查：

```
python tools/check_deps.py
```

## 页面与路由

- 入口模块只有一个普通页面 `pages/Index`（`main_pages.json`）。
- 功能模块里的页面一律是命名路由：`@Entry({ routeName: 'Report' })`，名字登记在 `common/core/src/main/ets/Routes.ets`。
- 入口模块的 `pages/Index.ets` 顶部 `import '@ns/report/src/main/ets/pages/Report';` 这样的语句负责注册这些页面——**新增一个路由页面时，这三处都要改**：页面的 `@Entry`、`Routes.ets`、`pages/Index.ets` 的注册 import。
- 回到首页仍用 `router.back({ url: 'pages/Index' })` 或 `router.replaceUrl({ url: 'pages/Index' })`。

## 资源

- 颜色只放在 `common/uikit/src/main/resources/{base,dark}/element/color.json`，**新增颜色必须浅色、深色两份都加**。入口模块只保留启动页背景色 `start_window_background`。
- 应用名、权限说明等字符串、图标、`rawfile`（声音、隐私政策 Markdown）留在入口模块；运行时通过应用上下文读取，任何模块都能用。

## 新增一个功能模块

1. 复制 `features/report` 的骨架（`oh-package.json5`、`build-profile.json5`、`hvigorfile.ts`、`src/main/module.json5`、`Index.ets`），改名字和描述。
2. 在根目录 `build-profile.json5` 的 `modules` 里登记（构建副本 `E:\Projects\NingShen` 里的那份带签名配置，要在那边手工同样登记）。
3. 在 `products/phone/oh-package.json5` 里加依赖；有路由页面就按上面"页面与路由"三处登记。
4. 在 `tools/check_deps.py` 的 `MODULES` 里加上它。

## 怎么分配并行任务

- **一个任务对应一个功能模块**，任务里写明"只改 `features/xxx`"。这样几个任务同时做也不会改到同一个文件。
- 需要改公共层（新增状态键、数据接口、颜色、阿凝组件）的，先单独做公共层并合并，再把依赖它的功能任务并行派出去。
- 每个任务完成后：同步到构建副本 → `python tools/check_deps.py` → 编译 → 审查 diff → 提交。
