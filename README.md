# 深深 · 干饭版

**简体中文** · [English](README.en.md) · [下载 v1.6](https://github.com/lzr-pkusky/shenshen-rice-pet/releases/tag/v1.6)

![端碗干饭](previews/running.gif) ![空手待机](previews/idle.gif)

深深是一只蓝发鲸鱼娘。她会抱着银碗夹一口白饭，鼓着腮帮子嚼；工作结束后放下碗，空着手欢呼。可以让她住进 Codex，也可以在 Mac 的桌面上喂她、摸摸她，让她提醒你哪条会话正在等待回复。

| | Codex 客户端原生宠物 | macOS 独立交互桌宠 |
|---|---|---|
| 运行位置 | Codex 的宠物展示界面 | 桌面迷你浮窗、菜单栏与互动面板 |
| 动作 | work-pets v2，11 行、73 帧，最后两行覆盖十六向视线 | 39 个动作片段，含 38 个实时动作和图鉴专用的完整用餐演示 |
| 如何感知工作 | 由客户端分派待机、工作、核对、报错等状态 | 只读本机 Codex 日志，区分思考、正文生成、工具调用、审批与结束 |
| 待机与互动 | 六帧摆尾、发梢轻晃、呼吸和眨眼 | 空闲时散步、摆尾、哼歌或打盹；支持喂饭、摸摸、拖拽和好感度 |
| 工作动画 | 第 7 行吃饭，第 8 行抱笔记本核对。播放时长取决于客户端 | 首次生成时端碗，生成状态持续扒饭，等待或报错时停下来提醒 |

[查看原生 11 行总览](previews/atlas.png) · [查看 macOS 浮窗](previews/macos-mini.png) · [互动演示入口](web-preview/index.html)

## 安装 Codex 原生宠物

1. 从本项目 GitHub 的 **Releases → v1.6 → Assets** 下载 `shenshen-rice-codex-pet-v1.6.zip`，解压后找到 `shenshen-rice`。
2. 将整个文件夹复制到 Codex 的 `pets` 目录。Mac 可在 Finder 按 **⌘⇧G** 输入 `~/.codex`；Windows 可在资源管理器输入 `%USERPROFILE%\.codex`。若没有 pets 文件夹，先新建。若已自定义 CODEX_HOME，使用该目录下的 pets。
3. 检查目录层级为 `pets/shenshen-rice/pet.json`，同级应有 `spritesheet.webp`。在 Codex 宠物选择器里选中「深深 · 干饭版」，打开宠物展示；必要时重新打开客户端刷新列表。

**看不到动画时**，先确认当前选中的是深深，再将鼠标移开，避免十六向视线覆盖待机或工作帧。检查系统「辅助功能 → 显示 → 减弱动态效果」及客户端对应设置。实测客户端 26.1123.101703 的常规待机一轮 6.6 秒，浮层工作态默认播放三轮（合计 2.46 秒）后显示待机。单次任务中途看到她空手很正常。项目 v1.6 采用已定版的原生 1.6.1 修订图集。

## 安装 macOS 桌宠

1. 在同一 Release 下载 `shenshen-rice-macos-app-v1.6.zip`，双击解压，将「深深.app」拖入「应用程序」。支持 macOS 12 或更新版本，含 Apple Silicon 与 Intel 两种架构。
2. 双击启动后查看菜单栏的「鲸」与桌面浮窗。发行包使用本地 ad-hoc 签名，未经 Apple Developer ID 签名或公证。若 macOS 拦截，先确认下载来源与发布页校验值，再在「系统设置 → 隐私与安全性」允许此次打开。确认信任该副本后，也可仅对这个应用执行：

   ```sh
   xattr -dr com.apple.quarantine "/Applications/深深.app"
   ```

3. 单击人物喂一口饭，右键或菜单栏「摸摸深深」摸头，拖动人物移动浮窗，双击打开互动面板。每完成一口手动喂饭增加一点好感，每逢五点先放碗再欢呼。
4. 启动 Codex 并发起任务。桌宠读取 `$CODEX_HOME/sessions`（默认 `~/.codex/sessions`）最近 24 小时修改过的 JSONL。旧日期目录里的续聊也能被发现。自定义目录可用 `CODEX_HOME="/path/to/codex-home" "/Applications/深深.app/Contents/MacOS/Shenshen"` 启动。
5. 新近待回复的会话优先，其次是有进展的工作。可从卡片收起等待、失败或久无更新的提醒。菜单栏可暂停「Codex 状态联动」或关闭提醒音。桌宠在本机解析日志，不上传对话；会话卡可能在你的屏幕上显示项目名、命令摘要与错误，分享屏幕前可暂停联动。

## 离线体验与 GitHub Pages

直接用浏览器打开 `web-preview/index.html`。页面内置美术，可以喂饭、逐帧查看图鉴、用模拟状态体验生成和审批。发布 Pages 时，可将该目录作为静态站点根，或在仓库设置选择从 main 分支根目录发布，再访问项目 Pages 地址下的 `web-preview/`。

## 从源码构建与验收

Mac 需要 Xcode Command Line Tools（`xcode-select --install`）、Python 3.9+。在仓库根目录运行：

```sh
python3 scripts/build_preview.py
./macos-app/build_app.sh
open "build/深深.app"
python3 scripts/package_release.py
python3 scripts/check_release.py
```

构建脚本使用系统 Swift、Cocoa 和 WebKit，直接打包定版图片。应用输出在 `build/`，两份发布包输出在 `dist/`。浏览器演示也可在其他系统上用 Python 单独构建。

```sh
swiftc macos-app/Monitor.swift scripts/tests/main.swift -o build/monitor-tests
./build/monitor-tests
npm install --no-save --package-lock=false playwright
npx playwright install chromium
node scripts/tests/browser.cjs
unzip -q dist/shenshen-rice-macos-app-v1.6.zip -d build/unpacked
"build/unpacked/深深.app/Contents/MacOS/Shenshen" --verify-render
python3 scripts/tests/app_logs.py "build/unpacked/深深.app"
```

原生日志与浏览器测试只使用合成示例。WebKit 启动测试需要登录图形桌面。浏览器测试也可通过 CHROME_BIN 指定已安装的 Chrome 可执行文件。

## 仓库结构

| 目录 | 内容 |
|---|---|
| codex-pet/ | 原生清单、定版 WebP 和导入说明 |
| macos-app/ | Swift 浮窗及日志观察器、前端源码、锁定的动作资源、图标、一键构建脚本 |
| web-preview/ | 可离线使用的单文件演示页 |
| scripts/ | 网页组装、打包、发布检查与回归用例 |
| checks/ | 原生定版 WebP 的官方结构与质量报告（相对路径） |
| previews/ | 首页动图、精灵表总览与浮窗截图 |
| THIRD_PARTY_NOTICES/ | 随分发保留的四份上游许可与声明原文 |

## 原作者与参考来源 · Credits and references

- 原始鲸鱼娘形象由**上善无形**创作。[原作者发布页](https://www.bilibili.com/opus/1231977657712771073)
- 原版深深精灵来自 **Shenshen Pet contributors**，按 CC BY-NC-SA 4.0 分享。项目沿用锁定立绘、服装与动作素材，新增或改编了干饭、提醒、视线与互动。[上游素材许可](THIRD_PARTY_NOTICES/Shenshen-ASSET_LICENSE.md)
- 作者：**YunYueSama**。本项目参考其大肥鱼项目的动作与表现形式，保留原作者要求的署名及完整许可。[YunYueSama/codex-deepseek-pet](https://github.com/YunYueSama/codex-deepseek-pet)

**上游参考链。** Shenshen Pet contributors 的来源声明还记录了以下三个项目。它们是原版深深的项目谱系；本版直接使用的立绘取自上面署名的深深精灵包。[上游来源声明](THIRD_PARTY_NOTICES/Shenshen-LEGAL_NOTICE.md)

| 参考项目 | 上游记录的用途 |
|---|---|
| [PC2005-cloud/dsh-pet](https://github.com/PC2005-cloud/dsh-pet) | 较早的桌宠实现、动作与素材参考 |
| [MerZlin/dsh-pet-indesktop](https://github.com/MerZlin/dsh-pet-indesktop) | 承接上述项目的桌面版 |
| [ianlike-ui/dsh-pet-standalone](https://github.com/ianlike-ui/dsh-pet-standalone/tree/6369388f05acc2fef61abdbd9851d1fec44778c3) | 原版深深锁定的角色外观参考版本 |

**干饭姿势参考。** 创作者提供的姿势参考图指导了托碗、持筷和鼓腮咀嚼的表现。本仓库分发据此改编的动画，原始参考图由提供方保留。

## 许可

原创软件代码与构建脚本采用 MIT。角色美术、精灵表、动画、预览图与视频在可授权范围内采用 CC BY-NC-SA 4.0，分享时须署名，限非商业用途，改编后按相同方式共享。第三方权利依随附声明。本项目是独立社区作品，与 DeepSeek、OpenAI 无官方隶属、合作或代言关系。[软件许可](LICENSE) · [素材许可与改编说明](ASSET_LICENSE.md) · [第三方声明](THIRD_PARTY_NOTICES/)
