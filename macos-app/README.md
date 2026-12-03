# 深深.app 使用说明

解压 macOS 发布包后，将「深深.app」拖入「应用程序」并双击启动。支持 macOS 12+、Intel 及 Apple Silicon。若系统拦截首次打开，在核对发行来源与校验值后，可从「系统设置 → 隐私与安全性」允许此次打开。此包仅有本地 ad-hoc 签名。确认信任下载的副本后，也可执行：

```sh
xattr -dr com.apple.quarantine "/Applications/深深.app"
```

- 单击喂饭，右键摸摸，拖动移动，双击切换到互动面板。菜单栏「鲸」也能摸摸、切换面板或退出。
- 开启 Codex 时，深深在本机读取最近 24 小时更新过的会话，推理时思考，生成时端碗，审批或失败时提醒。通过菜单栏可暂停联动与声音。
- 默认读取 `~/.codex/sessions`。自定义 CODEX_HOME 时，可在设好该环境变量的终端启动应用包内的 `Contents/MacOS/Shenshen`。
- 用户偏好与好感保存在本机。提醒可能显示项目名和命令摘要，分享屏幕前可暂停联动。构建与开发方法见源码仓库首页。

角色原作者为上善无形，原版精灵由 Shenshen Pet contributors 制作。动作参考作者为 YunYueSama，仓库为 https://github.com/YunYueSama/codex-deepseek-pet 。请保留随附的 LICENSE、ASSET_LICENSE.md 与 THIRD_PARTY_NOTICES。

## English · Run the Mac companion

Unzip the Mac release, drag **深深.app** to Applications and open it. The app supports macOS 12 or later on Apple Silicon and Intel. It is ad-hoc signed. If Gatekeeper blocks it, check the release checksum and allow this copy in **System Settings → Privacy & Security**. The quarantine command above applies only to the app at that path.

Click to feed, right-click to pet, drag to move, and double-click to open the panel. The **鲸** menu can pet the character, pause Codex monitoring, mute alerts or quit. The app reads locally modified Codex sessions from the last 24 hours under `~/.codex/sessions`. For a custom location, set `CODEX_HOME` and launch `Contents/MacOS/Shenshen` from that terminal. Preferences and affection are stored locally. Session cards can display project names and command summaries on screen.

Original design by 上善无形, original sprites by Shenshen Pet contributors, movement reference by YunYueSama. Keep the supplied licenses and notices when sharing. [Full credits and English guide](https://github.com/lzr-pkusky/shenshen-rice-pet/blob/main/README.en.md) · [Upstream movement reference](https://github.com/YunYueSama/codex-deepseek-pet)
