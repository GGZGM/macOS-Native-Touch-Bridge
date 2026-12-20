# macOS Native Touch Bridge

[English](README.md) · **简体中文**　|　[用 AI 适配你的屏幕](PORTING.zh-CN.md) · [B 站 · 缸缸在干嘛](https://space.bilibili.com/21401670)

**让第三方 USB 电容触控屏接入 macOS 原生多点触控。** 这里分享的是一块 CFORCE 屏幕的 DriverKit 驱动源码、测试工具和适配过程。其他屏幕需要按硬件单独适配。

## 为什么做这个项目

我平时用分体键盘，两半键盘之间刚好空出一块地方。手边正好有块第三方电容触控屏，我就想把它放在中间，做个桌面控台。抬手点一下就能执行快捷指令，低头就能看到 AI 手里的活儿干到哪了。

接上 Mac，第一下就发现不太对。手指在小屏上一点，主屏上的鼠标指针也跟着跑了过去。想用两根手指把画面放大，没反应。

比如剪视频的时候，我希望鼠标指针能留在时间线上，另一只手照常操作小屏。**能不能让 macOS 直接收到每根手指的位置和动作？**

## 从 227 帧没反应，到双指捏合生效

有一次，驱动发出了 227 帧，系统也收到了 227 帧，屏幕上却什么都没发生。回头看 WindowServer 的记录，才发现系统把它认成了一支笔。

这块屏的笔和手指共用一个 USB 接口。到了第八版，我保留了原来的接口匹配方式，在注册 HID 事件服务时，把触控数据绑定到对应的显示器，同时声明触摸屏和手指两种用途。WindowServer 终于把它从 `pen` 归到了 `touchScreen`。

**实测环境**　M4 Max MacBook Pro · macOS 27.2.1 · CFORCE · USB `27c6:0529`

一次 45 秒的测试里，驱动从 439 份报告中解析出 422 帧有效事件。AppKit 测试窗口收到了 **23 次直接触摸回调**，识别出 2 次点击、9 次平移和 6 次捏合。一个手势可以跨很多帧，所以这几组数字的含义各不相同。

## 代码从哪里看

| 层级 | 这块屏上的做法 | 在哪里看 |
| --- | --- | --- |
| USB 输入 | 匹配原来的 `0x0D / 0x02` 笔接口，保留独立的鼠标接口 | [Info.plist](Driver/Info.plist) |
| 触点解析 | 按触点 ID 跟踪按下、移动、抬起，将坐标归一化 | [Contacts.hpp](Driver/Contacts.hpp) |
| HID 事件服务 | 设置 `displayUUID`，发布 `0x0D / 0x04` 触摸屏和 `0x0D / 0x22` 手指用途 | [CFPanel.cpp](Driver/CFPanel.cpp) |
| AppKit | 用手势识别器检查 `NSTouchTypeDirect`，区分真正收到的触点和普通鼠标事件 | [TouchProbe.m](TouchProbe.m) |

[菜单栏工具](Menu/main.m)负责手动切换、登录启动和重连恢复。它只在目标屏幕和触控服务就绪后开启多点模式。

## 先跑测试

下面两项不需要安装驱动，不向 USB 设备写入数据。在装有 Xcode 和 macOS 27 SDK 的 Mac 上，从仓库根目录执行。

```sh
out=$(mktemp -d)
clang++ -std=c++17 -fsanitize=address,undefined test.cpp -o "$out/contacts"
"$out/contacts" && echo "Contact parser passed"

clang -fobjc-arc -framework AppKit TouchProbe.m -o "$out/TouchProbe"
"$out/TouchProbe" --check && "$out/TouchProbe"
```

把测试窗口拖到要验证的屏幕，轻点、滑动、双指捏合。重点看上排的「直接触摸」是否增加。下排手势也可能由鼠标或触控板触发。没有触控屏时可以只运行 `--check` 验证窗口和识别器配置。

## 换一块屏幕

**这是硬件适配参考源码。** 公开版用全零 UUID、`0xFFFFFFFF` 接口位置和示例 Bundle ID 占位，不提供通用安装包。即使用同款屏幕，也需要核对本机参数。打开[中文适配指南](PORTING.zh-CN.md)，把开头的提示词复制给 AI，从只读检查开始。源码里的 `CFPanel` 是这块屏的示例驱动名。

- 当前只实测过一台 M4 Max MacBook Pro 和一块 CFORCE 屏。控制器报告布局、坐标范围与模式切换命令都可能因设备而异。
- 测试机启用了未公开的 `SupportExternalTouchscreen` 功能，SIP 原本已关闭。未验证默认安全配置，也未证明关闭 SIP 是必要条件。请保留系统安全保护和独立的鼠标、键盘。
- 测试使用开发签名。安装需要自己的开发团队、应用标识、DriverKit 权限和描述文件。系统更新可能改变外接触控行为。

## 关于我

我是缸缸，B 站科技区 UP 主 [缸缸在干嘛](https://space.bilibili.com/21401670)。平时拍数码产品，也喜欢拿手边的设备做实验。这里会分享我给自己的桌面和剪辑工作流做的小工具，以及折腾过程中踩过的坑。

## 参考与致谢

[Apple · AppKit gestures](https://developer.apple.com/documentation/appkit/adopting-gesture-recognizers-in-your-app) · [HIDDriverKit touch events](https://developer.apple.com/documentation/hiddriverkit/iouserhideventservice/dispatchdigitizertouchevent) · [DriverKit entitlements](https://developer.apple.com/documentation/driverkit/requesting-entitlements-for-driverkit-development)

感谢 [glasses666 的外接触控研究](https://github.com/glasses666/macos27-external-touch)，这份记录让我们把注意力放到了服务注册时的显示器绑定。另可参考使用虚拟 HID 的 [Virtual Touch](https://github.com/kduma-OSS/SWIFT-Virtual-Touch-Driver)。

[MIT License](LICENSE) · [@GGZGM](https://github.com/GGZGM)
