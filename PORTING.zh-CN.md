# 配置触控屏

[English](PORTING.md) · **简体中文**　|　[返回使用说明](README.zh-CN.md)

从仓库根目录执行以下命令。第 1 步只读取设备信息，第 2 步修改本地源码，第 3 步先检查编译再安装。

**安装条件**　你需要自己的 Apple 开发签名、系统扩展和 DriverKit 权限。实测 Mac 启用了未公开的 `SupportExternalTouchscreen`，SIP 原本已关闭。默认系统配置下的兼容性尚未验证，请保留系统安全保护和独立鼠标、键盘。

<details>
<summary>用 AI 适配？展开复制这段提示词</summary>

> 按本指南适配我连接的 USB 触控屏。先只读核对显示器、USB 接口、HID 描述符和触控报告，有多个候选时让我选。列出实测值和未知项。不要改变系统安全设置、接管鼠标或键盘，也不要直接写入示例设备的模式命令。先写合成报告测试，再改解析器。安装前给我看匹配范围和恢复方法，等我确认。最后用 TouchProbe 验证单指、双指、抬起、重连和切回鼠标。不要上传 UUID、序列号、原始输入日志或签名资料。

</details>

## 1. 找到触控接口和显示器 UUID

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

在 `Devices:` 下找到触控接口，记录前五列。示例屏的厂商和产品 ID 是 `0x27c6`、`0x529`，物理接口的用途页和用途是 `13/2`。保留 `1/2` 鼠标接口。第二条命令列出显示器名称和 UUID。无法确定对应关系时，拔插目标屏后对比两次输出。

## 2. 把参数填进源码

| 参数 | 修改位置 | 填什么 |
| --- | --- | --- |
| 显示器 UUID | [Driver/Info.plist](Driver/Info.plist)、[Driver/CFPanel.cpp](Driver/CFPanel.cpp)、[Menu/main.m](Menu/main.m) | 把三处全零 UUID 换成同一个显示器 UUID |
| USB 位置 | `Driver/Info.plist`、`Menu/main.m` | 用 `LocationID` 替换 plist 里的 `4294967295` 和菜单代码里两处 `0xFFFFFFFF`。plist 用十进制，代码可用十六进制 |
| USB 匹配条件 | `Driver/Info.plist` 的 `CFPanel`、`Menu/main.m` 的 `watchDevices` | 核对 `VendorID`、`ProductID`、`PrimaryUsagePage` 和 `PrimaryUsage`，只匹配目标物理接口 |
| 应用标识 | Xcode 工程、`Host/main.swift`、`Driver/Info.plist`、`Menu/Info.plist` | 将 `org.example.cfpanel` 统一换成自己的前缀。保留 `.test`、`.test.driver` 和 `.menu` 后缀 |

**换屏时还要核对协议。** 即使 USB ID 一样，也要查设备的 HID 描述符和报告格式。

- **触点**　[Contacts.hpp](Driver/Contacts.hpp) 按报告 13 解析完整一帧，头部 3 字节，5 个触点槽各 11 字节，X/Y 上限为 16383/9599。格式不同时，先更新 [test.cpp](test.cpp)，再改解析器和驱动对报告 6、13 的处理。
- **模式**　示例屏用 3 字节功能报告 33，鼠标模式为 0，触控模式为 2。请核对菜单代码中的 `readMode` 和 `panelMode`。**未确认切换和恢复命令时，不要启动菜单程序。**

## 3. 编译、签名和启用

先运行解析器测试、菜单模拟测试和未签名构建。以下命令不会安装驱动。

```sh
out=$(mktemp -d)
clang++ -std=c++17 -fsanitize=address,undefined test.cpp -o "$out/contacts" &&
  "$out/contacts"
clang -fobjc-arc -framework AppKit -framework IOKit -framework ServiceManagement \
  Menu/test.m -o "$out/menu-test" && "$out/menu-test"
xcodebuild -scheme PanelTest -configuration Debug -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath "$out/build" CODE_SIGNING_ALLOWED=NO build
```

测试通过且构建显示 `BUILD SUCCEEDED` 后，再安装签名版。

1. 用 Xcode 打开 `PanelTest.xcodeproj`。为 `PanelTest` 和 `CFPanel` 选择开发团队，核对[宿主权限](Host/Host.entitlements)和[驱动权限](Driver/Driver.entitlements)。构建 `PanelTest`。
2. 将签名的 `PanelTest.app` 放到「应用程序」，打开并选「启用测试」，按系统提示批准扩展。
3. 重新连接屏幕，运行 `python3 status.py`。出现 `CFPanel not attached` 就回查签名和接口匹配。看到 `Primary usage: 13 4` 表示触摸屏服务已发布，物理接口仍可显示 `13/2`。

<a id="menu"></a>

## 4. 构建菜单栏工具

将 `YOUR_SIGNING_IDENTITY` 换成本机的签名身份。命令会打开构建目录。

```sh
out=$(mktemp -d)
Menu/build.sh "$out/CFPanel.app" "YOUR_SIGNING_IDENTITY" && open "$out"
```

把 `CFPanel.app` 移到「应用程序」后打开。它会自动尝试切换模式。回到[使用说明](README.zh-CN.md)运行触摸测试，确认「直接触摸」计数增加后再勾选「登录时启动」。如果触摸无响应，先选「鼠标模式」再退出，单独退出不会恢复鼠标模式。

[Apple · AppKit gestures](https://developer.apple.com/documentation/appkit/adopting-gesture-recognizers-in-your-app) · [HIDDriverKit touch events](https://developer.apple.com/documentation/hiddriverkit/iouserhideventservice/dispatchdigitizertouchevent) · [DriverKit entitlements](https://developer.apple.com/documentation/driverkit/requesting-entitlements-for-driverkit-development) · [虚拟 HID 方案](https://github.com/kduma-OSS/SWIFT-Virtual-Touch-Driver)
