<p align="center"><img src="assets/icon-512.png" alt="BewlyCat" width="100"></p>

# BewlyCat for Safari

适用于 macOS Safari 的非官方哔哩哔哩网页扩展，基于 [keleus/BewlyCat v1.8.10](https://github.com/keleus/BewlyCat/releases/tag/v1.8.10)。可自定义 B 站首页、顶栏和播放器，保留上游的设置与功能模块。

[![GitHub Release](https://img.shields.io/github/v/release/ZaldaLL/BewlyCat-Safari?label=Release)](https://github.com/ZaldaLL/BewlyCat-Safari/releases/latest)

**[下载最新版 Safari 扩展](https://github.com/ZaldaLL/BewlyCat-Safari/releases/latest)** · [版本发布记录](https://github.com/ZaldaLL/BewlyCat-Safari/releases) · [SHA-256 校验值](https://github.com/ZaldaLL/BewlyCat-Safari/releases/latest/download/SHA256SUMS) · [查看适配补丁](Safari/upstream.diff) · [上游功能说明](README-upstream.md)

## 下载与校验

当前版本：[v1.8.10-safari.1](https://github.com/ZaldaLL/BewlyCat-Safari/releases/tag/v1.8.10-safari.1)（基于 BewlyCat v1.8.10）。

在 [Releases](https://github.com/ZaldaLL/BewlyCat-Safari/releases/latest) 中下载 `BewlyCat-1.8.10-Safari.zip` 和 `SHA256SUMS` 到同一目录，然后校验：

```sh
shasum -a 256 -c SHA256SUMS
# BewlyCat-1.8.10-Safari.zip: OK
```

请下载 Release 中的 ZIP 文件；GitHub 的绿色 Code 按钮下载的是整个源码仓库。

## 在 Mac 上临时加载

适用于提供「添加临时扩展」功能的 Safari。

1. 打开 Safari 浏览器的「设置 → 高级」，勾选「显示网页开发者功能」。
2. 在「设置 → 开发者」中点「添加临时扩展」，按系统提示完成验证。
3. 选择 `BewlyCat-1.8.10-Safari.zip`。如果浏览器自动解压了文件，选择包含 `manifest.json` 的目录。
4. 在「扩展」中启用 BewlyCat，允许访问 `bilibili.com`、`hdslb.com` 及其子域名。刷新 B 站页面，点击工具栏中的 BewlyCat 图标打开设置。

根据 [Apple 的说明](https://developer.apple.com/documentation/safariservices/running-your-safari-web-extension)，临时扩展会在 24 小时后或完全退出 Safari 时移除。安装包未经 Apple 开发者证书签名。扩展可以读取和修改授权网站的页面，并使用 Cookie 判断登录状态。请只授予所需的网站权限。

## 本地编译

使用 Node.js 24 和 pnpm 11。首次安装依赖需要联网。

```sh
pnpm install --frozen-lockfile --ignore-scripts
pnpm run build-safari
pnpm run typecheck
```

构建结果位于 `extension-safari/`。在 macOS 上使用 Command Line Tools 可进一步编译 Safari 标准扩展宿主，供本地开发测试。

```sh
bash Safari/build-macos.sh
bash Safari/check.sh "$PWD/build-macos/BewlyCat-1.8.10-Safari.zip"
```

输出位于 `build-macos/`。本地宿主仅提供启用说明、扩展状态和 Safari 设置入口。使用本地签名版本时，Safari 完全退出后会重置「允许未签名的扩展」选项。

## 适配与验证

- 识别 Safari 的简体和繁体中文语言标识，兼容不提供 Cookie 变更事件的环境。
- 将 WebKit 不支持的网络过滤正则拆分为等价规则，移除 Chromium 专有请求头，将网络规则限制在已授权的网站。
- 已在 Apple 芯片 Mac 的 Safari 27.3.1 对应 WebKit 环境验证扩展加载、后台启动、域名匹配和网络规则注册。独立的无登录会话已通过 B 站公开接口初始化。未逐项验证登录后的首页、播放器和账号操作。
- 目前仅面向 macOS Safari，未在 iOS/iPadOS 或其他浏览器中测试。

遇到问题或有适配建议，欢迎到 [Issues](https://github.com/ZaldaLL/BewlyCat-Safari/issues) 反馈，并附上 macOS / Safari 版本和复现步骤。

## 来源与许可

本仓库基于 [BewlyCat 的固定提交](https://github.com/keleus/BewlyCat/tree/93f019e454308f0724c17581518f62f3ef8d21e6)，源自 [BewlyBewly](https://github.com/BewlyBewly/BewlyBewly)。感谢 Keleus、Hakadao 和所有上游贡献者。此适配由社区独立维护。

使用及再分发请遵守[上游自定义许可证](LICENSE)，包括禁止将扩展封装为独立客户端的条款。本仓库只提供网页扩展和源码，不提供 DMG 或独立桌面应用。
