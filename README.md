# macOS Native Touch Bridge

**English** · [简体中文](README.zh-CN.md)　|　[Setup guide](PORTING.md) · [Copy the AI porting prompt](AI_PROMPT.txt)

**Bring native macOS multi-touch to third-party capacitive touchscreens.**

Hi, I'm [Ganggang (缸缸在干嘛)](https://space.bilibili.com/21401670), a tech content creator on Bilibili, one of China's largest video platforms. I enjoy exploring consumer electronics, AI, and interesting hardware and software projects.

When I connected a third-party capacitive touchscreen to my Mac, it only worked in mouse mode. The pointer followed my finger wherever I tapped, and I couldn’t pinch to zoom.

That got me wondering. Could I get macOS 27 to handle touches from an external display through its native touch system?

After some tinkering, it worked.

I’m sharing the approach and driver source here so you can use an AI coding assistant to adapt it to your own screen.

## 1. Compatibility

**Native macOS multi-touch works end to end on the tested display.** The driver passes individual finger contacts to macOS, the system recognizes the display as a touchscreen, and AppKit receives direct touch events (`NSTouchTypeDirect`). Each app decides which gestures to support.

I tested one CFORCE display (USB `27c6:0529`) with an M4 Max MacBook Pro running macOS 27.2.1. You’ll need to configure the source for your hardware and sign your own build. There’s no universal installer.

## 2. Setup and use

### Test your screen first

Connect video and USB touch data. On a Mac with Xcode and the macOS 27 SDK, run these commands in Terminal. The test window works without installing a driver.

```sh
git clone https://github.com/GGZGM/macOS-Native-Touch-Bridge.git
cd macOS-Native-Touch-Bridge
```

```sh
out=$(mktemp -d)
clang -fobjc-arc -framework AppKit TouchProbe.m -o "$out/TouchProbe" &&
  "$out/TouchProbe"
```

Move the window to the touchscreen. Tap it, then pinch with two fingers.

- **The large 直接触摸 counter increases** or Terminal shows a rising `direct=` count. AppKit already receives direct touch. Try your target app before installing a driver.
- **Only the pointer moves or the lower counters change.** Continue with the USB checks. A mouse or trackpad can trigger the lower counters too.

### Configure and activate the driver

Use the [setup guide](PORTING.md) to identify the USB interface and display UUID, configure the driver and sign it in Xcode. Check the system requirements and keep a separate mouse and keyboard available before installing.

Open the signed `PanelTest.app` and select **启用测试** (Activate). Reconnect the display and run `python3 status.py`. Look for `Primary usage: 13 4` before starting the menu bar app.

### Use the menu bar app

Build and open the [menu bar app](PORTING.md#menu). It enables **原生触控** (Native touch) when the display and driver are ready. Repeat the touch test and check that `direct=` increases.

| Goal | Menu action |
| --- | --- |
| Start at login | Check **登录时启动** (Launch at login). |
| Temporarily use mouse mode | Select **鼠标模式** (Mouse mode). Select **原生触控** or reconnect the screen to restore touch. |
| Stop and uninstall | Disable launch at login, switch to mouse mode, confirm it works and quit the menu app. Reopen `PanelTest.app` and choose **卸载** (Uninstall). |

## 3. Adapt your screen with AI

1. Connect your screen and open the cloned project in your AI coding tool.
2. Open the [English prompt](AI_PROMPT.txt), use the copy button at the top right of the file and paste it into your assistant. The menu bar app also offers a [Chinese prompt](AI_PROMPT.zh-CN.txt) under **关于 CFORCE 触控 → 复制 AI 适配提示词**.
3. Start with a read-only inspection. Before installing, confirm the driver matches your touchscreen and you can restore mouse mode.

## 4. Known limitations and precautions

- Contact layouts and mode commands vary by controller. Verify the protocol before opening the menu bar app. It attempts to switch modes automatically.
- The test Mac had the undocumented `SupportExternalTouchscreen` feature enabled and SIP was already off. Compatibility with default settings is unverified. Keep system protections enabled.

[MIT License](LICENSE) · Thanks to [glasses666](https://github.com/glasses666/macos27-external-touch) for the display binding approach.
