# Port CFPanel to your display · 交给 AI 的适配指南

Copy the prompt below into your coding assistant. Start with the USB descriptor. A matching vendor ID alone does not establish report compatibility.

## 直接复制给 AI

> 请根据这个仓库，给我当前连接的 USB 触控屏适配 macOS 原生直接触控。先做只读检查，列出显示器与触控接口的对应关系、HID 描述符、用途集合、各报告字段及其依据。有多个候选时让我选。不要更改系统安全设置、卸载现有驱动、强占鼠标或键盘，也不要直接发送仓库里这块屏的模式命令。
>
> 对照下表，一次只验证一个阶段。先写合成报告测试，再改解析器。标明哪些是实测、哪些是推测。签名和安装前给我看匹配范围和恢复方案，等确认再装。最终请用 TouchProbe 确认直接触摸，并验证单指、双指、抬起、断线重连和切回鼠标。若失败，告诉我最后一个有证据通过的阶段。不要上传设备序列号、UUID、签名资料或原始输入记录。

## Evidence checklist

| Stage | CFORCE sample | What to verify on another panel |
| --- | --- | --- |
| Physical interface | USB `27c6:0529`, primary `13/2` | Inspect `hidutil list` and the HID descriptor. Match one digitizer interface only. Keep a working pointing device. |
| Binding | `displayUUID` on the event service | Match the actual display using `NSScreen` and `CGDisplayCreateUUIDFromDisplayID`. Verify the UUID before registration. |
| Device mode | Feature report 33, three bytes, mode 0 or 2 on this unit | Establish the device-specific command and a reliable way back **before writing**. Unknown report format means stop. |
| Input | Report 13 with a 3-byte header and five 11-byte slots. X max 16383, Y max 9599 | Verify report ID, length, padding, tip, contact ID, axes and release semantics. The sample assumes full frames. Split reports need reassembly. |
| Touch service | `PrimaryUsagePage=13`, `PrimaryUsage=4`, pairs `13/4` and `13/34` in decimal | Compare the original descriptor with the published service using `python3 status.py`. The hardware can remain pen-first. |
| AppKit | Direct touches counted inside the probe | A successful dispatch or a cursor movement alone is insufficient. Check direct touches in the active test window. |

## 改哪些文件

1. **先留一个可用的输入设备。** 运行 README 中的离线测试。扩展会影响系统输入，先保存工作。不同报告布局不能共用相同的字段偏移。
2. **配置自己的硬件。** 在 `Driver/Info.plist` 中收紧匹配条件。同步修改 `Driver/CFPanel.cpp`、`Menu/main.m` 中的显示器 UUID、接口位置和相应标识。十进制 4294967295 与十六进制 0xFFFFFFFF 是同一个占位值。只在描述符吻合时复用 `Driver/Contacts.hpp`，检查驱动过滤的报告 6、13 是否适用。
3. **验证编译。** 用 Xcode 打开 `PanelTest.xcodeproj`，将 `org.example.cfpanel` 统一替换为自己的唯一前缀，包括工程、Host、Driver 和 Menu。核对应用及扩展的签名权限，保留扩展名与 Bundle ID 的对应关系。可先用下面的命令检查未签名构建。
4. **验证系统分发。** 满足签名条件后，通过宿主应用启用扩展。重新接入，确认匹配的驱动是 CFPanel，再在有独立鼠标的条件下试验设备模式。每次测试都对比同一时间段的硬件报告、驱动计数、系统事件和窗口回调。`CF7` 是沿用的诊断字段前缀，注册表计数为抽样快照。
5. **最后才启用自动切换。** 菜单程序启动后会主动切换指定设备。先确认模式读写和恢复都可靠。退出菜单程序会停止自动切换，退出前先选鼠标模式。需要移除扩展时，在宿主应用中选择卸载。

```sh
out=$(mktemp -d)
xcodebuild -scheme PanelTest -configuration Debug -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath "$out/build" CODE_SIGNING_ALLOWED=NO build

clang -fobjc-arc -framework AppKit -framework IOKit -framework ServiceManagement \
  Menu/test.m -o "$out/menu-test"
"$out/menu-test"
```

The menu test uses a simulated device. To build the menu app separately after adapting the hardware constants, use `Menu/build.sh "/path/to/new/CFPanel.app" "Your signing identity"`. Do not commit signing assets or local identifiers.
