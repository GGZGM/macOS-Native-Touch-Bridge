# CFPanel

**Native multi-touch on an external USB display for macOS 27.**
A DriverKit reference implementation for one CFORCE panel, with an AppKit probe and a menu bar switch. [Porting guide for AI coding agents →](PORTING.md)

**macOS 27.2.1** · **HIDDriverKit** · **CFORCE / 27C6:0529** · **MIT**

我想在分体键盘中间放一块触摸屏，做一个桌面控台。屏幕接上 Mac，手指一点，鼠标就跟着跑。换到多点模式后，手指数据有了，屏幕却完全没反应。

最有意思的一次测试里，驱动发出 227 帧，系统也收到了 227 帧，画面依然没动。直到我看见 macOS 给它的分类是 `pen`。

## 让系统看见一块触摸屏

这块屏把笔和手指放在同一个 USB 接口。我的做法是保留驱动对物理接口的匹配，在事件服务注册时绑定显示器，并单独声明触摸屏和手指用途。

| 层级 | 这块屏上的做法 | 在哪里看 |
| --- | --- | --- |
| USB 输入 | 匹配原来的 `0x0D / 0x02` 笔接口，保留独立的鼠标接口 | [Info.plist](Driver/Info.plist) |
| 触点解析 | 按触点 ID 跟踪按下、移动、抬起，将坐标归一化 | [Contacts.hpp](Driver/Contacts.hpp) |
| HID 事件服务 | 设置 `displayUUID`，发布 `0x0D / 0x04` 触摸屏和 `0x0D / 0x22` 手指用途 | [CFPanel.cpp](Driver/CFPanel.cpp) |
| AppKit | 用手势识别器检查 `NSTouchTypeDirect`，区分真正收到的触点和普通鼠标事件 | [TouchProbe.m](TouchProbe.m) |

**V8 实测**　WindowServer 分类从 `pen` 变成 `touchScreen`。一次 45 秒测试中，439 份报告产生 422 帧有效事件。测试窗口收到 23 次直接触摸回调，识别 2 次点击、9 次平移、6 次捏合。一次手势可以跨很多帧。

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

**这是硬件适配参考源码。** 公开版用全零 UUID、`0xFFFFFFFF` 接口位置和示例 Bundle ID 占位，不提供通用安装包。即使用同款屏幕，也需要核对本机参数。先把 [PORTING.md](PORTING.md) 交给 AI，再结合自己的设备报告做适配。

- 当前只实测过一台 M4 Max MacBook Pro 和一块 CFORCE 屏。控制器报告布局、坐标范围与模式切换命令都可能因设备而异。
- 测试机启用了未公开的 `SupportExternalTouchscreen` 功能，SIP 原本已关闭。未验证默认安全配置，也未证明关闭 SIP 是必要条件。请保留系统安全保护和独立的鼠标、键盘。
- 测试使用开发签名。安装需要自己的开发团队、应用标识、DriverKit 权限和描述文件。系统更新可能改变外接触控行为。

## References

[Apple · AppKit gestures](https://developer.apple.com/documentation/appkit/adopting-gesture-recognizers-in-your-app) · [HIDDriverKit touch events](https://developer.apple.com/documentation/hiddriverkit/iouserhideventservice/dispatchdigitizertouchevent) · [DriverKit entitlements](https://developer.apple.com/documentation/driverkit/requesting-entitlements-for-driverkit-development)

感谢 [glasses666 的外接触控研究](https://github.com/glasses666/macos27-external-touch)，这份记录让我们把注意力放到了服务注册时的显示器绑定。另可参考使用虚拟 HID 的 [Virtual Touch](https://github.com/kduma-OSS/SWIFT-Virtual-Touch-Driver)。

[MIT License](LICENSE) · [@GGZGM](https://github.com/GGZGM)
