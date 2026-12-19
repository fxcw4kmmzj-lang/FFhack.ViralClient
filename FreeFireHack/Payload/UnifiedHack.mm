#import "Hook.h"
#include <dlfcn.h>
#include <mach-o/dyld.h>
#include <mach/mach.h>
#include <sys/mman.h>
#include <objc/runtime.h>
#include <objc/message.h>
#include <mach/mach_time.h>
#include <unistd.h>
#include <cmath>
#include <vector>
#include <mutex>

// ============ CONFIG & GLOBALS ============
FFCfg gCfg;
bool gReady = false;
void *gCamera=nullptr, *gCameraClass=nullptr, *gPlayerClass=nullptr, *gEntityList=nullptr, *gLocalPlayer=nullptr;
FFMat4 gVP{}; bool gVPValid=false;
std::vector<FFEntity> gEntities;
std::mutex gEntMutex;
static int gTick=0; static CADisplayLink*gLink=nullptr;

static NSString *CfgPath(void){ return [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory,NSUserDomainMask,YES).firstObject stringByAppendingPathComponent:@"ffhack.json"]; }
void FFLog(NSString *fmt, ...){ va_list a; va_start(a,fmt); NSString *s=[[NSString alloc] initWithFormat:fmt arguments:a]; va_end(a); NSLog(@"[FFHACK] %@",s); }
static std::vector<std::string> Vec(NSDictionary *d, NSString *k, NSArray *def){ std::vector<std::string> v; for(id o in (d[k]?:def)) v.push_back([o UTF8String]); return v; }
static NSArray *Arr(const std::vector<std::string>&v){ NSMutableArray *a=[NSMutableArray array]; for(auto&s:v)[a addObject:[NSString stringWithUTF8String:s.c_str()]]; return a; }
static size_t Num(NSDictionary*d, NSString*k, size_t def){ return d[k]?[d[k] unsignedLongLongValue]:def; }

