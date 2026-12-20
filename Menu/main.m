#import <AppKit/AppKit.h>
#import <IOKit/hid/IOHIDManager.h>
#import <ServiceManagement/ServiceManagement.h>

typedef NS_ENUM(NSInteger, Mode) { Unknown = -1, Mouse = 0, Touch = 2 };
static NSString *const panelUUID = @"00000000-0000-0000-0000-000000000000";

static BOOL ready(void) {
    for (NSScreen *screen in NSScreen.screens) {
        CFUUIDRef uuid = CGDisplayCreateUUIDFromDisplayID(screen.CGDirectDisplayID);
        if (!uuid) continue;
        NSString *name = CFBridgingRelease(CFUUIDCreateString(NULL, uuid));
        CFRelease(uuid);
        if (![name isEqual:panelUUID]) continue;

        // The physical interface still reports Pen (13/2). V8 publishes TouchScreen (13/4).
        NSMutableDictionary *match = CFBridgingRelease(IOServiceMatching("AppleUserHIDEventService"));
        match[@"IOPropertyMatch"] = @{@"IOUserClass":@"CFPanel", @"displayUUID":panelUUID,
                                      @"LocationID":@0xFFFFFFFF};
        io_service_t service = IOServiceGetMatchingService(kIOMainPortDefault, (__bridge_retained CFDictionaryRef)match);
        if (!service) return NO;
        NSDictionary *props = CFBridgingRelease(IORegistryEntryCreateCFProperty(service,
            CFSTR("HIDEventServiceProperties"), NULL, 0));
        IOObjectRelease(service);
        return [props[@"displayUUID"] isEqual:panelUUID] && [props[@"PrimaryUsagePage"] isEqual:@13] && [props[@"PrimaryUsage"] isEqual:@4];
    }
    return NO;
}

static Mode readMode(IOHIDDeviceRef device) {
    uint8_t bytes[3] = {33};
    CFIndex size = sizeof bytes;
    IOReturn rc = IOHIDDeviceGetReport(device, kIOHIDReportTypeFeature, 33, bytes, &size);
    if (rc || size != 3 || bytes[0] != 33 || bytes[2] != 0) return Unknown;
    return bytes[1] == Touch || bytes[1] == Mouse ? bytes[1] : Unknown;
}

// Only open the selected digitizer for the duration of a feature report.
static Mode panelMode(IOHIDDeviceRef device, Mode desired) {
    if (!device || IOHIDDeviceOpen(device, 0)) return Unknown;
    Mode current = readMode(device);
    if (current != Unknown && desired != Unknown && current != desired) {
        uint8_t bytes[3] = {33, (uint8_t)desired, 0};
        IOHIDDeviceSetReport(device, kIOHIDReportTypeFeature, 33, bytes, sizeof bytes);
        current = readMode(device);
    }
    IOHIDDeviceClose(device, 0);
    return current;
}

@interface Controller : NSObject <NSApplicationDelegate, NSMenuDelegate>
@end

@implementation Controller {
    IOHIDManagerRef manager;
    IOHIDDeviceRef panel;
    NSStatusItem *item;
    NSMenuItem *status, *touch, *mouse, *login;
    NSUInteger retries;
    BOOL manualMouse, driverReady;
    NSUInteger generation;
    dispatch_queue_t io;
    NSTimer *healthCheck;
}

- (void)show:(Mode)mode note:(NSString *)note {
    touch.state = mode == Touch ? NSControlStateValueOn : NSControlStateValueOff;
    mouse.state = mode == Mouse ? NSControlStateValueOn : NSControlStateValueOff;
    mouse.enabled = panel != NULL;
    touch.enabled = panel && driverReady;
    status.title = note ?: (mode == Touch ? @"原生触控已开启" : mode == Mouse ? @"鼠标模式 · 重连后恢复触控" : @"无法读取屏幕模式");
    NSString *symbol = mode == Touch ? @"hand.tap" : mode == Mouse ? @"computermouse" : @"display";
    item.button.image = [NSImage imageWithSystemSymbolName:symbol accessibilityDescription:@"CFORCE 触控"];
    item.button.toolTip = [@"CFORCE · " stringByAppendingString:status.title];
}

- (BOOL)driverAvailable { return ready(); }

- (Mode)apply:(Mode)desired to:(IOHIDDeviceRef)device {
    return panelMode(device,desired);
}

- (void)restoreTouch {
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:_cmd object:nil];
    if (!panel) return;
    driverReady = [self driverAvailable];
    Mode desired = manualMouse || !driverReady ? Mouse : Touch;
    NSUInteger request = ++generation;
    IOHIDDeviceRef device = (IOHIDDeviceRef)CFRetain(panel);
    // Serialize USB requests without blocking the menu. A late reply from a
    // removed device or an older selection cannot schedule another retry.
    dispatch_async(io, ^{
        Mode mode = [self apply:desired to:device];
        CFRelease(device);
        dispatch_async(dispatch_get_main_queue(), ^{
            if (request != self->generation) return;
            BOOL waiting = !self->manualMouse && !self->driverReady;
            BOOL retry = (mode != desired || waiting) && self->retries > 0;
            NSString *note = nil;
            if (mode != desired)
                note = retry ? @"正在重试切换…" : @"切换失败，请点选模式重试";
            else if (waiting)
                note = @"鼠标模式 · 等待屏幕和驱动";
            [self show:mode note:note];
            if (retry) {
                self->retries--;
                [self performSelector:@selector(restoreTouch) withObject:nil afterDelay:1];
            }
        });
    });
}

