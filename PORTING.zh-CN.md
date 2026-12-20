# 给自己的触控屏做适配

[English](PORTING.md) · **简体中文**　|　[返回项目首页](README.zh-CN.md)

先读 USB 描述符。即使厂商 ID 相同，触控报告的格式也可能不同。这里的 `CFPanel` 是本项目针对 CFORCE 的示例驱动。

## 直接复制给 AI

> 请根据这个仓库，给我当前连接的 USB 触控屏适配 macOS 原生直接触控。先做只读检查，列出显示器与触控接口的对应关系、HID 描述符、用途集合、各报告字段及其依据。有多个候选时让我选。不要更改系统安全设置、卸载现有驱动、强占鼠标或键盘，也不要直接发送仓库里这块屏的模式命令。
>
> 对照下表，一次只验证一个阶段。先写合成报告测试，再改解析器。标明哪些是实测、哪些是推测。签名和安装前给我看匹配范围和恢复方案，等确认再装。最终请用 TouchProbe 确认直接触摸，并验证单指、双指、抬起、断线重连和切回鼠标。若失败，告诉我最后一个有证据通过的阶段。不要上传设备序列号、UUID、签名资料或原始输入记录。

## 逐步核对

| 阶段 | CFORCE 实例 | 换屏时需要确认什么 |
| --- | --- | --- |
| 物理接口 | USB `27c6:0529`，主用途 `13/2` | 对照 `hidutil list` 和 HID 描述符，只匹配目标数字化仪接口。保留独立可用的鼠标。 |
| 显示器绑定 | 事件服务的 `displayUUID` | 用 `NSScreen` 和 `CGDisplayCreateUUIDFromDisplayID` 找到实际显示器，注册前核对 UUID。 |
| 设备模式 | 这台设备使用 3 字节的功能报告 33，模式为 0 或 2 | 写入前确认该设备的命令和可靠的恢复方式。格式未知就停在只读阶段。 |
| 触控输入 | 报告 13，3 字节头部，5 组 11 字节触点数据。X、Y 上限分别为 16383、9599 | 核对报告 ID、长度、填充、接触标志、触点 ID、坐标轴与抬起规则。示例假设每份报告包含完整一帧，拆包传输的设备需要先拼帧。 |
| 触控服务 | 十进制用途页 13、主用途 4，用途对为 `13/4` 和 `13/34` | 用 `python3 status.py` 比对原始描述符和已发布的服务。物理接口仍可把笔列在首位。 |
| AppKit | 测试窗口内的直接触摸回调 | 在前台测试窗口中确认直接触摸计数增加。驱动成功发送事件或光标移动都不足以证明这一步成功。 |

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

菜单测试使用模拟设备。适配硬件常量后，可以用 `Menu/build.sh "/path/to/new/CFPanel.app" "Your signing identity"` 单独构建菜单应用。不要提交签名资料或本机标识。