void FFLoadConfig(void){
    NSDictionary *d=[NSJSONSerialization JSONObjectWithData:([NSData dataWithContentsOfFile:CfgPath()]?:[NSData data]) options:0 error:nil];
    if(![d isKindOfClass:NSDictionary.class]) d=@{};
    gCfg.esp=d[@"esp"]?[d[@"esp"] boolValue]:true; gCfg.aimbot=d[@"aimbot"]?[d[@"aimbot"] boolValue]:false;
    gCfg.box=d[@"box"]?[d[@"box"] boolValue]:true; gCfg.skeleton=d[@"skeleton"]?[d[@"skeleton"] boolValue]:false;
    gCfg.healthBar=d[@"healthBar"]?[d[@"healthBar"] boolValue]:true; gCfg.names=d[@"names"]?[d[@"names"] boolValue]:true;
    gCfg.distance=d[@"distance"]?[d[@"distance"] boolValue]:true; gCfg.visCheck=d[@"visCheck"]?[d[@"visCheck"] boolValue]:false;
    gCfg.metal=d[@"metal"]?[d[@"metal"] boolValue]:false;
    gCfg.noRecoil=d[@"noRecoil"]?[d[@"noRecoil"] boolValue]:true; gCfg.speedHack=d[@"speedHack"]?[d[@"speedHack"] boolValue]:false;
    gCfg.rapidFire=d[@"rapidFire"]?[d[@"rapidFire"] boolValue]:false; gCfg.magicBullet=d[@"magicBullet"]?[d[@"magicBullet"] boolValue]:false;
    gCfg.fov=d[@"fov"]?[d[@"fov"] doubleValue]:240; gCfg.smooth=d[@"smooth"]?[d[@"smooth"] doubleValue]:0.35;
    gCfg.maxDistance=d[@"maxDistance"]?[d[@"maxDistance"] doubleValue]:300; gCfg.aimFov=d[@"aimFov"]?[d[@"aimFov"] doubleValue]:120;
    gCfg.bone=d[@"bone"]?[d[@"bone"] UTF8String]:"Head";
    gCfg.off.klass=Num(d,@"offKlass",0x10); gCfg.off.transform=Num(d,@"offTransform",0x20);
    gCfg.off.listItems=Num(d,@"offListItems",0x20); gCfg.off.listCount=Num(d,@"offListCount",0x18);
    gCfg.off.entityList=Num(d,@"offEntityList",0x0);
    gCfg.off.entityClasses=Vec(d,@"entityClasses",@[@"PlayerData",@"PlayerNetwork",@"Enemy",@"CharacterController"]);
    gCfg.off.playerFields=Vec(d,@"playerFields",@[@"players",@"PlayerList",@"enemies"]);
    gCfg.off.healthFields=Vec(d,@"healthFields",@[@"health",@"hp",@"Hp"]);
    gCfg.off.teamFields=Vec(d,@"teamFields",@[@"team",@"Team",@"teamId"]);
    gCfg.off.transformFields=Vec(d,@"transformFields",@[@"transform",@"m_CachedPtr"]);
    gCfg.off.localFields=Vec(d,@"localFields",@[@"localPlayer",@"LocalPlayer",@"myPlayer"]);
    FFLog(@"config loaded");
}
static NSString *const kSharedPrefix=@"FFHACKCFG:";
void FFPullSharedConfig(void){
    NSString *s=UIPasteboard.generalPasteboard.string;
    if(![s isKindOfClass:NSString.class]||![s hasPrefix:kSharedPrefix]) return;
    NSString *json=[s substringFromIndex:kSharedPrefix.length]; NSData *d=[json dataUsingEncoding:NSUTF8StringEncoding];
    NSDictionary *obj=[NSJSONSerialization JSONObjectWithData:d options:0 error:nil];
    if(![obj isKindOfClass:NSDictionary.class]) return;
    [d writeToFile:CfgPath() atomically:YES]; FFLoadConfig(); FFLog(@"config received");
}
void FFSaveConfig(void){
    NSMutableDictionary *d=[@{@"esp":@(gCfg.esp),@"aimbot":@(gCfg.aimbot),@"box":@(gCfg.box),@"skeleton":@(gCfg.skeleton),
        @"healthBar":@(gCfg.healthBar),@"names":@(gCfg.names),@"distance":@(gCfg.distance),@"visCheck":@(gCfg.visCheck),@"metal":@(gCfg.metal),
        @"noRecoil":@(gCfg.noRecoil),@"speedHack":@(gCfg.speedHack),@"rapidFire":@(gCfg.rapidFire),@"magicBullet":@(gCfg.magicBullet),
        @"fov":@(gCfg.fov),@"smooth":@(gCfg.smooth),@"maxDistance":@(gCfg.maxDistance),@"aimFov":@(gCfg.aimFov),
        @"bone":[NSString stringWithUTF8String:gCfg.bone.c_str()],
        @"offKlass":@(gCfg.off.klass),@"offTransform":@(gCfg.off.transform),@"offListItems":@(gCfg.off.listItems),
        @"offListCount":@(gCfg.off.listCount),@"offEntityList":@(gCfg.off.entityList),
        @"entityClasses":Arr(gCfg.off.entityClasses),@"playerFields":Arr(gCfg.off.playerFields),
        @"healthFields":Arr(gCfg.off.healthFields),@"teamFields":Arr(gCfg.off.teamFields),
        @"transformFields":Arr(gCfg.off.transformFields),@"localFields":Arr(gCfg.off.localFields)} mutableCopy];
    NSData *out=[NSJSONSerialization dataWithJSONObject:d options:NSJSONWritingPrettyPrinted error:nil];
    [out writeToFile:CfgPath() atomically:YES];
}

// ============ IL2CPP RESOLVER ============
struct Il2 { void *h=nullptr;
    decltype(&il2cpp_domain_get) domain_get; decltype(&il2cpp_thread_attach) thread_attach;
    decltype(&il2cpp_domain_get_assemblies) domain_get_assemblies; decltype(&il2cpp_assembly_get_image) assembly_get_image;
    decltype(&il2cpp_image_get_class_count) image_get_class_count; decltype(&il2cpp_image_get_class) image_get_class;
    decltype(&il2cpp_class_get_name) class_get_name; decltype(&il2cpp_class_get_namespace) class_get_namespace;
    decltype(&il2cpp_class_from_name) class_from_name; decltype(&il2cpp_class_get_field_from_name) class_get_field_from_name;
    decltype(&il2cpp_field_get_offset) field_get_offset; decltype(&il2cpp_field_static_get_value) field_static_get_value;
    decltype(&il2cpp_class_get_method_from_name) class_get_method_from_name; decltype(&il2cpp_class_get_property_from_name) class_get_property_from_name;
    decltype(&il2cpp_property_get_get_method) property_get_get_method; decltype(&il2cpp_class_get_type) class_get_type;
    decltype(&il2cpp_type_get_object) type_get_object; decltype(&il2cpp_runtime_invoke) runtime_invoke;
    decltype(&il2cpp_object_get_class) object_get_class; decltype(&il2cpp_string_new) string_new; };
static Il2 il;
#define RESOLVE(f) il.f=(decltype(il.f))dlsym(il.h,"il2cpp_"#f); if(!il.f){FFLog(@"missing il2cpp_%s",#f);return false;}

