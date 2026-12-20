# macOS Native Touch Bridge

[English](README.md) · **简体中文**　|　[配置指南](PORTING.zh-CN.md) · [复制 AI 适配提示词](AI_PROMPT.zh-CN.txt)

**让第三方电容触控屏支持 macOS 原生多点触控。**

大家好，我是[缸缸在干嘛](https://space.bilibili.com/21401670)，一名来自中国的 B 站科技区 UP 主，平时喜欢研究消费电子、AI，以及各种有意思的软硬件。

最近，我把手头的一块第三方电容触控屏接到 Mac 上，发现它只能以鼠标模式工作。手指点到哪里，鼠标就跟到哪里，也没办法使用双指缩放等手势。

于是我想，既然 macOS 27 已经具备原生触控能力，能不能让第三方触控屏也接入这套系统？

经过一番折腾，成功了。

我把实现思路和驱动源码分享在这里。如果你也有一块触控屏，可以借助 AI，参考本项目为自己的设备进行适配。

## 1. 支持情况

**这块屏已经完整跑通了 macOS 原生多点触控。** 驱动将每根手指的触点交给系统，macOS 将这块屏识别为触摸屏，AppKit 应用能直接收到原生触摸事件（`NSTouchTypeDirect`）。具体支持哪些手势由应用决定。

实测设备为 M4 Max MacBook Pro、macOS 27.2.1 和一块 CFORCE 屏（USB `27c6:0529`）。仓库提供源码，需要按设备配置并自行签名，没有通用安装包。

## 2. 如何配置和使用

### 先测你的屏幕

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

### 配置并启用驱动

按[配置指南](PORTING.zh-CN.md)查 USB 触控接口和显示器 UUID，填写设备参数，再用 Xcode 编译签名。安装前请核对系统限制，保留独立鼠标和键盘。

打开签名后的 `PanelTest.app`，选择「启用测试」。重新连接屏幕，运行 `python3 status.py`。看到 `Primary usage: 13 4` 后再启动菜单栏工具。

### 使用菜单栏工具

配置好[菜单栏工具](PORTING.zh-CN.md#menu)后打开它。屏幕和驱动就绪时，工具会自动开启「原生触控」。再运行一次触摸测试，确认「直接触摸」计数增加。

| 想做什么 | 菜单操作 |
| --- | --- |
| 登录后自动启用 | 勾选「登录时启动」 |
| 暂时用鼠标模式 | 选择「鼠标模式」。手动选「原生触控」或重新连接屏幕即可恢复 |
| 停用并卸载 | 取消「登录时启动」，切到「鼠标模式」并确认生效，退出菜单工具。重新打开 `PanelTest.app`，选择「卸载」 |

## 3. 如何让 AI 适配你的屏幕

1. 用 AI 编程工具打开下载好的项目，接好触控屏。
2. 打开[中文提示词](AI_PROMPT.zh-CN.txt)，点击文件右上角的复制按钮，粘贴给 AI。已安装菜单工具的用户也可以选「关于 CFORCE 触控 → 复制 AI 适配提示词」。
3. 先让 AI 只读检查设备。确认匹配的是你的触控屏，并且能切回鼠标模式，再进行安装。

## 4. 已知限制与注意事项

- 不同屏幕的触点格式和模式切换命令可能不同。确认协议前请勿启动菜单栏工具，它会自动尝试切换模式。
- 测试机启用了未公开的 `SupportExternalTouchscreen`，SIP 原本已关闭。默认系统配置下的兼容性尚未验证，请保留系统安全保护。

[MIT 许可](LICENSE) · 感谢 [glasses666 的外接触控研究](https://github.com/glasses666/macos27-external-touch) 提供显示器绑定思路。
