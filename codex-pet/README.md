# 安装深深到 Codex

下载 Release 的 `shenshen-rice-codex-pet-v1.6.zip` 并解压。把其中的 `shenshen-rice` 文件夹复制到 `$CODEX_HOME/pets/`。没有设置 CODEX_HOME 时，macOS 和 Linux 使用 `~/.codex/pets/`，Windows 使用 `%USERPROFILE%\.codex\pets\`。从源码安装时把本目录中的 pet.json 和 spritesheet.webp 放入同名子目录即可。

最终布局应为 `pets/shenshen-rice/pet.json` 和 `pets/shenshen-rice/spritesheet.webp`。进入 Codex 的宠物选择器，选中「深深 · 干饭版」并打开宠物展示。如果列表没有刷新，重新打开客户端。支持 work-pets 账户宠物的客户端也可以通过插件导入同一张精灵表并选为当前宠物。本地目录副本和账户记录分别保存。

本包采用 spriteVersionNumber 2，1536×2288 共 11 行，每格 192×208。原生 1.6.1 待机修订收录在项目 v1.6 Release。待机六帧，工作时第 7 行端碗干饭，核对时第 8 行抱本打勾；这两个行号均从 0 起算。客户端决定何时切换和循环动作。若只看到首帧，请检查系统或客户端是否启用了减弱动态效果，并将鼠标移开以退出视线跟随。

请随包保留素材署名与第三方声明。完整安装、互动版区别与上游链接见项目首页。

## English · Install the native pet

Unzip the native release and copy the entire `shenshen-rice` folder into `$CODEX_HOME/pets/`. The defaults are `~/.codex/pets/` on macOS and Linux and `%USERPROFILE%\.codex\pets\` on Windows. If installing from source, put this folder’s manifest and WebP in a subfolder named `shenshen-rice`. Select **深深 · 干饭版** in the Codex pet picker, then show the pet. Reopen Codex if the picker has not refreshed. Clients with account-level work-pets support can also import the atlas through the plugin. Local and account selections are stored separately.

This v2 sheet has 11 rows of 192×208 cells. Shenshen idles on row 0, eats on row 7, and checks a laptop on row 8. Codex controls playback. If she appears frozen, move the pointer away and check Reduce Motion settings.

Original design by 上善无形, original sprites by Shenshen Pet contributors, movement reference by YunYueSama. Keep the supplied licenses and notices when sharing. [Full credits and English guide](https://github.com/lzr-pkusky/shenshen-rice-pet/blob/main/README.en.md) · [Upstream movement reference](https://github.com/YunYueSama/codex-deepseek-pet)
