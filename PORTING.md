# Port the bridge to your display

**English** · [简体中文](PORTING.zh-CN.md)　|　[Back to the project](README.md)

Start with the USB descriptor. Two panels from the same vendor can use different report formats. `CFPanel` is the name of the example driver for this CFORCE panel.

## Prompt for your coding assistant

> Adapt this repository for native direct touch on the USB touchscreen connected to my Mac. Begin with read-only checks. Identify which display goes with which touch interface. Show me the HID descriptor, usage collections, report fields and the evidence behind each mapping. Ask me to choose if several devices match. Keep system security settings and existing drivers intact. Leave my keyboard and mouse available. Do not send the sample panel’s mode commands to my hardware.
>
> Use the checklist below and verify one stage at a time. Write synthetic report tests before changing the parser. Separate observations from assumptions. Before signing or installing, show me exactly which interface the driver will match and how to recover. Wait for my approval. Use TouchProbe to verify direct touches, then check one finger, two fingers, release, reconnection and switching back to mouse mode. If a step fails, tell me the last stage you verified and what evidence you have. Keep serial numbers, UUIDs, signing assets and raw input logs local.

## Evidence checklist

| Stage | CFORCE sample | What to verify on another panel |
| --- | --- | --- |
| Physical interface | USB `27c6:0529`, primary `13/2` | Inspect `hidutil list` and the HID descriptor. Match one digitizer interface only. Keep a working pointing device. |
| Binding | `displayUUID` on the event service | Match the actual display using `NSScreen` and `CGDisplayCreateUUIDFromDisplayID`. Verify the UUID before registration. |
| Device mode | Feature report 33, three bytes, mode 0 or 2 on this unit | Establish the device-specific command and a reliable way back **before writing**. Unknown report format means stop. |
| Input | Report 13 with a 3-byte header and five 11-byte slots. X max 16383, Y max 9599 | Verify report ID, length, padding, tip, contact ID, axes and release semantics. The sample assumes full frames. Split reports need reassembly. |
| Touch service | `PrimaryUsagePage=13`, `PrimaryUsage=4`, pairs `13/4` and `13/34` in decimal | Compare the original descriptor with the published service using `python3 status.py`. The hardware can remain pen-first. |
| AppKit | Direct touches counted inside the probe | A successful dispatch or a cursor movement alone is insufficient. Check direct touches in the active test window. |

## Files to adapt and tests to run

1. **Keep a separate input device available.** Save your work and run the [offline tests](README.md#try-the-tests-without-installing-a-driver). A driver extension can affect system input. Verify offsets against your own report layout.
2. **Set the hardware match.** Narrow the match in `Driver/Info.plist`. Update the display UUID, USB location and identifiers in `Driver/CFPanel.cpp` and `Menu/main.m`. The decimal value 4294967295 and hexadecimal `0xFFFFFFFF` are the same placeholder. Check whether the parser in `Driver/Contacts.hpp` and the driver’s handling of reports 6 and 13 apply to your descriptor.
3. **Check the build.** Open `PanelTest.xcodeproj` in Xcode. Replace `org.example.cfpanel` with your own unique prefix across the project, host, driver and menu app. Check signing entitlements and keep the extension identifiers consistent. The commands below test an unsigned build and the menu logic.
4. **Verify delivery.** Once signing is configured, activate the extension through the host app. Reconnect the panel and confirm that CFPanel matched the expected interface. With a separate mouse available, test device modes. Compare hardware reports, driver counters, system events and AppKit callbacks over the same interval. The `CF7` diagnostic prefix is historical. Registry counters are sampled snapshots.
5. **Enable automatic switching last.** The menu app changes the target device’s mode at startup. First verify that you can read, write and restore the mode reliably. Select mouse mode before quitting the menu app to stop automatic switching. To remove the extension, use the uninstall action in the host app.

```sh
out=$(mktemp -d)
xcodebuild -scheme PanelTest -configuration Debug -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath "$out/build" CODE_SIGNING_ALLOWED=NO build

clang -fobjc-arc -framework AppKit -framework IOKit -framework ServiceManagement \
  Menu/test.m -o "$out/menu-test"
"$out/menu-test"
```

The menu test uses a simulated device. To build the menu app separately after adapting the hardware constants, use `Menu/build.sh "/path/to/new/CFPanel.app" "Your signing identity"`. Do not commit signing assets or local identifiers.
