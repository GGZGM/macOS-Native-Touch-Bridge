# macOS Native Touch Bridge

**English** · [简体中文](README.zh-CN.md)　|　[Setup and AI porting guide](PORTING.md) · [Ganggang on Bilibili](https://space.bilibili.com/21401670)

Use native macOS multi-touch on a third-party USB capacitive touchscreen. The sample handles taps, drags and two-finger pinches.

**Compatibility**　Tested on one CFORCE display (USB `27c6:0529`) with an M4 Max MacBook Pro running macOS 27.2.1. This is source code. You’ll need to configure it for your hardware and sign your own build. There’s no universal installer.

## 1. Test your screen first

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

## 2. Configure and activate the driver

Use the [setup guide](PORTING.md) to identify the USB interface and display UUID, configure the driver and sign it in Xcode. The guide includes a prompt for AI coding assistants. Check the system requirements and keep a separate mouse and keyboard available before installing.

Open the signed `PanelTest.app` and select **启用测试** (Activate). Reconnect the display and run `python3 status.py`. Look for `Primary usage: 13 4` before starting the menu bar app.

## 3. Use the menu and restore mouse mode

Build and open the [menu bar app](PORTING.md#menu). It enables **原生触控** (Native touch) when the display and driver are ready. Repeat the test in step 1 and check that `direct=` increases.

| Goal | Menu action |
| --- | --- |
| Start at login | Check **登录时启动** (Launch at login). |
| Temporarily use mouse mode | Select **鼠标模式** (Mouse mode). Select **原生触控** or reconnect the screen to restore touch. |
| Stop and uninstall | Disable launch at login, switch to mouse mode, confirm it works and quit the menu app. Reopen `PanelTest.app` and choose **卸载** (Uninstall). |

[MIT License](LICENSE) · Thanks to [glasses666](https://github.com/glasses666/macos27-external-touch) for the display binding approach.
