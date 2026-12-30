# NOTICE — Terminus 控制台

本 App 基于 Terminus 与 worse_query，并按 GPLv3 发布。对应源码随交付提供（`TerminusConsole-1.0-source.zip`）。

## Terminus

- Terminus：面向 iOS 27.x 的 ANE 内核读写与 Duo RemoteCall 工程。
- 作者与贡献者：0xjohnny（ANE 内核漏洞）、@ecc521（freed-page KASLR slide resolver）、forcequit（RemoteCall 工作）、htrowii（ANE 研究）、weezerOSINT（Zword）。
- 许可：GNU GPLv3；按 Terminus `readme.md`，对 Dopamine 及由其派生的 MIT 开源分支有例外说明。
- 源码：随附源码包的 `sources/`、`third_party/`、`resources/`、`readme.md`、`LICENSE.txt`。

## worse_query

- worse_query：iOS 26.0–26.7.2 / 27.2 的 sandbox escape PoC。
- 作者：Taj C（forcequit），GitHub `forcequitOS/worse_query`。
- 许可：GNU GPLv3。完整文本见 App 包内 `LICENSE_worse_query.txt`。

## SnowHelper（降雪功能参考）

- **SnowHelper**：在未越狱 iPhone 的主屏 / 锁屏 / Dock 上实现 CAEmitterLayer 降雪的 Terminus 衍生工程。
- 作者：[GitHub @jiuyi155](https://github.com/jiuyi155/SnowHelper)。
- 许可：GNU GPLv3。
- 本项目参考其公开的功能范围、参数取值与实现思路（颜色、密度、速度、风力、雪在图标前后、Dock/锁屏降雪、停止与热更新、按图层名清理旧雪层），用本工程现有的 Duo RemoteCall 架构独立实现；未复制 SnowHelper 的贴图素材或成段代码。
- SnowHelper 本身也注明其降雪参数与分层思路逆向自越狱插件 Stella，其原版贴图版权归 Stella 作者所有。

## MIT 组件（Terminus 内嵌）

### libgrabkernel2

Copyright 2024 Alfie CG

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the “Software”), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED “AS IS”, WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

### partial

MIT License

Copyright (c) 2024 Dhinak G

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

## 其他 Terminus 致谢

按 Terminus `readme.md` 的 Credits 部分：XPF（opa334）、darksword-kexploit-fun（wh1te4ever）、Dopamine（opa334）、libkrw（Siguza）。相关许可与源码见 Terminus 工程及其随附源码。

## 本项目原创部分

- `ConsoleNative*.swift` 原生界面、`BackgroundKeepAlive.swift`、桌面套装 module 8 的 Objective-C 注入代码。
- `plugins/snowflake*.png` 雪花贴图（纯白、冰蓝、樱粉、流金、深色，各含柔化版）：由 `tools/gen_snow.py` 自绘生成，非 Stella 或 SnowHelper 素材。
- `silence.wav`：自生成的 44.1 kHz 单声道静音文件。
- `appicon-1024.png` 图标与 `sign_console.sh`。
- 这些原创代码同样按 GPLv3 发布。

## 旧越狱插件参考（仅参考做法，未复制代码）

- **Stella**（yandevelop/Stella）：雪花动画思路。Stella 的源码许可限制再分发，本项目**未使用**其代码或雪花素材，降雪为独立实现。
- **NoLabelsX**（HaydarReiss31/NoLabelsX，GPL-3.0）：通过隐藏图标标签子视图实现无标签桌面。
- **iiKit**（IiemB/iiKit）：`SBIconView` 的标签隐藏与透明 Dock 做法。
- **TruthfulDock**（exoticswingset/TruthfulDock，MIT）：`SBDockView -setBackgroundAlpha:`。
- **Kage112**（Mojave/Kage112）：隐藏页面圆点。
- **Genesis 4**（ItzNebbs）：隐藏状态栏、Dock、页面圆点的效果思路。

## 说明

本工程是全新的 UI 与桌面效果实现，不包含 Lara 的代码或素材。旧的 Lara 工具箱不再作为交付物。
