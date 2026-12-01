# 凝神（NingShen）

和白狐阿凝一起静坐自习的鸿蒙 App。设计依据见《凝神 设计纲要》和设计稿。

## 现在做到哪了

| 部分 | 状态 |
| --- | --- |
| 项目骨架、配置、权限声明（摄像头、振动） | 已写 |
| 配色资源（浅色 + 深色模式自动切换） | 已写 |
| 修行规则：九尾计算、修为加成、假期 | 已写 |
| 阿凝角色组件（一尾到九尾、睁眼闭眼、呼吸摆尾） | 已写 |
| 底部三个标签 + 首页（学习） | 已写 |
| 走神判定规则（FocusSession，已在电脑上用模拟数据测试） | 已写 |
| 摄像头与人脸检测（FaceWatcher，Codex 编写、Claude 审查） | 已写 |
| 专注页：倒计时、阿凝打坐、走神分级提醒、按住结束、调暗省电、切屏处理（Codex 编写、Claude 审查） | 已写 |
| 结算盖章、修得新尾、纪念卡（Codex 编写、Claude 审查） | 已写 |
| 修行页、选科目和时长面板（Codex 编写、Claude 审查） | 已写 |
| 我的、登场起名、设定修行目标（Codex 编写、Claude 审查） | 已写 |
| 白噪音与磬声（Codex 编写、Claude 审查） | 已写，音频已放入（CC0，来源见 `resources/rawfile/sounds/LICENSES.md`） |
| 每日提醒通知、声音设置（Codex 编写、Claude 审查） | 已写 |
| 学习记录本地数据库、学习报告页、连续打卡（Codex 编写、Claude 审查） | 已写 |
| 阿凝登场水墨勾勒、长新尾晕开动画（Codex 编写、Claude 审查） | 已写 |
| 狐谱：出关收入狐谱、开始新一轮修行（Codex 编写、Claude 审查） | 已写 |
| 假期请假、3 天没学尾巴变暗、7 天没学退一尾、请假不断签（Codex 编写、Claude 审查） | 已写 |
| 书斋装扮：毛色、蒲团、摆件，按尾数解锁（Codex 编写、Claude 审查） | 已写 |
| 纪念卡保存到相册、系统分享（Codex 编写、Claude 审查） | 已写 |

## 代码结构

按华为三层架构拆成多个模块（公共基础层 `common/`、功能层 `features/`、应用入口 `products/phone`），详见 [ARCHITECTURE.md](ARCHITECTURE.md)。给编码助手的规则见 [AGENTS.md](AGENTS.md)。合并改动前运行 `python tools/check_deps.py` 检查模块依赖。

## 装好开发环境后怎么打开

1. 安装 DevEco Studio，并把它和 SDK 都装到移动固态硬盘上。
2. 把整个 `NingShen` 文件夹复制到移动硬盘。
3. 在 DevEco Studio 里选择 **Open**，打开 `NingShen` 文件夹。
4. 如果提示同步或升级工程配置（Sync / Migrate），点同意。这几个配置文件是手写的，版本号可能和你装的 DevEco 不完全一样，让它自动修正即可。
5. 用数据线连上鸿蒙手机，在 **File → Project Structure → Signing Configs** 勾选“自动签名”（需要登录华为开发者账号），然后点运行。

## 上架前要改的

- `AppScope/app.json5` 里的 `bundleName`：换成在华为 AppGallery Connect 创建应用时登记的包名。
- 应用图标：现在是程序生成的初版（墨色底 + 阿凝头像），上架前可以再精修。
