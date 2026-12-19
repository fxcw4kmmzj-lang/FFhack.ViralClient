#import "Hook.h"
#include <mach/mach_time.h>

typedef struct __IOHIDEvent *IOHIDEventRef;
typedef double IOHIDFloat;

extern "C" {
IOHIDEventRef IOHIDEventCreateDigitizerEvent(CFAllocatorRef, uint64_t, uint32_t, uint32_t,
    uint32_t, uint32_t, uint32_t, IOHIDFloat, IOHIDFloat, IOHIDFloat, IOHIDFloat,
    IOHIDFloat, unsigned char, unsigned char, uint32_t);
IOHIDEventRef IOHIDEventCreateDigitizerFingerEvent(CFAllocatorRef, uint64_t, uint32_t,
    uint32_t, uint32_t, IOHIDFloat, IOHIDFloat, IOHIDFloat, IOHIDFloat, IOHIDFloat,
    unsigned char, unsigned char, uint32_t);
void IOHIDEventAppendEvent(IOHIDEventRef, IOHIDEventRef);
void IOHIDEventSetIntegerValue(IOHIDEventRef, uint32_t, int);
void IOHIDEventSetSenderID(IOHIDEventRef, uint64_t);
}

@interface UIApplication (HID)
- (void)_enqueueHIDEvent:(IOHIDEventRef)event;
@end

enum { kHand = 3, kFinger = 2 };
enum { kRange = 1, kTouch = 2, kPos = 4, kStart = 8, kEnd = 16 };

static void Emit(CGPoint p, uint32_t mask) {
    uint64_t now = mach_absolute_time();
    IOHIDEventRef hand = IOHIDEventCreateDigitizerEvent(
        kCFAllocatorDefault, now, kHand, 0, 1, mask, mask, 0, 0, 0, 0, 0, 1, 1, 0);
    IOHIDEventRef finger = IOHIDEventCreateDigitizerFingerEvent(
        kCFAllocatorDefault, now, 2, 2, mask, p.x, p.y, 0, 1, 0, 1, 1, 0);
    IOHIDEventAppendEvent(hand, finger);
    IOHIDEventSetIntegerValue(hand, 0x10000 /* IsDisplayIntegrated */, 1);
    IOHIDEventSetSenderID(hand, 0x8000000817319372ULL);
    [UIApplication.sharedApplication _enqueueHIDEvent:hand];
    CFRelease(hand); CFRelease(finger);
}

void FFSendDrag(CGPoint from, CGPoint to, int steps) {
    if (steps < 2) steps = 2;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INTERACTIVE, 0), ^{
        Emit(from, kRange | kTouch | kPos | kStart);
        for (int i = 1; i <= steps; i++) {
            CGFloat t = (CGFloat)i / steps;
            CGPoint p = CGPointMake(from.x + (to.x - from.x) * t,
                                    from.y + (to.y - from.y) * t);
            usleep(7000);
            Emit(p, kRange | kTouch | kPos);
        }
        usleep(7000);
        Emit(to, kRange | kTouch | kEnd);
    });
}

void FFAimTick(void) {
    if (!gCfg.aimbot) return;
    static uint64_t last = 0;
    uint64_t now = mach_absolute_time();
    if (now - last < 33) return;
    last = now;

    std::vector<FFEntity> snap;
    { std::lock_guard<std::mutex> lk(gEntMutex); snap = gEntities; }
    if (snap.empty()) return;

    CGSize size = UIScreen.mainScreen.bounds.size;
    CGPoint center = CGPointMake(size.width / 2, size.height / 2);

    FFEntity *best = nullptr;
    float bestDist = FLT_MAX;
    for (auto &e : snap) {
        if (!e.visible) continue;
        float d = hypotf(e.head.x - center.x, e.head.y - center.y);
        if (d > gCfg.fov / 2) continue;
        if (d < bestDist) { bestDist = d; best = &e; }
    }
    if (!best || bestDist < 6) return;

    // look-pad origin: right half, slightly above the fire button
    CGPoint origin = CGPointMake(size.width * 0.78, size.height * 0.62);
    CGPoint target = CGPointMake(origin.x + (best->head.x - center.x) * gCfg.smooth,
                                 origin.y + (best->head.y - center.y) * gCfg.smooth);
    FFSendDrag(origin, target, 4);
}
