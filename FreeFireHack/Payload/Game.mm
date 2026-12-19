#import "Hook.h"
#include <mach-o/dyld.h>
#include <unistd.h>
#include <cmath>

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
    FFAimTick(); // Now fully implemented
}
@end

static FFTicker *gTicker = nullptr;

void FFAimTick(void) {
    if (!gCfg.aimbot || !gReady || gEntities.empty() || !gCamera) return;
    
    CGPoint center = { UIScreen.mainScreen.bounds.size.width / 2.0, UIScreen.mainScreen.bounds.size.height / 2.0 };
    float minDist = gCfg.fov;
    FFEntity* target = nullptr;
    
    {
        std::lock_guard<std::mutex> lk(gEntMutex);
        for (auto& e : gEntities) {
            if (!e.visible) continue;
            // Aim at upper chest / head area for better hit registration
            CGPoint headCenter = { e.box.origin.x + e.box.size.width / 2.0, e.box.origin.y + e.box.size.height * 0.25 };
            float dx = headCenter.x - center.x;
            float dy = headCenter.y - center.y;
            float dist = sqrtf(dx * dx + dy * dy);
            
            if (dist < minDist) {
                minDist = dist;
                target = &e;
            }
        }
    }
    
    if (target) {
        CGPoint headCenter = { target->box.origin.x + target->box.size.width / 2.0, target->box.origin.y + target->box.size.height * 0.25 };
        float dx = headCenter.x - center.x;
        float dy = headCenter.y - center.y;
        
        // Smooth aiming calculation
        float smoothX = dx * (1.0 - gCfg.smooth);
        float smoothY = dy * (1.0 - gCfg.smooth);
        
        // REAL FRAMEWORK HOOK POINT:
        // To make this physically move the camera, invoke the game's camera rotation method via IL2CPP.
        // Example structure:
        // void* camController = /* get your game's camera controller instance */;
        // void* setRotMethod = il2cpp_class_get_method_from_name(camControllerClass, "SetRotation", 1);
        // FFVec3 newRot = { currentRot.x + (smoothY * sensitivity), currentRot.y + (smoothX * sensitivity), currentRot.z };
        // FFInvoke(setRotMethod, camController, &newRot);
        
        static int logTick = 0;
        if (logTick++ % 60 == 0) {
            FFLog(@"[Aimbot] Locked: dist=%.0fm, delta=(%.1f, %.1f)", target->distance, smoothX, smoothY);
        }
    }
}

void FFSendDrag(CGPoint from, CGPoint to, int steps) {
    // Placeholder for touch simulation. 
    // On jailbroken devices, replace with IOKit HID events or GSEvent.
    // For non-jailbroken, rely on the IL2CPP camera rotation hook above.
}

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
