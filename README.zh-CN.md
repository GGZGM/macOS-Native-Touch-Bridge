# macOS Native Touch Bridge

[English](README.md) · **简体中文**　|　[配置与 AI 适配指南](PORTING.zh-CN.md) · [B 站 · 缸缸在干嘛](https://space.bilibili.com/21401670)

让 macOS 直接接收第三方 USB 电容触控屏的多点触摸，支持轻点、拖动和双指捏合。

**适用范围**　仅在 M4 Max MacBook Pro、macOS 27.2.1 和一块 CFORCE 屏（USB `27c6:0529`）上实测。仓库提供源码，需要按设备配置并自行签名，没有通用安装包。

## 1. 先测你的屏幕

连好视频和 USB 触控数据线。在装有 Xcode 和 macOS 27 SDK 的 Mac 上打开终端，下载源码并运行测试窗口。这一步无需安装驱动。

```sh
git clone https://github.com/GGZGM/macOS-Native-Touch-Bridge.git
cd macOS-Native-Touch-Bridge
```

```sh
out=$(mktemp -d)
clang -fobjc-arc -framework AppKit TouchProbe.m -o "$out/TouchProbe" &&
  "$out/TouchProbe"
```

把窗口拖到触控屏上，点一下，再用两根手指捏合。

- **「直接触摸」计数增加**　这个窗口已收到原生触控，先试用目标应用，可以跳过驱动安装。
- **只有鼠标移动，或只有下排手势计数增加**　继续检查触控接口。鼠标和触控板也能触发下排计数。

## 2. 配置并启用驱动

按[配置指南](PORTING.zh-CN.md)查 USB 触控接口和显示器 UUID，填写设备参数，再用 Xcode 编译签名。指南里有可直接交给 AI 的提示词。安装前请核对系统限制，保留独立鼠标和键盘。

打开签名后的 `PanelTest.app`，选择「启用测试」。重新连接屏幕，运行 `python3 status.py`。看到 `Primary usage: 13 4` 后再启动菜单栏工具。

## 3. 使用和恢复

配置好[菜单栏工具](PORTING.zh-CN.md#menu)后打开它。屏幕和驱动就绪时，工具会自动开启「原生触控」。再运行第一步的测试，确认「直接触摸」计数增加。

| 想做什么 | 菜单操作 |
| --- | --- |
| 登录后自动启用 | 勾选「登录时启动」 |
| 暂时用鼠标模式 | 选择「鼠标模式」。手动选「原生触控」或重新连接屏幕即可恢复 |
| 停用并卸载 | 取消「登录时启动」，切到「鼠标模式」并确认生效，退出菜单工具。重新打开 `PanelTest.app`，选择「卸载」 |

[MIT 许可](LICENSE) · 感谢 [glasses666 的外接触控研究](https://github.com/glasses666/macos27-external-touch) 提供显示器绑定思路。
