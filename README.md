# macOS Native Touch Bridge

**English** · [简体中文](README.zh-CN.md)　|　[Port your display with AI](PORTING.md) · [Ganggang on Bilibili](https://space.bilibili.com/21401670)

**Native macOS multi-touch for third-party USB touchscreens.** This project includes a DriverKit driver for one CFORCE capacitive display, a menu bar switch and an AppKit touch probe. Other panels need their own hardware mapping.

## Why I built this

There was just enough room between the two halves of my split keyboard for a spare capacitive touchscreen. I wanted a little control panel where I could tap a shortcut or glance down to check the progress of an AI task.

I plugged the display into my Mac and tapped it. My pointer jumped from the main monitor to my fingertip. I tried pinching with two fingers. Nothing happened.

If I’m editing a video, I’d like to leave the pointer on the timeline while I use the smaller screen with my other hand. **Could I get macOS to track each finger directly?**

## The 227 frames that went nowhere

In one test the driver sent 227 frames and the system received all 227. Nothing on screen moved. Then I spotted how WindowServer had classified my display. It was a pen.

This panel shares one USB interface between pen and finger input. In version eight I kept the original interface match. When registering the HID event service, I bound it to the display and advertised both touchscreen and finger usages. WindowServer finally changed its classification from `pen` to `touchScreen`.

**Test setup**　M4 Max MacBook Pro · macOS 27.2.1 · CFORCE · USB `27c6:0529`

In a 45-second test the driver decoded 439 reports into 422 valid event frames. The AppKit window received **23 direct touch callbacks** and recognized 2 taps, 9 pans and 6 pinches. These counters measure different stages. A single gesture can span many frames.

## How the bridge works

| Stage | What this panel needs | Source |
| --- | --- | --- |
| USB interface | Match the existing pen interface at `0x0D / 0x02`. Leave the separate mouse interface alone. | [Info.plist](Driver/Info.plist) |
| Contacts | Track each contact ID through touch, movement and release. Normalize X and Y. | [Contacts.hpp](Driver/Contacts.hpp) |
| HID event service | Set `displayUUID` and publish touchscreen `0x0D / 0x04` and finger `0x0D / 0x22` usages. | [CFPanel.cpp](Driver/CFPanel.cpp) |
| AppKit | Check for `NSTouchTypeDirect` in the gesture recognizer delegate. | [TouchProbe.m](TouchProbe.m) |

The [menu bar app](Menu/main.m) switches between mouse and touch modes, supports launch at login and checks the device after reconnecting. It waits for the target display and touch service before enabling multi-touch.

## Try the tests without installing a driver

These tests send no commands to the USB device. From the repository root on a Mac with Xcode and the macOS 27 SDK, run the following commands.

```sh
out=$(mktemp -d)
clang++ -std=c++17 -fsanitize=address,undefined test.cpp -o "$out/contacts"
"$out/contacts" && echo "Contact parser passed"

clang -fobjc-arc -framework AppKit TouchProbe.m -o "$out/TouchProbe"
"$out/TouchProbe" --check && "$out/TouchProbe"
```

Move the test window to the touchscreen, then tap, drag and pinch inside it. Watch the large **直接触摸** counter or the `direct=` value in Terminal. A mouse or trackpad can also trigger the lower gesture counters. With no touchscreen connected, run just the parser and the probe’s `--check` mode to verify the window and recognizer setup.

## Porting to another screen

Start with the [AI porting guide](PORTING.md). It includes a prompt you can copy and a checklist for tracing a touch from USB to AppKit. The sample driver is called `CFPanel` in the source.

**This is reference code for one display.** There is no universal installer. The public example uses an all-zero display UUID, a placeholder location of `0xFFFFFFFF` and example bundle IDs. Check your own hardware even if you have the same model.

- Report layouts, coordinate ranges and mode switching commands can vary by controller.
- The test Mac had the undocumented `SupportExternalTouchscreen` feature enabled. System Integrity Protection (SIP) was already off. I haven't tested the default security configuration or established that disabling SIP is necessary. Keep system protections enabled and have a separate mouse and keyboard available.
- I used development signing. Installing your own build requires your own team, identifiers, DriverKit entitlements and provisioning profiles. A macOS update may change how external touch works.

## About me

I’m Ganggang, the tech creator behind [缸缸在干嘛 on Bilibili](https://space.bilibili.com/21401670). I make videos about consumer tech and experiment with the gear on my desk. On GitHub I share tools I build for my workspace and video editing, along with the mistakes that taught me how they work.

## References and thanks

[Apple · AppKit gestures](https://developer.apple.com/documentation/appkit/adopting-gesture-recognizers-in-your-app) · [HIDDriverKit touch events](https://developer.apple.com/documentation/hiddriverkit/iouserhideventservice/dispatchdigitizertouchevent) · [DriverKit entitlements](https://developer.apple.com/documentation/driverkit/requesting-entitlements-for-driverkit-development)

Thanks to [glasses666’s external touch research](https://github.com/glasses666/macos27-external-touch) for the lead on binding the display when the service registers. For an approach that uses virtual HID, see [Virtual Touch](https://github.com/kduma-OSS/SWIFT-Virtual-Touch-Driver).

[MIT License](LICENSE) · [@GGZGM](https://github.com/GGZGM)
