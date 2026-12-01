# 给 Codex 等编码助手的规则（凝神 / NingShen，HarmonyOS ArkTS）

先读 `ARCHITECTURE.md`。下面是每次都要遵守的规则。

## 改动范围
- 只改任务里指定的模块目录（例如 `features/report`）。需要改 `common/*` 的接口时，在报告里提出来，不要顺手改。
- 不要动根目录 `build-profile.json5` 的签名配置；不要编译、安装或提交，这些由 Claude 在构建副本上做。
- 功能模块之间不能互相 import；跨功能跳页面用 `@ns/core` 的 `Routes` + `router.pushNamedRoute`。新增路由页面时三处都改：页面 `@Entry({ routeName })`、`common/core/src/main/ets/Routes.ets`、`products/phone/src/main/ets/pages/Index.ets` 的注册 import（后两处若不在任务范围内，写进报告让 Claude 改）。
- 用到别的模块时 import 包名（`'@ns/core'`、`'@ns/data'`、`'@ns/uikit'`），并在本模块 `oh-package.json5` 里声明。改完可运行 `python tools/check_deps.py` 自查。

## ArkTS 严格写法
- 所有变量、参数、返回值写明类型；不用 `any`、`unknown`。
- 对象字面量必须有声明过的 interface / class 类型；不用解构；不对对象用展开运算符。
- 正则用 `new RegExp('...')`。
- `@Builder` 方法的参数如果依赖状态（会变），**只传一个 interface 类型的对象参数**（按引用传递），在方法里用 `p.label` 读取；多个基本类型参数按值传递，状态变了界面不会刷新。
- 异步调用要处理错误：`.catch` 或 `try/catch`，用 `hilog.error(0x0000, '<模块名>', '...%{public}s', String(e))` 记录。

## 界面
- 颜色一律用 `$r('app.color.xxx')`。新颜色加到 `common/uikit/src/main/resources/base/element/color.json` **和** `dark/element/color.json` 两处（这属于公共层改动，报告里说明）。
- 页面要处理状态栏：参考现有页面的 `@StorageProp('darkMode')` + `applyStatusBar`。
- 可点区域高度不低于 44；图标按钮写 `accessibilityText`。
- 注释和界面文案用简体中文，语气和现有页面一致（安静、简短，阿凝的口吻）。

## 汇报
完成后列出：改了 / 新增了哪些文件、对公共层或路由的需求、不确定的 API 或写法。