- (void)recheck:(NSNotification *)notification {
    if (!panel) return;
    retries = 5;
    [self restoreTouch];
}

- (void)checkDriver:(NSTimer *)timer {
    // Only query the registry while idle, never poll the USB feature report.
    if (panel && [self driverAvailable] != driverReady) [self recheck:nil];
}

- (void)connected:(IOHIDDeviceRef)device {
    if (panel == device) return;
    if (panel) CFRelease(panel);
    panel = (IOHIDDeviceRef)CFRetain(device);
    manualMouse = NO;
    retries = 30;
    [self restoreTouch];
}

- (void)disconnected:(IOHIDDeviceRef)device {
    if (device != panel) return;
    [NSObject cancelPreviousPerformRequestsWithTarget:self];
    ++generation;
    CFRelease(panel);
    panel = NULL;
    [self show:Unknown note:@"未连接 · 请使用原 USB 接口"];
}

static void arrival(void *ctx, IOReturn result, void *sender, IOHIDDeviceRef device) {
    if (!result) [(__bridge Controller *)ctx connected:device];
}
static void removal(void *ctx, IOReturn result, void *sender, IOHIDDeviceRef device) {
    [(__bridge Controller *)ctx disconnected:device];
}

- (void)selectMode:(NSMenuItem *)sender {
    if (!panel) return;
    manualMouse = sender == mouse;
    retries = 3;
    [self restoreTouch];
}

- (void)updateLogin {
    SMAppServiceStatus state = SMAppService.mainAppService.status;
    login.state = state == SMAppServiceStatusEnabled ? NSControlStateValueOn : NSControlStateValueOff;
    login.title = state == SMAppServiceStatusRequiresApproval ? @"在系统设置中允许登录时启动…" : @"登录时启动";
}

- (void)toggleLogin:(id)sender {
    SMAppService *service = SMAppService.mainAppService;
    NSError *error = nil;
    if (service.status == SMAppServiceStatusRequiresApproval)
        [SMAppService openSystemSettingsLoginItems];
    else if (service.status == SMAppServiceStatusEnabled)
        [service unregisterAndReturnError:&error];
    else
        [service registerAndReturnError:&error];
    [self updateLogin];
    if (error) [[NSAlert alertWithError:error] runModal];
}

- (void)openPage:(NSMenuItem *)sender {
    [NSWorkspace.sharedWorkspace openURL:sender.representedObject];
}

- (void)copyPrompt:(NSMenuItem *)sender {
    NSURL *url = [NSBundle.mainBundle URLForResource:@"AI_PROMPT.zh-CN" withExtension:@"txt"];
    NSString *prompt = url ? [NSString stringWithContentsOfURL:url encoding:NSUTF8StringEncoding error:nil] : nil;
    if (!prompt.length) { NSBeep(); return; }
    NSPasteboard *board = NSPasteboard.generalPasteboard;
    [board clearContents];
    if (![board setString:prompt forType:NSPasteboardTypeString]) NSBeep();
}