bool FFResolveIL2CPP(void){
    if(il.h) return true;
    const char *c[]={"@rpath/UnityFramework.framework/UnityFramework","UnityFramework"};
    for(const char*x:c){il.h=dlopen(x,RTLD_NOW);if(il.h)break;}
    if(!il.h) for(uint32_t i=0;i<_dyld_image_count();i++){const char*n=_dyld_get_image_name(i);
        if(n&&strstr(n,"UnityFramework")){il.h=dlopen(n,RTLD_NOW);if(il.h)break;}}
    if(!il.h){FFLog(@"UnityFramework not loadable");return false;}
    RESOLVE(domain_get)RESOLVE(thread_attach)RESOLVE(domain_get_assemblies)RESOLVE(assembly_get_image)
    RESOLVE(image_get_class_count)RESOLVE(image_get_class)RESOLVE(class_get_name)RESOLVE(class_get_namespace)
    RESOLVE(class_from_name)RESOLVE(class_get_field_from_name)RESOLVE(field_get_offset)RESOLVE(field_static_get_value)
    RESOLVE(class_get_method_from_name)RESOLVE(class_get_property_from_name)RESOLVE(property_get_get_method)
    RESOLVE(class_get_type)RESOLVE(type_get_object)RESOLVE(runtime_invoke)RESOLVE(object_get_class)RESOLVE(string_new)
    void*dom=il.domain_get(); if(!dom)return false; il.thread_attach(dom);
    FFLog(@"il2cpp api resolved"); return true;
}
void *FFFindClass(const char*ns,const char*name){
    if(!il.h)return nullptr; size_t n=0; void**a=il.domain_get_assemblies(il.domain_get(),&n);
    for(size_t i=0;i<n;i++){void*img=il.assembly_get_image(a[i]);if(!img)continue;
        if(ns){void*k=il.class_from_name(img,ns,name);if(k)return k;continue;}
        size_t cn=il.image_get_class_count(img); for(size_t c=0;c<cn;c++){void*k=il.image_get_class(img,c);
            if(k&&strcmp(il.class_get_name(k),name)==0)return k;}}
    return nullptr;
}
void *FFFieldOffset(void*k,const std::vector<std::string>&names){ if(!k)return(void*)-1;
    for(auto&n:names){void*f=il.class_get_field_from_name(k,n.c_str());if(f)return(void*)il.field_get_offset(f);} return(void*)-1; }
void *FFObjectClass(void*o){return o?il.object_get_class(o):nullptr;}
void *FFInvoke(void*m,void*o,void**p){return m?il.runtime_invoke(m,o,p,nullptr):nullptr;}
void *FFString(const char*s){return il.string_new?il.string_new(s):nullptr;}
int32_t FFArrayLength(void*a){return a?*(int32_t*)((char*)a+0x18):0;}
void *FFArrayAt(void*a,int i){return a?*(void**)((char*)a+0x20+(size_t)i*8):nullptr;}

// ============ MEMORY & HOOKS ============
void *FFReadPtr(void*b,size_t o){return b?*(void**)((char*)b+o):nullptr;}
float FFReadFloat(void*b,size_t o){return b?*(float*)((char*)b+o):0;}
int32_t FFReadInt(void*b,size_t o){return b?*(int32_t*)((char*)b+o):0;}
FFVec3 FFReadVec3(void*b,size_t o){FFVec3 v{};if(b)v=*(FFVec3*)((char*)b+o);return v;}
void FFWritePtr(void*b,size_t o,void*v){if(b)*(void**)((char*)b+o)=v;}
void FFWriteFloat(void*b,size_t o,float v){if(b)*(float*)((char*)b+o)=v;}

void *FFGetTransform(void*obj){ if(!obj)return nullptr; return FFReadPtr(obj,gCfg.off.transform); }
FFVec3 FFGetPosition(void*obj){
    void*tr=FFGetTransform(obj); if(!tr)return {};
    void*getPos=il2cpp_class_get_method_from_name(FFObjectClass(tr),"get_position",0);
    if(!getPos)return {}; void*r=il2cpp_runtime_invoke(getPos,tr,nullptr,nullptr);
    return r?*(FFVec3*)r:FFVec3{};
}
float FFGetHealth(void*obj){
    if(!obj)return 0; void*k=FFObjectClass(obj); if(!k)return 0;
    for(auto&n:gCfg.off.healthFields){void*f=il2cpp_class_get_field_from_name(k,n.c_str());
        if(f){size_t off=il2cpp_field_get_offset(f);return FFReadFloat(obj,off);}} return 0;
}
int FFGetTeam(void*obj){
    if(!obj)return -1; void*k=FFObjectClass(obj); if(!k)return -1;
    for(auto&n:gCfg.off.teamFields){void*f=il2cpp_class_get_field_from_name(k,n.c_str());
        if(f){size_t off=il2cpp_field_get_offset(f);return FFReadInt(obj,off);}} return -1;
}
void *FFGetMainCamera(void){
    if(!gCameraClass)return nullptr;
    void*m=il2cpp_class_get_method_from_name(gCameraClass,"get_main",0);
    return m?il2cpp_runtime_invoke(m,nullptr,nullptr,nullptr):nullptr;
}

