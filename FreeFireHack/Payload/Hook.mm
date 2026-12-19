#import "Hook.h"
#include <dlfcn.h>
#include <mach-o/dyld.h>
#include <mach/mach.h>
#include <sys/mman.h>
#include <objc/runtime.h>
#include <objc/message.h>
#include <unistd.h>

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
void *FFFindClassByFields(const std::vector<std::string>&requiredFields){
    if(!il.h)return nullptr; size_t n=0; void**a=il.domain_get_assemblies(il.domain_get(),&n);
    for(size_t i=0;i<n;i++){void*img=il.assembly_get_image(a[i]);if(!img)continue;
        size_t cn=il.image_get_class_count(img);
        for(size_t c=0;c<cn;c++){void*k=il.image_get_class(img,c); if(!k)continue;
            int matches=0;
            for(auto&f:requiredFields){if(il.class_get_field_from_name(k,f.c_str()))matches++;}
            if(matches==(int)requiredFields.size())return k;
        }
    }
    return nullptr;
}
void *FFFieldOffset(void*k,const std::vector<std::string>&names){ if(!k)return(void*)-1;
    for(auto&n:names){void*f=il.class_get_field_from_name(k,n.c_str());if(f)return(void*)il.field_get_offset(f);} return(void*)-1; }
void *FFObjectClass(void*o){return o?il.object_get_class(o):nullptr;}
void *FFInvoke(void*m,void*o,void**p){return m?il.runtime_invoke(m,o,p,nullptr):nullptr;}
void *FFString(const char*s){return il.string_new?il.string_new(s):nullptr;}
int32_t FFArrayLength(void*a){return a?*(int32_t*)((char*)a+0x18):0;}
void *FFArrayAt(void*a,int i){return a?*(void**)((char*)a+0x20+(size_t)i*8):nullptr;}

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

// ============ HOOK INSTALLERS ============
static void* gOrigGetRecoil=nullptr;
static float HookedGetRecoil(void* weapon) {
    if(gCfg.noRecoil) return 0.0f;
    if(gOrigGetRecoil) return ((float(*)(void*))gOrigGetRecoil)(weapon);
    return 0.0f;
}
void FFInstallNoRecoilHook(void) {
    void* weaponClass = FFFindClass(nullptr, "Weapon");
    if(!weaponClass) weaponClass = FFFindClass(nullptr, "Gun");
    if(weaponClass) {
        void* getRecoil = il2cpp_class_get_method_from_name(weaponClass, "get_recoil", 0);
        if(getRecoil) {
            FFHookFunction(getRecoil, (void*)HookedGetRecoil, &gOrigGetRecoil);
            FFLog(@"Hooked Weapon::get_recoil");
        }
    }
}

static void* gOrigGetFireRate=nullptr;
static float HookedGetFireRate(void* weapon) {
    if(gCfg.rapidFire) return (float)gCfg.fireRate;
    if(gOrigGetFireRate) return ((float(*)(void*))gOrigGetFireRate)(weapon);
    return 1.0f;
}
void FFInstallRapidFireHook(void) {
    void* weaponClass = FFFindClass(nullptr, "Weapon");
    if(!weaponClass) weaponClass = FFFindClass(nullptr, "Gun");
    if(weaponClass) {
        void* getFireRate = il2cpp_class_get_method_from_name(weaponClass, "get_fireRate", 0);
        if(getFireRate) {
            FFHookFunction(getFireRate, (void*)HookedGetFireRate, &gOrigGetFireRate);
            FFLog(@"Hooked Weapon::get_fireRate");
        }
    }
}

static void* gOrigGetMoveSpeed=nullptr;
static float HookedGetMoveSpeed(void* player) {
    if(gCfg.speedHack) return (float)gCfg.speedMultiplier;
    if(gOrigGetMoveSpeed) return ((float(*)(void*))gOrigGetMoveSpeed)(player);
    return 1.0f;
}
void FFInstallSpeedHackHook(void) {
    void* playerClass = FFFindClass(nullptr, "Player");
    if(!playerClass) playerClass = FFFindClass(nullptr, "PlayerData");
    if(playerClass) {
        void* getMoveSpeed = il2cpp_class_get_method_from_name(playerClass, "get_moveSpeed", 0);
        if(getMoveSpeed) {
            FFHookFunction(getMoveSpeed, (void*)HookedGetMoveSpeed, &gOrigGetMoveSpeed);
            FFLog(@"Hooked Player::get_moveSpeed");
        }
    }
}

static void* gOrigGetHealth=nullptr;
static float HookedGetHealth(void* player) {
    if(gCfg.godMode) return 9999.0f;
    if(gOrigGetHealth) return ((float(*)(void*))gOrigGetHealth)(player);
    return 100.0f;
}
void FFInstallGodModeHook(void) {
    void* playerClass = FFFindClass(nullptr, "Player");
    if(!playerClass) playerClass = FFFindClass(nullptr, "PlayerData");
    if(playerClass) {
        void* getHealth = il2cpp_class_get_method_from_name(playerClass, "get_health", 0);
        if(getHealth) {
            FFHookFunction(getHealth, (void*)HookedGetHealth, &gOrigGetHealth);
            FFLog(@"Hooked Player::get_health for GodMode");
        }
    }
}

// ============ BOOT / INIT ============
static int gTick=0; static CADisplayLink*gLink=nullptr;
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
        FFPullSharedConfig(); FFResolveGame();
        FFInstallNoRecoilHook(); FFInstallRapidFireHook();
        FFInstallSpeedHackHook(); FFInstallGodModeHook();
        gReady=true;
        if(gCfg.metal)FFStartMetalOverlay(); else FFStartOverlay();
        FFTicker*tk=[FFTicker new]; gLink=[CADisplayLink displayLinkWithTarget:tk selector:@selector(frame:)];
        [gLink addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes]; FFLog(@"loop started");
    });
}
__attribute__((constructor)) static void Init(void){
    FFLog(@"dylib loaded in %s",getprogname());
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,3*NSEC_PER_SEC),dispatch_get_main_queue(),^{Boot();});
}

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
