// Run without opening any USB device. Exercise real menu actions and timers.
#define main menu_main
#import "main.m"
#undef main
#import <assert.h>

@interface SimulatedPanel : Controller
@property BOOL available;
@property (atomic) Mode hardware;
@property (atomic) BOOL failRead;
@end
@implementation SimulatedPanel
- (void)watchDevices {}
- (BOOL)driverAvailable { return self.available; }
- (Mode)apply:(Mode)mode to:(IOHIDDeviceRef)device {
    if (self.failRead) return Unknown;
    self.hardware = mode;
    return mode;
}
@end

static void settle(double seconds) {
    [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:seconds]];
}
int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
        SimulatedPanel *c = [SimulatedPanel new];
        [c applicationDidFinishLaunching:[NSNotification notificationWithName:NSApplicationDidFinishLaunchingNotification object:NSApp]];
        NSStatusItem *icon = [c valueForKey:@"item"];
        NSMenu *about = [icon.menu itemWithTitle:@"关于 CFORCE 触控"].submenu;
        assert([about itemWithTitle:@"作者 · 缸缸在干嘛（GGZGM）"]);
        assert([about itemWithTitle:@"复制 AI 适配提示词"].action == @selector(copyPrompt:));
        for (NSString *title in @[@"B 站主页", @"GitHub 主页", @"项目源码与使用说明"]) {
            NSMenuItem *link = [about itemWithTitle:title];
            assert(link.target == c && link.action == @selector(openPage:));
            assert([[link.representedObject scheme] isEqual:@"https"]);
        }
        NSMenuItem *touch = [c valueForKey:@"touch"], *mouse = [c valueForKey:@"mouse"];
        IOHIDDeviceRef a = (__bridge IOHIDDeviceRef)@"panel A";
        IOHIDDeviceRef b = (__bridge IOHIDDeviceRef)@"panel B";
        assert(!mouse.enabled && !touch.enabled);
        c.hardware = Touch;
        [c connected:a]; settle(.1);
        assert(c.hardware == Mouse && !touch.enabled && mouse.enabled);
        c.available = YES;
        [c checkDriver:nil]; settle(.1);
        assert(c.hardware == Touch && touch.state == NSControlStateValueOn);
        c.available = NO;
        [c checkDriver:nil]; settle(.1);
        assert(c.hardware == Mouse);
        [c selectMode:mouse]; c.available = YES;
        [c recheck:nil]; settle(1.2);
        assert(c.hardware == Mouse && mouse.state == NSControlStateValueOn);
        [c selectMode:touch]; [c selectMode:mouse]; settle(.1);
        assert(c.hardware == Mouse && mouse.state == NSControlStateValueOn);
        [c disconnected:a]; [c connected:b]; [c disconnected:a]; settle(.1);
        assert(c.hardware == Touch && touch.enabled);
        c.hardware = Mouse; c.failRead = YES;
        [c recheck:nil]; settle(.1);
        assert(c.hardware == Mouse && touch.state == NSControlStateValueOff);
        c.failRead = NO; settle(1.2);
        assert(c.hardware == Touch);
        c.hardware = Mouse;
        [NSWorkspace.sharedWorkspace.notificationCenter postNotificationName:NSWorkspaceDidWakeNotification object:nil];
        settle(.1);
        assert(c.hardware == Touch);
        [c selectMode:mouse]; [c disconnected:b]; settle(.1);
        assert(!touch.enabled && !mouse.enabled);
        [c applicationWillTerminate:[NSNotification notificationWithName:NSApplicationWillTerminateNotification object:NSApp]];
        puts("PASS: startup, driver loss/return, manual mode, rapid switches, stale callbacks, reconnect, retry, wake, removal");
    }
    return 0;
}