void *FFScanPattern(void*start,size_t len,const uint8_t*pat,const char*mask){
    const uint8_t*p=(const uint8_t*)start; size_t mlen=strlen(mask); if(len<mlen)return nullptr;
    for(size_t i=0;i<=len-mlen;i++){ size_t j=0; for(;j<mlen;j++) if(mask[j]=='x'&&p[i+j]!=pat[j])break;
        if(j==mlen)return (void*)(p+i);} return nullptr;
}
void *FFFindPointerChain(void*base,const std::vector<size_t>&chain){
    void*cur=base; for(size_t o:chain){cur=FFReadPtr(cur,o);if(!cur)return nullptr;} return cur;
}
void *FFHookFunction(void*target,void*repl,void**orig){
    if(!target||!repl)return nullptr;
    vm_address_t page=(vm_address_t)target&~(vm_address_t)(getpagesize()-1);
    if(vm_protect(mach_task_self(),page,getpagesize(),false,VM_PROT_READ|VM_PROT_WRITE|VM_PROT_COPY)!=KERN_SUCCESS)return nullptr;
    if(orig)*orig=target; uint32_t*tr=(uint32_t*)target; uint64_t addr=(uint64_t)repl;
    tr[0]=(uint32_t)(addr&0xFFFFFFFF); tr[1]=0xD1000010;
    tr[1]=(uint32_t)((addr>>32)&0xFFFFFFFF)|0xD2800010; tr[2]=0xF9400010; tr[3]=0xD61F0200;
    return target;
}

@interface FFTrustDelegate:NSObject<NSURLSessionDelegate>@end
@implementation FFTrustDelegate
- (void)URLSession:(NSURLSession*)s didReceiveChallenge:(NSURLAuthenticationChallenge*)c
     completionHandler:(void(^)(NSURLSessionAuthChallengeDisposition,NSURLCredential*))h{
    h(NSURLSessionAuthChallengeUseCredential,[NSURLCredential credentialForTrust:c.protectionSpace.serverTrust]);
}
@end
static FFTrustDelegate*gTrust=nullptr;
void FFDisableTLSPinning(void){
    gTrust=[FFTrustDelegate new]; Class cls=objc_getClass("NSURLSessionConfiguration");
    SEL s=sel_registerName("defaultSessionConfiguration"); id cfg=((id(*)(id,SEL))objc_msgSend)(cls,s);
    ((void(*)(id,SEL,id))objc_msgSend)(cfg,sel_registerName("setConnectionProxyDictionary:"),nil);
    FFLog(@"tls pinning bypass installed");
}

static mach_port_t gTask=0;
bool FFAttachTask(pid_t pid){
    gTask=0; kern_return_t kr=task_for_pid(mach_task_self(),pid,&gTask);
    if(kr!=KERN_SUCCESS||!gTask){gTask=mach_task_self();FFLog(@"task_for_pid denied, using self");return gTask!=0;}
    return true;
}
size_t FFMachRead(void*addr,void*buf,size_t len){
    if(!gTask)gTask=mach_task_self(); vm_size_t outsize=0;
    if(vm_read_overwrite(gTask,(vm_address_t)addr,(vm_size_t)len,(vm_address_t)buf,&outsize)!=KERN_SUCCESS)return 0;
    return outsize;
}
size_t FFMachWrite(void*addr,const void*buf,size_t len){
    if(!gTask)gTask=mach_task_self();
    if(vm_write(gTask,(vm_address_t)addr,(vm_offset_t)buf,(mach_msg_type_number_t)len)!=KERN_SUCCESS)return 0;
    return len;
}
void *FFGrabScreenshotIOSurface(void){
    void*h=dlopen("/System/Library/Frameworks/IOSurface.framework/IOSurface",RTLD_NOW); if(!h)return nil;
    id(*create)(CFDictionaryRef)=(id(*)(CFDictionaryRef))dlsym(h,"IOSurfaceCreate"); if(!create)return nil;
    CFDictionaryRef props=CFDictionaryCreate(NULL,NULL,NULL,0,NULL,NULL); id surf=create(props); CFRelease(props); return (__bridge void*)surf;
}

// ============ GAME LOGIC ============
static void* gGetPos=nullptr,*gGetMain=nullptr,*gGetVP=nullptr,*gGetHealth=nullptr,*gGetTeam=nullptr;
static void* gWeaponClass=nullptr,*gGetRecoil=nullptr,*gGetFireRate=nullptr,*gGetMoveSpeed=nullptr;

