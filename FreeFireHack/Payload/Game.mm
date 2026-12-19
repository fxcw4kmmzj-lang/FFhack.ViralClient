#import "Hook.h"
#include <mach/mach_time.h>
#include <unistd.h>
#include <cmath>

static CADisplayLink*gLink=nullptr; static int gTick=0;
typedef struct __IOHIDEvent*IOHIDEventRef; typedef double IOHIDFloat;
extern "C"{
IOHIDEventRef IOHIDEventCreateDigitizerEvent(CFAllocatorRef,uint64_t,uint32_t,uint32_t,uint32_t,uint32_t,uint32_t,IOHIDFloat,IOHIDFloat,IOHIDFloat,IOHIDFloat,IOHIDFloat,unsigned char,unsigned char,uint32_t);
IOHIDEventRef IOHIDEventCreateDigitizerFingerEvent(CFAllocatorRef,uint64_t,uint32_t,uint32_t,uint32_t,IOHIDFloat,IOHIDFloat,IOHIDFloat,IOHIDFloat,IOHIDFloat,unsigned char,unsigned char,uint32_t);
void IOHIDEventAppendEvent(IOHIDEventRef,IOHIDEventRef);
void IOHIDEventSetIntegerValue(IOHIDEventRef,uint32_t,int);
void IOHIDEventSetSenderID(IOHIDEventRef,uint64_t);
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
    if(steps<2)steps=2;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INTERACTIVE,0),^{
        Emit(from,kRange|kTouch|kPos|kStart);
        for(int i=1;i<=steps;i++){CGFloat t=(CGFloat)i/steps;
            usleep(7000);Emit(CGPointMake(from.x+(to.x-from.x)*t,from.y+(to.y-from.y)*t),kRange|kTouch|kPos);}
        usleep(7000);Emit(to,kRange|kTouch|kEnd);
    });
}

static void* gGetPos=nullptr,*gGetMain=nullptr,*gGetVP=nullptr,*gGetHealth=nullptr,*gGetTeam=nullptr;

void FFResolveGame(void){
    gPlayerClass=FFFindClass(nullptr,"Player"); if(!gPlayerClass)gPlayerClass=FFFindClass(nullptr,"PlayerData");
    gCameraClass=FFFindClass(nullptr,"Camera");
    if(gCameraClass) gGetMain=il2cpp_class_get_method_from_name(gCameraClass,"get_main",0);
    if(gCameraClass) gGetVP=il2cpp_class_get_method_from_name(gCameraClass,"get_projectionMatrix",0);
    if(gPlayerClass){
        gGetPos=il2cpp_class_get_method_from_name(gPlayerClass,"get_position",0);
        gGetHealth=il2cpp_class_get_method_from_name(gPlayerClass,"get_health",0);
        gGetTeam=il2cpp_class_get_method_from_name(gPlayerClass,"get_team",0);
    }
    for(auto&cn:gCfg.off.entityClasses){ void*k=FFFindClass(nullptr,cn.c_str()); if(!k)continue;
        for(auto&fn:gCfg.off.playerFields){ void*f=il2cpp_class_get_field_from_name(k,fn.c_str());
            if(f){ void*lst=nullptr; il2cpp_field_static_get_value(f,&lst); if(lst){gEntityList=lst;break;} } }
        if(gEntityList)break; }
    FFLog(@"resolve game: player=%p cam=%p list=%p",gPlayerClass,gCameraClass,gEntityList);
}
static FFMat4 mul4(FFMat4 a,FFMat4 b){ FFMat4 r{}; for(int c=0;c<4;c++)for(int rw=0;rw<4;rw++){float s=0;
    for(int k=0;k<4;k++)s+=a.m[k*4+rw]*b.m[c*4+k]; r.m[c*4+rw]=s;} return r; }
static void updateVP(void){
    if(!gGetMain||!gCameraClass)return;
    void*cam=il2cpp_runtime_invoke(gGetMain,nullptr,nullptr,nullptr); if(!cam)return;
    gCamera=cam;
    FFMat4 proj={},view{};
    if(gGetVP){ void*p=il2cpp_runtime_invoke(gGetVP,cam,nullptr,nullptr); if(p)proj=*(FFMat4*)p; }
    void*vwM=il2cpp_class_get_method_from_name(gCameraClass,"get_worldToCameraMatrix",0);
    if(vwM){ void*v=il2cpp_runtime_invoke(vwM,cam,nullptr,nullptr); if(v)view=*(FFMat4*)v; }
    gVP=mul4(view,proj); gVPValid=true;
}
bool FFWorldToScreen(FFVec3 w,CGPoint*out){
    if(!gVPValid)return false;
    float x=w.x,y=w.y,z=w.z; FFMat4&m=gVP;
    float cx=m.m[0]*x+m.m[4]*y+m.m[8]*z+m.m[12];
    float cy=m.m[1]*x+m.m[5]*y+m.m[9]*z+m.m[13];
    float cz=m.m[2]*x+m.m[6]*y+m.m[10]*z+m.m[14];
    float cw=m.m[3]*x+m.m[7]*y+m.m[11]*z+m.m[15];
    if(cw<=0.0001f)return false;
    CGSize sz=UIScreen.mainScreen.bounds.size;
    out->x=(cx/cw*0.5f+0.5f)*sz.width; out->y=(0.5f-cy/cw*0.5f)*sz.height;
    return true;
}
bool FFIsVisible(FFVec3 a,FFVec3 b){ (void)a;(void)b; return true; }