- (NSMenu *)aboutMenu {
    NSMenu *about = [[NSMenu alloc] initWithTitle:@"关于 CFORCE 触控"];
    NSString *version = [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
    [about addItem:[NSMenuItem sectionHeaderWithTitle:[@"CFORCE 触控 " stringByAppendingString:version ?: @""]]];
    [about addItemWithTitle:@"作者 · 缸缸在干嘛（GGZGM）" action:nil keyEquivalent:@""];
    [about addItem:NSMenuItem.separatorItem];
    for (NSArray<NSString *> *link in @[
        @[@"B 站主页", @"https://space.bilibili.com/21401670"],
        @[@"GitHub 主页", @"https://github.com/GGZGM"],
        @[@"项目源码与使用说明", @"https://github.com/GGZGM/macOS-Native-Touch-Bridge/blob/main/README.zh-CN.md"]
    ]) {
        NSMenuItem *entry = [about addItemWithTitle:link[0] action:@selector(openPage:) keyEquivalent:@""];
        entry.target = self;
        entry.representedObject = [NSURL URLWithString:link[1]];
        entry.image = [NSImage imageWithSystemSymbolName:@"arrow.up.right" accessibilityDescription:nil];
    }
    [about addItem:NSMenuItem.separatorItem];
    [about addItemWithTitle:@"复制 AI 适配提示词" action:@selector(copyPrompt:) keyEquivalent:@""].target = self;
    return about;
}

- (void)menuWillOpen:(NSMenu *)menu {
    [self updateLogin];
    [self checkDriver:nil];
}

- (BOOL)applicationShouldHandleReopen:(NSApplication *)sender hasVisibleWindows:(BOOL)visible {
    [item.button performClick:nil];
    return YES;
}

- (void)applicationDidChangeScreenParameters:(NSNotification *)notification {
    [self recheck:notification];
}

- (void)applicationDidFinishLaunching:(NSNotification *)note {
    io = dispatch_queue_create("org.example.cfpanel.menu.hid", DISPATCH_QUEUE_SERIAL);
    NSNotificationCenter *center = NSWorkspace.sharedWorkspace.notificationCenter;
    for (NSString *name in @[NSWorkspaceDidWakeNotification, NSWorkspaceScreensDidWakeNotification])
        [center addObserver:self selector:@selector(recheck:) name:name object:nil];
    healthCheck = [NSTimer scheduledTimerWithTimeInterval:10 target:self selector:@selector(checkDriver:) userInfo:nil repeats:YES];
    healthCheck.tolerance = 2;
    item = [NSStatusBar.systemStatusBar statusItemWithLength:NSSquareStatusItemLength];
    NSMenu *menu = [[NSMenu alloc] initWithTitle:@"CFORCE 触控"];
    menu.autoenablesItems = NO;
    menu.delegate = self;
    [menu addItem:[NSMenuItem sectionHeaderWithTitle:@"CFORCE 触控"]];
    status = [menu addItemWithTitle:@"" action:nil keyEquivalent:@""];
    status.enabled = NO;
    [menu addItem:NSMenuItem.separatorItem];
    touch = [menu addItemWithTitle:@"原生触控" action:@selector(selectMode:) keyEquivalent:@""];
    mouse = [menu addItemWithTitle:@"鼠标模式" action:@selector(selectMode:) keyEquivalent:@""];
    touch.target = mouse.target = self;
    touch.image = [NSImage imageWithSystemSymbolName:@"hand.tap" accessibilityDescription:nil];
    mouse.image = [NSImage imageWithSystemSymbolName:@"computermouse" accessibilityDescription:nil];
    [menu addItem:NSMenuItem.separatorItem];
    login = [menu addItemWithTitle:@"登录时启动" action:@selector(toggleLogin:) keyEquivalent:@""];
    login.target = self;
    [menu addItem:NSMenuItem.separatorItem];
    [menu addItemWithTitle:@"关于 CFORCE 触控" action:nil keyEquivalent:@""].submenu = [self aboutMenu];
    [menu addItemWithTitle:@"退出 CFORCE 触控" action:@selector(terminate:) keyEquivalent:@"q"].target = NSApp;
    item.menu = menu;
    [self show:Unknown note:@"未连接 · 请使用原 USB 接口"];
    [self updateLogin];
    [self watchDevices];
}

- (void)watchDevices {
    manager = IOHIDManagerCreate(NULL, kIOHIDManagerOptionIndependentDevices);
    NSDictionary *match = @{@"VendorID":@0x27c6, @"ProductID":@0x529, @"LocationID":@0xFFFFFFFF,
                            @"Transport":@"USB", @"PrimaryUsagePage":@13, @"PrimaryUsage":@2};
    IOHIDManagerSetDeviceMatching(manager, (__bridge CFDictionaryRef)match);
    IOHIDManagerRegisterDeviceMatchingCallback(manager, arrival, (__bridge void *)self);
    IOHIDManagerRegisterDeviceRemovalCallback(manager, removal, (__bridge void *)self);
    IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), kCFRunLoopCommonModes);
    if (IOHIDManagerOpen(manager, 0)) [self show:Unknown note:@"无法监听屏幕连接"];
}

- (void)applicationWillTerminate:(NSNotification *)notification {
    [NSObject cancelPreviousPerformRequestsWithTarget:self];
    ++generation;
    [healthCheck invalidate];
    [NSWorkspace.sharedWorkspace.notificationCenter removeObserver:self];
    if (manager) {
        IOHIDManagerUnscheduleFromRunLoop(manager, CFRunLoopGetMain(), kCFRunLoopCommonModes);
        IOHIDManagerClose(manager, 0);
        CFRelease(manager);
    }
    if (panel) CFRelease(panel);
}
@end

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc == 2 && (!strcmp(argv[1],"--login-status") || !strcmp(argv[1],"--enable-login"))) {
            SMAppService *service = SMAppService.mainAppService;
            if (!strcmp(argv[1],"--enable-login") && service.status != SMAppServiceStatusEnabled
                && service.status != SMAppServiceStatusRequiresApproval) {
                NSError *error = nil;
                if (![service registerAndReturnError:&error]) {
                    fprintf(stderr, "%s\n", error.localizedDescription.UTF8String);
                    return 1;
                }
            }
            printf("login=%ld driver=%d\n", (long)service.status, ready());
            return service.status == SMAppServiceStatusEnabled ? 0 : 1;
        }
        NSApplication *app = NSApplication.sharedApplication;
        __attribute__((objc_precise_lifetime)) Controller *controller = [Controller new];
        app.delegate = controller;
        [app run];
        return 0;
    }
}