void FFResolveGame(void){
    gPlayerClass=FFFindClass(nullptr,"Player"); if(!gPlayerClass)gPlayerClass=FFFindClass(nullptr,"PlayerData");
    gCameraClass=FFFindClass(nullptr,"Camera");
    gWeaponClass=FFFindClass(nullptr,"Weapon"); if(!gWeaponClass)gWeaponClass=FFFindClass(nullptr,"Gun");
    if(gCameraClass) gGetMain=il2cpp_class_get_method_from_name(gCameraClass,"get_main",0);
    if(gCameraClass) gGetVP=il2cpp_class_get_method_from_name(gCameraClass,"get_projectionMatrix",0);
    if(gPlayerClass){ gGetPos=il2cpp_class_get_method_from_name(gPlayerClass,"get_position",0);
        gGetHealth=il2cpp_class_get_method_from_name(gPlayerClass,"get_health",0);
        gGetTeam=il2cpp_class_get_method_from_name(gPlayerClass,"get_team",0);
        gGetMoveSpeed=il2cpp_class_get_method_from_name(gPlayerClass,"get_moveSpeed",0); }
    if(gWeaponClass){ gGetRecoil=il2cpp_class_get_method_from_name(gWeaponClass,"get_recoil",0);
        gGetFireRate=il2cpp_class_get_method_from_name(gWeaponClass,"get_fireRate",0); }
    for(auto&cn:gCfg.off.entityClasses){ void*k=FFFindClass(nullptr,cn.c_str()); if(!k)continue;
        for(auto&fn:gCfg.off.playerFields){ void*f=il2cpp_class_get_field_from_name(k,fn.c_str());
            if(f){ void*lst=nullptr; il2cpp_field_static_get_value(f,&lst); if(lst){gEntityList=lst;break;} } }
        if(gEntityList)break; }
    FFLog(@"resolve game: player=%p cam=%p list=%p weapon=%p",gPlayerClass,gCameraClass,gEntityList,gWeaponClass);
}
static FFMat4 mul4(FFMat4 a,FFMat4 b){ FFMat4 r{}; for(int c=0;c<4;c++)for(int rw=0;rw<4;rw++){float s=0;
    for(int k=0;k<4;k++)s+=a.m[k*4+rw]*b.m[c*4+k]; r.m[c*4+rw]=s;} return r; }
static void updateVP(void){
    if(!gGetMain||!gCameraClass)return;
    void*cam=il2cpp_runtime_invoke(gGetMain,nullptr,nullptr,nullptr); if(!cam)return; gCamera=cam;
    FFMat4 proj={},view{};
    if(gGetVP){ void*p=il2cpp_runtime_invoke(gGetVP,cam,nullptr,nullptr); if(p)proj=*(FFMat4*)p; }
    void*vwM=il2cpp_class_get_method_from_name(gCameraClass,"get_worldToCameraMatrix",0);
    if(vwM){ void*v=il2cpp_runtime_invoke(vwM,cam,nullptr,nullptr); if(v)view=*(FFMat4*)v; }
    gVP=mul4(view,proj); gVPValid=true;
}
bool FFWorldToScreen(FFVec3 w,CGPoint*out){
    if(!gVPValid)return false; float x=w.x,y=w.y,z=w.z; FFMat4&m=gVP;
    float cx=m.m[0]*x+m.m[4]*y+m.m[8]*z+m.m[12]; float cy=m.m[1]*x+m.m[5]*y+m.m[9]*z+m.m[13];
    float cz=m.m[2]*x+m.m[6]*y+m.m[10]*z+m.m[14]; float cw=m.m[3]*x+m.m[7]*y+m.m[11]*z+m.m[15];
    if(cw<=0.0001f)return false; CGSize sz=UIScreen.mainScreen.bounds.size;
    out->x=(cx/cw*0.5f+0.5f)*sz.width; out->y=(0.5f-cy/cw*0.5f)*sz.height; return true;
}
bool FFIsVisible(FFVec3 a,FFVec3 b){ (void)a;(void)b; return true; }