void FFCollect(void){
    updateVP();
    std::vector<FFEntity> next;
    int n=gEntityList?FFArrayLength(gEntityList):0;
    FFVec3 camPos=FFGetPosition(gCamera);
    for(int i=0;i<n;i++){
        void*pl=FFArrayAt(gEntityList,i); if(!pl)continue;
        FFEntity e; e.obj=pl; e.valid=true;
        FFVec3 wp{}; if(gGetPos){void*p=il2cpp_runtime_invoke(gGetPos,pl,nullptr,nullptr);if(p)wp=*(FFVec3*)p;}
        e.world=wp;
        CGPoint sp; if(!FFWorldToScreen(wp,&sp)){e.valid=false;} else {
            float h=1.8f; FFVec3 head=wp; head.y+=h; e.headWorld=head;
            CGPoint hs; FFWorldToScreen(head,&hs);
            float boxH=sp.y-hs.y; if(boxH<20)boxH=20; float boxW=boxH*0.45f;
            e.box=CGRectMake(sp.x-boxW/2,sp.y-boxH,boxW,boxH);
            e.pos={(float)sp.x,(float)sp.y,0}; e.head={(float)hs.x,(float)hs.y,0};
            if(gGetHealth){void*hp=il2cpp_runtime_invoke(gGetHealth,pl,nullptr,nullptr);e.health=hp?*(float*)hp:0;}
            if(gGetTeam){void*tp=il2cpp_runtime_invoke(gGetTeam,pl,nullptr,nullptr);e.team=tp?*(int*)tp:-1;}
            e.distance=hypotf(wp.x-camPos.x,wp.y-camPos.y);
            e.visible=FFIsVisible(camPos,wp);
        }
        if(e.valid&&e.distance<=gCfg.maxDistance)next.push_back(e);
    }
    {std::lock_guard<std::mutex>lk(gEntMutex);gEntities=std::move(next);}
}
void FFAimTick(void){
    if(!gCfg.aimbot||!gReady)return;
    std::vector<FFEntity>snap;{std::lock_guard<std::mutex>lk(gEntMutex);snap=gEntities;}
    CGSize sz=UIScreen.mainScreen.bounds.size; CGPoint c={sz.width/2,sz.height/2};
    FFEntity*best=nullptr;float bd=FLT_MAX;
    for(auto&e:snap){if(!e.visible||e.local)continue;float d=hypotf(e.head.x-c.x,e.head.y-c.y);
        if(d>gCfg.aimFov/2)continue;if(d<bd){bd=d;best=&e;}}
    if(!best||bd<6)return;
    CGPoint origin={sz.width*0.78,sz.height*0.62};
    CGPoint tgt={origin.x+(best->head.x-c.x)*gCfg.smooth,origin.y+(best->head.y-c.y)*gCfg.smooth};
    FFSendDrag(origin,tgt,4);
}
@interface FFTicker:NSObject@end
@implementation FFTicker
-(void)frame:(CADisplayLink*)l{ if(!gReady)return; gTick++;
    if(gTick%2==0)FFCollect(); else if(gTick%40==0)FFResolveGame();
    FFRefreshOverlay(); FFAimTick(); }
@end
static void Boot(void){
    FFLoadConfig(); FFDisableTLSPinning();
    dispatch_async(dispatch_get_main_queue(),^{
        int t=0; while(t++<60){if(FFResolveIL2CPP())break;usleep(500000);}
        if(!FFResolveIL2CPP()){FFLog(@"il2cpp never resolved");return;}
        FFPullSharedConfig(); FFResolveGame(); gReady=true;
        if(gCfg.metal)FFStartMetalOverlay(); else FFStartOverlay();
        FFTicker*tk=[FFTicker new]; gLink=[CADisplayLink displayLinkWithTarget:tk selector:@selector(frame:)];
        [gLink addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes]; FFLog(@"loop started");
    });
}
__attribute__((constructor)) static void Init(void){
    FFLog(@"dylib loaded in %s",getprogname());
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,3*NSEC_PER_SEC),dispatch_get_main_queue(),^{Boot();});
}
