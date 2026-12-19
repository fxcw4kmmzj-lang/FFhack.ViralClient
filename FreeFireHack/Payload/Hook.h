#pragma once
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <Metal/Metal.h>
#import <CoreVideo/CoreVideo.h>
#include <vector>
#include <string>
#include <mutex>
#include <cmath>
#include <cstring>
#include <cfloat>
#include <cstdint>

typedef struct { float x,y,z; } FFVec3;
typedef struct { float m[16]; } FFMat4;

struct FFEntity {
    void *obj=nullptr; FFVec3 world{},headWorld{},pos{},head{};
    CGRect box=CGRectZero; float health=0,distance=0;
    int team=-1; bool visible=false,valid=false,local=false;
};
struct FFOffsets {
    size_t klass=0x10,transform=0x20,listItems=0x20,listCount=0x18,entityList=0x0;
    std::vector<std::string> entityClasses,playerFields,healthFields,teamFields,transformFields,localFields;
};
struct FFCfg {
    // Combat
    bool aimbot=false,autoFire=false,targetHead=true;
    bool noRecoil=true,noSpread=false;
    bool rapidFire=false,magicBullet=false,throughWalls=false;
    double aimFov=120,smooth=0.35,recoilReduction=100,fireRate=5;
    // Visuals
    bool esp=true,box=true,skeleton=false,healthBar=true,names=true,distance=true,visCheck=false;
    bool chams=false,xray=false,radar=false;
    double fov=240,maxDistance=300,radarRange=200;
    std::string bone="Head"; std::string enemyColor="#FF0000";
    // Movement
    bool speedHack=false,teleport=false,flyHack=false,godMode=false,infiniteAmmo=false;
    double speedMultiplier=2.0,flyHeight=10;
    // Config
    FFOffsets off;
    std::vector<std::string> playerClasses,healthFields,teamFields,localFields;
};
extern FFCfg gCfg; extern bool gReady;
extern void *gCamera,*gCameraClass,*gPlayerClass,*gEntityList,*gLocalPlayer;
extern FFMat4 gVP; extern bool gVPValid;
extern std::vector<FFEntity> gEntities; extern std::mutex gEntMutex;

extern "C" {
void *il2cpp_domain_get(void); void *il2cpp_thread_attach(void*);
void **il2cpp_domain_get_assemblies(void*,size_t*); void *il2cpp_assembly_get_image(void*);
size_t il2cpp_image_get_class_count(void*); void *il2cpp_image_get_class(void*,size_t);
const char *il2cpp_class_get_name(void*); const char *il2cpp_class_get_namespace(void*);
void *il2cpp_class_from_name(void*,const char*,const char*);
void *il2cpp_class_get_field_from_name(void*,const char*);
size_t il2cpp_field_get_offset(void*); void il2cpp_field_static_get_value(void*,void*);
void *il2cpp_class_get_method_from_name(void*,const char*,int);
void *il2cpp_class_get_property_from_name(void*,const char*);
void *il2cpp_property_get_get_method(void*); void *il2cpp_class_get_type(void*);
void *il2cpp_type_get_object(void*); void *il2cpp_runtime_invoke(void*,void*,void**,void**);
void *il2cpp_object_get_class(void*); void *il2cpp_string_new(const char*);
}
void FFLoadConfig(void); void FFSaveConfig(void); void FFPullSharedConfig(void); void FFLog(NSString*,...);
bool FFResolveIL2CPP(void); void *FFFindClass(const char*,const char*);
void *FFFindClassByFields(const std::vector<std::string>&);
void *FFFieldOffset(void*,const std::vector<std::string>&); void *FFObjectClass(void*);
void *FFInvoke(void*,void*,void**); void *FFString(const char*);
int32_t FFArrayLength(void*); void *FFArrayAt(void*,int);
void *FFReadPtr(void*,size_t); float FFReadFloat(void*,size_t); int32_t FFReadInt(void*,size_t);
FFVec3 FFReadVec3(void*,size_t); void FFWritePtr(void*,size_t,void*); void FFWriteFloat(void*,size_t,float);
void *FFGetTransform(void*); FFVec3 FFGetPosition(void*); float FFGetHealth(void*); int FFGetTeam(void*);
void *FFGetMainCamera(void); bool FFWorldToScreen(FFVec3,CGPoint*); bool FFIsVisible(FFVec3,FFVec3);
void FFResolveGame(void); void FFCollect(void); void FFAimTick(void); void FFSendDrag(CGPoint,CGPoint,int);
void FFStartOverlay(void); void FFRefreshOverlay(void); void FFStartMetalOverlay(void);
bool FFAttachTask(pid_t); size_t FFMachRead(void*,void*,size_t); size_t FFMachWrite(void*,const void*,size_t);
void *FFScanPattern(void*,size_t,const uint8_t*,const char*); void *FFFindPointerChain(void*,const std::vector<size_t>&);
void *FFGrabScreenshotIOSurface(void);
void FFDisableTLSPinning(void); void *FFHookFunction(void*,void*,void**);
void FFInstallNoRecoilHook(void); void FFInstallRapidFireHook(void);
void FFInstallSpeedHackHook(void); void FFInstallGodModeHook(void);