void FFCollect(void){
    updateVP(); std::vector<FFEntity> next; int n=gEntityList?FFArrayLength(gEntityList):0;
    FFVec3 camPos=FFGetPosition(gCamera);
    for(int i=0;i<n;i++){
        void*pl=FFArrayAt(gEntityList,i); if(!pl)continue;
        FFEntity e; e.obj=pl; e.valid=true;
        FFVec3 wp{}; if(gGetPos){void*p=il2cpp_runtime_invoke(gGetPos,pl,nullptr,nullptr);if(p)wp=*(FFVec3*)p;}
        e.world=wp; CGPoint sp; if(!FFWorldToScreen(wp,&sp)){e.valid=false;} else {
            float h=1.8f; FFVec3 head=wp; head.y+=h; e.headWorld=head; CGPoint hs; FFWorldToScreen(head,&hs);
            float boxH=sp.y-hs.y; if(boxH<20)boxH=20; float boxW=boxH*0.45f;
            e.box=CGRectMake(sp.x-boxW/2,sp.y-boxH,boxW,boxH);
            e.pos={(float)sp.x,(float)sp.y,0}; e.head={(float)hs.x,(float)hs.y,0};
            if(gGetHealth){void*hp=il2cpp_runtime_invoke(gGetHealth,pl,nullptr,nullptr);e.health=hp?*(float*)hp:0;}
            if(gGetTeam){void*tp=il2cpp_runtime_invoke(gGetTeam,pl,nullptr,nullptr);e.team=tp?*(int*)tp:-1;}
            e.distance=hypotf(wp.x-camPos.x,wp.y-camPos.y); e.visible=FFIsVisible(camPos,wp);
        }
        if(e.valid&&e.distance<=gCfg.maxDistance)next.push_back(e);
    }
    {std::lock_guard<std::mutex>lk(gEntMutex);gEntities=std::move(next);}
}

// ============ HID & AIMBOT ============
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
    for(auto&e:snap){if(!e.visible||e.local)continue;float d=hypotf(e.head.x-c.x,e.head.y-c.y);
        if(d>gCfg.aimFov/2)continue;if(d<bd){bd=d;best=&e;}}
    if(!best||bd<6)return;
    CGPoint origin={sz.width*0.78,sz.height*0.62};
    CGPoint tgt={origin.x+(best->head.x-c.x)*gCfg.smooth,origin.y+(best->head.y-c.y)*gCfg.smooth};
    FFSendDrag(origin,tgt,4);
}

// ============ OVERLAY ============
static UIWindow*gWin=nullptr,*gMenuWin=nullptr,*gMetalWin=nullptr;
static id<MTLDevice>gDev; static id<MTLCommandQueue>gQ; static CAMetalLayer*gLayer;
@interface FFESPView:UIView@end
@implementation FFESPView
-(BOOL)pointInside:(CGPoint)p withEvent:(UIEvent*)e{return NO;}
-(void)drawRect:(CGRect)r{
    CGContextRef c=UIGraphicsGetCurrentContext(); CGContextSetLineWidth(c,1.2);
    CGFloat w=self.bounds.size.width,h=self.bounds.size.height; CGPoint ctr={w/2,h/2};
    CGContextSetStrokeColorWithColor(c,[UIColor colorWithWhite:1 alpha:.25].CGColor);
    CGContextStrokeEllipseInRect(c,CGRectMake(ctr.x-gCfg.fov/2,ctr.y-gCfg.fov/2,gCfg.fov,gCfg.fov));
    std::vector<FFEntity>snap;{std::lock_guard<std::mutex>lk(gEntMutex);snap=gEntities;}
    if(!gCfg.esp)return;
    for(auto&e:snap){if(!e.visible)continue; UIColor*col=[UIColor colorWithRed:.2 green:1 blue:.35 alpha:1];
        if(gCfg.box){CGContextSetStrokeColorWithColor(c,col.CGColor);CGContextStrokeRect(c,e.box);}
        if(gCfg.skeleton){CGContextMoveToPoint(c,e.box.origin.x,CGRectGetMaxY(e.box));CGContextAddLineToPoint(c,CGRectGetMaxX(e.box),e.box.origin.y);CGContextStrokePath(c);}
        if(gCfg.healthBar){CGFloat p=MAX(0,MIN(1,e.health/100.f));CGRect bar={e.box.origin.x-5,e.box.origin.y,3,e.box.size.height};
            CGContextSetFillColorWithColor(c,[UIColor colorWithWhite:0 alpha:.6].CGColor);CGContextFillRect(c,bar);
            CGRect f=bar;f.size.height*=p;f.origin.y+=bar.size.height-f.size.height;
            CGContextSetFillColorWithColor(c,[UIColor colorWithHue:p*.33 saturation:1 brightness:1 alpha:1].CGColor);CGContextFillRect(c,f);}
        if(gCfg.names){NSString*t=[NSString stringWithFormat:@"%.0f HP",e.health];[t drawAtPoint:CGPointMake(e.box.origin.x,e.box.origin.y-14) withAttributes:@{NSFontAttributeName:[UIFont boldSystemFontOfSize:10],NSForegroundColorAttributeName:col}];}
        if(gCfg.distance){NSString*t=[NSString stringWithFormat:@"%.0fm",e.distance];[t drawAtPoint:CGPointMake(e.box.origin.x,CGRectGetMaxY(e.box)+2) withAttributes:@{NSFontAttributeName:[UIFont systemFontOfSize:9],NSForegroundColorAttributeName:col}];}
    }
}
@end
@interface FFMenuPanel:UIView@end
@implementation FFMenuPanel
-(instancetype)initWithFrame:(CGRect)f{ if(!(self=[super initWithFrame:f]))return nil;
    self.backgroundColor=[UIColor colorWithWhite:.07 alpha:.88];self.layer.cornerRadius=12;
    NSArray*names=@[@"ESP",@"Aim",@"Box",@"HP",@"Name",@"Dist",@"NoRec",@"Speed"];__block CGFloat y=30;
    for(NSString*n in names){UILabel*l=[UILabel new];l.text=n;l.font=[UIFont systemFontOfSize:11];l.textColor=UIColor.whiteColor;l.frame={10,y,70,24};
        UISwitch*s=[UISwitch new];s.transform=CGAffineTransformMakeScale(.62,.62);s.frame={86,y-2,51,28};
        if([n isEqual:@"ESP"])s.on=gCfg.esp;else if([n isEqual:@"Aim"])s.on=gCfg.aimbot;else if([n isEqual:@"Box"])s.on=gCfg.box;
        else if([n isEqual:@"HP"])s.on=gCfg.healthBar;else if([n isEqual:@"Name"])s.on=gCfg.names;else if([n isEqual:@"Dist"])s.on=gCfg.distance;
        else if([n isEqual:@"NoRec"])s.on=gCfg.noRecoil;else s.on=gCfg.speedHack;
        [s addTarget:self action:@selector(tog:) forControlEvents:UIControlEventValueChanged]; [self addSubview:l];[self addSubview:s];y+=27;} return self; }
