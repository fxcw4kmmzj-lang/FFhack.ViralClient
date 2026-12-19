#import "Hook.h"
#include <mach-o/dyld.h>
#include <unistd.h>

static CADisplayLink *gLink = nullptr;
static int gTick = 0;

@interface FFTicker : NSObject @end
@implementation FFTicker
- (void)frame:(CADisplayLink *)l {
    if (!gReady) return;
    gTick++;
    if (gTick % 2 == 0 && (gCameraClass && gPlayerClass)) FFCollect();
    else if (gTick % 40 == 0 && !gPlayerClass) FFResolveGame();
    FFRefreshOverlay();
    FFAimTick();
}
@end

static FFTicker *gTicker = nullptr;

static void Boot(void) {
    FFLoadConfig();
    dispatch_async(dispatch_get_main_queue(), ^{
        int tries = 0;
        while (tries++ < 60) {
            if (FFResolveIL2CPP()) break;
            usleep(500000);
        }
        if (!FFResolveIL2CPP()) { FFLog(@"il2cpp never resolved"); return; }

        FFPullSharedConfig();
        FFResolveGame();
        // Show the overlay / floating icon even if the game classes have not
        // been located yet; the ticker keeps retrying FFResolveGame().
        gReady = true;
        FFStartOverlay();
        gTicker = [FFTicker new];
        gLink = [CADisplayLink displayLinkWithTarget:gTicker selector:@selector(frame:)];
        [gLink addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
        FFLog(@"loop started");
    });
}

__attribute__((constructor))
static void Init(void) {
    FFLog(@"dylib loaded in %s", getprogname());
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC),
                   dispatch_get_main_queue(), ^{ Boot(); });
}
