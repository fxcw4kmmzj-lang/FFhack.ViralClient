#import "Hook.h"
#include <mach/mach_time.h>
#include <unistd.h>

// Import C++ helpers
extern float CalcDistance2D(float, float, float, float);
extern float SmoothAim(float, float, float);

typedef struct __IOHIDEvent*IOHIDEventRef; typedef double IOHIDFloat;
extern "C"{
IOHIDEventRef IOHIDEventCreateDigitizerEvent(CFAllocatorRef,uint64_t,uint32_t,uint32_t,uint32_t,uint32_t,uint32_t,IOHIDFloat,IOHIDFloat,IOHIDFloat,IOHIDFloat,IOHIDFloat,unsigned char,unsigned char,uint32_t);
IOHIDEventRef IOHIDEventCreateDigitizerFingerEvent(CFAllocatorRef,uint64_t,uint32_t,uint32_t,uint32_t,IOHIDFloat,IOHIDFloat,IOHIDFloat,IOHIDFloat,IOHIDFloat,unsigned char,unsigned char,uint32_t);
void IOHIDEventAppendEvent(IOHIDEventRef,IOHIDEventRef); void IOHIDEventSetIntegerValue(IOHIDEventRef,uint32_t,int); void IOHIDEventSetSenderID(IOHIDEventRef,uint64_t);
}
@interface UIApplication(HID)- (void)_enqueueHIDEvent:(IOHIDEventRef)e;@end
enum{kHand=3,kFinger=2};enum{kRange=1,kTouch=2,kPos=4,kStart=8,kEnd=16};
static void Emit(CGPoint p,uint32_t mask){
    uint64_t t=mach_absolute_time();
    IOHIDEventRef h=IOHIDEventCreateDigitizerEvent(kCFAllocatorDefault,t,kHand,0,1,mask,mask,0,0,0,0,0,1,1,0);
    IOHIDEventRef f=IOHIDEventCreateDigitizerFingerEvent(kCFAllocatorDefault,t,2,2,mask,p.x,p.y,0,1,0,1,1,0);
    IOHIDEventAppendEvent(h,f); IOHIDEventSetIntegerValue(h,0x10000,1); IOHIDEventSetSenderID(h,0x8000000817319372ULL);
    [UIApplication.sharedApplication _enqueueHIDEvent:h]; CFRelease(h);CFRelease(f);
}
void FFSendDrag(CGPoint from,CGPoint to,int steps){
    if(steps<2)steps=2; dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INTERACTIVE,0),^{
        Emit(from,kRange|kTouch|kPos|kStart);
        for(int i=1;i<=steps;i++){CGFloat t=(CGFloat)i/steps; usleep(7000);
            Emit(CGPointMake(from.x+(to.x-from.x)*t,from.y+(to.y-from.y)*t),kRange|kTouch|kPos);}
        usleep(7000);Emit(to,kRange|kTouch|kEnd); });
}
void FFAimTick(void){
    if(!gCfg.aimbot||!gReady)return;
    std::vector<FFEntity>snap;{std::lock_guard<std::mutex>lk(gEntMutex);snap=gEntities;}
    CGSize sz=UIScreen.mainScreen.bounds.size; CGPoint c={sz.width/2,sz.height/2};
    FFEntity*best=nullptr;float bd=FLT_MAX;
    for(auto&e:snap){if(!e.visible||e.local)continue;
        float d=CalcDistance2D(e.head.x, e.head.y, c.x, c.y);
        if(d>gCfg.aimFov/2)continue;if(d<bd){bd=d;best=&e;}}
    if(!best||bd<6)return;
    CGPoint origin={sz.width*0.78,sz.height*0.62};
    CGPoint tgt={origin.x+(best->head.x-c.x)*gCfg.smooth,origin.y+(best->head.y-c.y)*gCfg.smooth};
    FFSendDrag(origin,tgt,4);
}