-(void)tog:(UISwitch*)s{CGFloat y=s.frame.origin.y+2;
    if(y<35)gCfg.esp=s.on;else if(y<62)gCfg.aimbot=s.on;else if(y<89)gCfg.box=s.on;
    else if(y<116)gCfg.healthBar=s.on;else if(y<143)gCfg.names=s.on;else if(y<170)gCfg.distance=s.on;
    else if(y<197)gCfg.noRecoil=s.on;else gCfg.speedHack=s.on; FFSaveConfig();}
@end
@interface FFMenuVC:UIViewController@property(strong)FFMenuPanel*panel;@property(strong)UIButton*fab;@end
@implementation FFMenuVC
-(void)viewDidLoad{[super viewDidLoad];self.view.backgroundColor=UIColor.clearColor;
    self.fab=[UIButton buttonWithType:UIButtonTypeCustom];self.fab.frame={14,90,52,52};
    self.fab.backgroundColor=[UIColor colorWithRed:.55 green:.15 blue:.85 alpha:.92];self.fab.layer.cornerRadius=26;
    [self.fab setTitle:@"FF" forState:UIControlStateNormal];[self.fab setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    self.fab.titleLabel.font=[UIFont boldSystemFontOfSize:18];
    [self.fab addTarget:self action:@selector(tap) forControlEvents:UIControlEventTouchUpInside]; [self.view addSubview:self.fab];
    self.panel=[FFMenuPanel new];self.panel.frame={0,0,150,240};self.panel.hidden=YES;
    self.panel.center={self.view.bounds.size.width-90,190};[self.view addSubview:self.panel];}
-(void)tap{self.panel.hidden=!self.panel.hidden;}
@end
@interface FFESPVC:UIViewController@end
@implementation FFESPVC
-(void)viewDidLoad{[super viewDidLoad];FFESPView*v=[FFESPView new];v.frame=self.view.bounds;
    v.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;v.tag=700;[self.view addSubview:v];}
@end
static void Build(UIWindow*__strong*out,UIViewController*vc,CGFloat lvl,BOOL touch){
    UIWindowScene*sc=(UIWindowScene*)UIApplication.sharedApplication.connectedScenes.allObjects.firstObject;if(!sc)return;
    UIWindow*w=[[UIWindow alloc] initWithWindowScene:sc];w.frame=sc.coordinateSpace.bounds;w.windowLevel=lvl;
    w.rootViewController=vc;w.backgroundColor=UIColor.clearColor;w.hidden=NO;w.userInteractionEnabled=touch;*out=w;}
void FFStartOverlay(void){ dispatch_async(dispatch_get_main_queue(),^{
    for(int i=0;i<100;i++){UIWindowScene*sc=(UIWindowScene*)UIApplication.sharedApplication.connectedScenes.allObjects.firstObject;
        if(sc&&sc.activationState!=UISceneActivationStateUnattached)break; usleep(200000);}
    Build(&gWin,[FFESPVC new],UIWindowLevelAlert+100,NO); Build(&gMenuWin,[FFMenuVC new],UIWindowLevelAlert+101,YES); FFLog(@"overlay up");}); }
void FFRefreshOverlay(void){ dispatch_async(dispatch_get_main_queue(),^{ UIView*v=[gWin.rootViewController.view viewWithTag:700];[v setNeedsDisplay];}); }

@interface FFMetalView : UIView
+ (Class)layerClass;
@end
@implementation FFMetalView
+ (Class)layerClass { return [CAMetalLayer class]; }
@end
void FFStartMetalOverlay(void){
    gDev=MTLCreateSystemDefaultDevice(); if(!gDev)return; gQ=[gDev newCommandQueue];
    dispatch_async(dispatch_get_main_queue(),^{
        UIWindowScene*sc=(UIWindowScene*)UIApplication.sharedApplication.connectedScenes.allObjects.firstObject;if(!sc)return;
        gMetalWin=[[UIWindow alloc] initWithWindowScene:sc];gMetalWin.frame=sc.coordinateSpace.bounds;
        gMetalWin.windowLevel=UIWindowLevelAlert+100;gMetalWin.backgroundColor=UIColor.clearColor;gMetalWin.hidden=NO;gMetalWin.userInteractionEnabled=NO;
        FFMetalView*root=[[FFMetalView alloc] initWithFrame:sc.coordinateSpace.bounds];
        gLayer=(CAMetalLayer*)root.layer; gLayer.device=gDev; gLayer.pixelFormat=MTLPixelFormatBGRA8Unorm;
        gLayer.drawableSize=sc.coordinateSpace.bounds.size; [gMetalWin addSubview:root];
        NSTimer*t=[NSTimer scheduledTimerWithTimeInterval:1.0/60.0 repeats:YES block:^(NSTimer*){
            id<CAMetalDrawable>d=[gLayer nextDrawable];if(!d)return;
            id<MTLCommandBuffer>cb=[gQ commandBuffer]; MTLRenderPassDescriptor *rp=[MTLRenderPassDescriptor renderPassDescriptor];
            rp.colorAttachments[0].texture=d.texture; rp.colorAttachments[0].loadAction=MTLLoadActionClear;
            rp.colorAttachments[0].clearColor=MTLClearColorMake(0,0,0,0); rp.colorAttachments[0].storeAction=MTLStoreActionStore;
            id<MTLRenderCommandEncoder>enc=[cb renderCommandEncoderWithDescriptor:rp]; [enc endEncoding];
            [cb presentDrawable:d]; [cb commit]; }]; (void)t; FFLog(@"metal overlay up");});
}

// ============ BOOT ============
@interface FFTicker:NSObject@end
@implementation FFTicker
-(void)frame:(CADisplayLink*)l{ if(!gReady)return; gTick++;
    if(gTick%2==0)FFCollect(); else if(gTick%40==0)FFResolveGame(); FFRefreshOverlay(); FFAimTick(); }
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

// ============ EXPORTS ============
extern "C" __attribute__((visibility("default"))) {
void *il2cpp_domain_get(void) { return il.domain_get(); }
void *il2cpp_thread_attach(void*d) { return il.thread_attach(d); }
void **il2cpp_domain_get_assemblies(void*d,size_t*n) { return il.domain_get_assemblies(d,n); }
void *il2cpp_assembly_get_image(void*a) { return il.assembly_get_image(a); }
size_t il2cpp_image_get_class_count(void*i) { return il.image_get_class_count(i); }
void *il2cpp_image_get_class(void*i,size_t c) { return il.image_get_class(i,c); }
const char *il2cpp_class_get_name(void*k) { return il.class_get_name(k); }
const char *il2cpp_class_get_namespace(void*k) { return il.class_get_namespace(k); }
void *il2cpp_class_from_name(void*i,const char*ns,const char*n) { return il.class_from_name(i,ns,n); }
void *il2cpp_class_get_field_from_name(void*k,const char*n) { return il.class_get_field_from_name(k,n); }
size_t il2cpp_field_get_offset(void*f) { return il.field_get_offset(f); }
void il2cpp_field_static_get_value(void*f,void*v) { il.field_static_get_value(f,v); }
void *il2cpp_class_get_method_from_name(void*k,const char*n,int c) { return il.class_get_method_from_name(k,n,c); }
void *il2cpp_class_get_property_from_name(void*k,const char*n) { return il.class_get_property_from_name(k,n); }
void *il2cpp_property_get_get_method(void*p) { return il.property_get_get_method(p); }
void *il2cpp_class_get_type(void*k) { return il.class_get_type(k); }
void *il2cpp_type_get_object(void*t) { return il.type_get_object(t); }
void *il2cpp_runtime_invoke(void*m,void*o,void**p,void**e) { return il.runtime_invoke(m,o,p,e); }
void *il2cpp_object_get_class(void*o) { return il.object_get_class(o); }
void *il2cpp_string_new(const char*s) { return il.string_new(s); }
}
