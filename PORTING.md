# Configure your touchscreen

**English** · [简体中文](PORTING.zh-CN.md)　|　[Back to the quick start](README.md)

Run the commands from the repository root. Step 1 reads device information. Step 2 changes local source files. Step 3 separates the unsigned build check from installation.

**Before installing**　You need Apple development signing and the system extension and DriverKit entitlements. The test Mac had the undocumented `SupportExternalTouchscreen` feature enabled and SIP was already off. Compatibility with default settings is unverified. Keep system protections enabled and a separate mouse and keyboard available.

<details>
<summary>Using a coding assistant? Copy this prompt</summary>

> Follow this guide to adapt my USB touchscreen. Start with read-only checks of displays, USB interfaces, HID descriptors and reports. Ask me to choose if there are multiple candidates. List observed values and unknowns. Keep security settings intact and leave my keyboard and mouse available. Never send the sample mode command blindly. Write synthetic report tests before editing the parser. Show me the match criteria and recovery plan, then wait for approval before installation. Use TouchProbe to check one finger, two fingers and release. Test reconnection and mouse mode. Keep UUIDs, serial numbers, raw logs and signing assets local.

</details>

## 1. Identify the USB interface and display UUID

```sh
hidutil list
xcrun swift - <<'SWIFT'
import AppKit
for s in NSScreen.screens {
    guard let id = s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID,
          let uuid = CGDisplayCreateUUIDFromDisplayID(id)?.takeRetainedValue() else { continue }
    print(s.localizedName, CFUUIDCreateString(nil, uuid)! as String)
}
SWIFT
```

In the `Devices:` section, record the first five columns for the digitizer. The sample uses vendor `0x27c6`, product `0x529` and physical usage page/usage `13/2`. Leave the `1/2` mouse interface alone. The second command lists display names and UUIDs. If the mapping is unclear, compare the output with the target display connected and disconnected.

## 2. Set your hardware and app identifiers

| Setting | Where | Change |
| --- | --- | --- |
| Display UUID | [Driver/Info.plist](Driver/Info.plist), [Driver/CFPanel.cpp](Driver/CFPanel.cpp), [Menu/main.m](Menu/main.m) | Replace all three zero UUIDs with the same display UUID. |
| USB location | `Driver/Info.plist`, `Menu/main.m` | Replace `4294967295` in the plist and both instances of `0xFFFFFFFF` in the menu code with your `LocationID`. Use decimal in the plist. Hex works in code. |
| USB match | `CFPanel` in `Driver/Info.plist`, `watchDevices` in `Menu/main.m` | Set `VendorID`, `ProductID`, `PrimaryUsagePage` and `PrimaryUsage` to match only the physical digitizer interface. |
| Bundle IDs | Xcode project, `Host/main.swift`, `Driver/Info.plist`, `Menu/Info.plist` | Replace `org.example.cfpanel` with your own prefix. Keep the `.test`, `.test.driver` and `.menu` suffixes. |

**Check the HID descriptor and reports even if the USB IDs match.**

- **Contacts**　[Contacts.hpp](Driver/Contacts.hpp) expects one complete frame per report 13, a 3-byte header, five 11-byte slots and X/Y maxima of 16383/9599. For a different layout, update [test.cpp](test.cpp) first, then the parser and the driver’s handling of reports 6 and 13.
- **Modes**　This unit uses a 3-byte feature report with ID 33, mode 0 for mouse and 2 for touch. Check `readMode` and `panelMode` in the menu code. **Keep the menu app closed until you’ve verified both the switch and recovery commands.**

## 3. Build, sign and activate

Run the parser test, simulated menu test and unsigned build. These commands do not install the driver.

```sh
out=$(mktemp -d)
clang++ -std=c++17 -fsanitize=address,undefined test.cpp -o "$out/contacts" &&
  "$out/contacts"
clang -fobjc-arc -framework AppKit -framework IOKit -framework ServiceManagement \
  Menu/test.m -o "$out/menu-test" && "$out/menu-test"
xcodebuild -scheme PanelTest -configuration Debug -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath "$out/build" CODE_SIGNING_ALLOWED=NO build
```

After both tests pass and Xcode reports `BUILD SUCCEEDED`, build the signed version.

1. Open `PanelTest.xcodeproj` in Xcode. Select your team for `PanelTest` and `CFPanel`. Check the [host](Host/Host.entitlements) and [driver](Driver/Driver.entitlements) entitlements. Build `PanelTest`.
2. Move the signed `PanelTest.app` to Applications. Open it, choose **启用测试** (Activate) and follow the system approval prompt.
3. Reconnect the display and run `python3 status.py`. For `CFPanel not attached`, check signing and interface matching. Look for `Primary usage: 13 4` on the published touch service. The physical interface may still show `13/2`.

<a id="menu"></a>

## 4. Build the menu bar app

Replace `YOUR_SIGNING_IDENTITY` with your local signing identity. The command opens the output folder.

```sh
out=$(mktemp -d)
Menu/build.sh "$out/CFPanel.app" "YOUR_SIGNING_IDENTITY" && open "$out"
```

Move `CFPanel.app` to Applications and open it. The app attempts to switch modes automatically. Repeat the [touch test](README.md) and verify that `direct=` increases before enabling launch at login. If touch fails, select **鼠标模式** (Mouse mode) before quitting. Quitting alone leaves the device in its current mode.

[Apple · AppKit gestures](https://developer.apple.com/documentation/appkit/adopting-gesture-recognizers-in-your-app) · [HIDDriverKit touch events](https://developer.apple.com/documentation/hiddriverkit/iouserhideventservice/dispatchdigitizertouchevent) · [DriverKit entitlements](https://developer.apple.com/documentation/driverkit/requesting-entitlements-for-driverkit-development) · [Virtual HID alternative](https://github.com/kduma-OSS/SWIFT-Virtual-Touch-Driver)
