#import <AppKit/AppKit.h>

// Observe only this window. Count direct touch callbacks on one recognizer
// so the same contact is not counted again by the other recognizers.
@interface Probe : NSView <NSGestureRecognizerDelegate>
@property unsigned direct, clicks, pans, pinches;
@end

@implementation Probe
- (instancetype)initWithFrame:(NSRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    for (Class c in @[NSPanGestureRecognizer.class, NSClickGestureRecognizer.class,
                      NSMagnificationGestureRecognizer.class]) {
        NSGestureRecognizer *g = [[c alloc] initWithTarget:self action:@selector(gesture:)];
        g.allowedTouchTypes = NSTouchTypeMaskDirect;
        g.delegate = self;
        [self addGestureRecognizer:g];
    }
    return self;
}
- (BOOL)gestureRecognizer:(NSGestureRecognizer *)g shouldReceiveTouch:(NSTouch *)touch {
    if ([g isKindOfClass:NSPanGestureRecognizer.class] && touch.type == NSTouchTypeDirect) {
        self.direct++;
        [self updateCounts];
    }
    return YES;
}
- (BOOL)gestureRecognizer:(NSGestureRecognizer *)g
    shouldRecognizeSimultaneouslyWithGestureRecognizer:(NSGestureRecognizer *)other {
    return YES;
}
- (void)gesture:(NSGestureRecognizer *)g {
    if (g.state == NSGestureRecognizerStateEnded && [g isKindOfClass:NSClickGestureRecognizer.class])
        self.clicks++;
    else if (g.state == NSGestureRecognizerStateBegan && [g isKindOfClass:NSPanGestureRecognizer.class])
        self.pans++;
    else if (g.state == NSGestureRecognizerStateBegan && [g isKindOfClass:NSMagnificationGestureRecognizer.class])
        self.pinches++;
    else return;
    [self updateCounts];
}
- (void)updateCounts {
    printf("direct=%u click=%u pan=%u magnify=%u\n", self.direct, self.clicks, self.pans, self.pinches);
    fflush(stdout);
    self.needsDisplay = YES;
}
- (void)drawRect:(NSRect)rect {
    [[NSColor colorWithSRGBRed:0.06 green:0.09 blue:0.13 alpha:1] setFill];
    NSRectFill(self.bounds);
    NSArray *lines = @[@"在此窗口内轻点、滑动、双指捏合",
        [NSString stringWithFormat:@"直接触摸    %u", self.direct],
        [NSString stringWithFormat:@"点击  %u       平移  %u       捏合  %u", self.clicks, self.pans, self.pinches],
        @"下排也可能由鼠标或触控板触发"];
    for (int i=0; i<4; ++i) {
        NSDictionary *style = @{NSFontAttributeName:[NSFont systemFontOfSize:(CGFloat[]){22,46,24,17}[i]
                                                              weight:i==1 ? NSFontWeightBold : NSFontWeightRegular],
            NSForegroundColorAttributeName:i==1 ? NSColor.systemMintColor : NSColor.whiteColor};
        NSString *line = lines[i];
        NSSize size = [line sizeWithAttributes:style];
        [line drawAtPoint:NSMakePoint(NSMidX(self.bounds)-size.width/2,
            NSMidY(self.bounds)+(CGFloat[]){105,18,-60,-115}[i]) withAttributes:style];
    }
}
@end

@interface Lifecycle : NSObject <NSApplicationDelegate>
@end
@implementation Lifecycle
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)app { return YES; }
@end

int main(int argc, char **argv) {
    @autoreleasepool {
        NSApplication *app = NSApplication.sharedApplication;
        [app setActivationPolicy:NSApplicationActivationPolicyAccessory];
        __attribute__((objc_precise_lifetime)) Lifecycle *delegate = [Lifecycle new];
        app.delegate = delegate;
        NSScreen *screen = NSScreen.mainScreen;
        for (NSScreen *s in NSScreen.screens)
            if ([s.localizedName isEqual:@"CFORCE"]) screen = s;
        NSRect r = NSInsetRect(screen.visibleFrame, screen.visibleFrame.size.width*0.10,
                               screen.visibleFrame.size.height*0.10);
        NSWindow *w = [[NSWindow alloc] initWithContentRect:r
            styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskResizable
            backing:NSBackingStoreBuffered defer:NO];
        w.releasedWhenClosed = NO;
        w.title = @"AppKit 直接触摸测试";
        Probe *view = [[Probe alloc] initWithFrame:NSMakeRect(0,0,r.size.width,r.size.height)];
        w.contentView = view;
        [view updateCounts];
        if (argc == 2 && !strcmp(argv[1],"--check")) {
            NSBitmapImageRep *image = [view bitmapImageRepForCachingDisplayInRect:view.bounds];
            if (!image) return 1;
            [view cacheDisplayInRect:view.bounds toBitmapImageRep:image];
            for (NSGestureRecognizer *g in view.gestureRecognizers)
                if (g.delegate != view || g.allowedTouchTypes != NSTouchTypeMaskDirect) return 1;
            return view.gestureRecognizers.count == 3 ? 0 : 1;
        }
        [w makeKeyAndOrderFront:nil];
        [app run];
    }
}
