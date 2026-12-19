#pragma once
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <Metal/Metal.h>
#include <vector>
#include <string>
#include <mutex>
#include <cmath>
#include <cstring>
#include <cfloat>
#include <cstdint>

typedef struct { float x, y, z; } FFVec3;

struct FFMat4 {
    float m[4][4];
};

struct FFEntity {
    void *obj = nullptr;
    FFVec3 world{};
    FFVec3 headWorld{};
    FFVec3 pos{};
    FFVec3 head{};
    CGRect box = CGRectZero;
    float health = 0;
    float distance = 0;
    int team = -1;
    bool visible = false;
    bool valid = false;
    bool local = false;
};

struct FFCfg {
    bool esp = true, aimbot = false, box = true, skeleton = false;
    bool healthBar = true, names = true, distance = true, metal = false;
    double fov = 240, smooth = 0.35, maxDistance = 300;
    std::string bone = "Head";
    
    bool noRecoil = false;
    bool rapidFire = false;
    float fireRate = 1.0f;
    bool speedHack = false;
    float speedMultiplier = 1.0f;
    bool godMode = false;
    float aimFov = 150.0f;

    struct Offsets {
        std::string transform = "transform";
        std::vector<std::string> healthFields = {"health", "hp", "Hp"};
        std::vector<std::string> teamFields = {"team", "Team", "teamId"};
        std::vector<std::string> playerFields = {"Player", "PlayerNetwork", "Enemy"};
        std::vector<std::string> localFields = {"localPlayer", "LocalPlayer", "myPlayer"};
    } off;
};

extern FFCfg gCfg;
extern bool gReady;
extern void *gCamera;
extern void *gPlayerClass;
extern void *gCameraClass;
extern std::vector<FFEntity> gEntities;
extern std::mutex gEntMutex;

extern void *gEntityList;
extern FFMat4 gVP;
extern bool gVPValid;
extern void *gGetVP;

extern "C" {
void        *il2cpp_domain_get(void);
void        *il2cpp_thread_attach(void *);
void       **il2cpp_domain_get_assemblies(void *, size_t *);
void        *il2cpp_assembly_get_image(void *);
size_t       il2cpp_image_get_class_count(void *);
void        *il2cpp_image_get_class(void *, size_t);
const char  *il2cpp_class_get_name(void *);
const char  *il2cpp_class_get_namespace(void *);
void        *il2cpp_class_from_name(void *, const char *, const char *);
void        *il2cpp_class_get_field_from_name(void *, const char *);
size_t       il2cpp_field_get_offset(void *);
void         il2cpp_field_static_get_value(void *, void *);
void        *il2cpp_class_get_method_from_name(void *, const char *, int);
void        *il2cpp_class_get_property_from_name(void *, const char *);
void        *il2cpp_property_get_get_method(void *);
void        *il2cpp_class_get_type(void *);
void        *il2cpp_type_get_object(void *);
void        *il2cpp_runtime_invoke(void *, void *, void **, void **);
void        *il2cpp_object_get_class(void *);
void        *il2cpp_string_new(const char *);
}

void  FFLoadConfig(void);
void  FFSaveConfig(void);
void  FFPullSharedConfig(void);
void  FFLog(NSString *fmt, ...);

bool  FFResolveIL2CPP(void);
void *FFFindClass(const char *ns, const char *name);
void *FFFindClassByFields(const std::vector<std::string> &fields);
void *FFFieldOffset(void *klass, const std::vector<std::string> &names);
void *FFObjectClass(void *obj);
void *FFInvoke(void *m, void *obj, void **p);
void *FFString(const char *s);
int32_t FFArrayLength(void *arr);
void *FFArrayAt(void *arr, int i);

void  FFResolveGame(void);
bool  FFWorldToScreen(FFVec3 w, CGPoint *out);
void  FFCollect(void);
void  FFAimTick(void);
void  FFSendDrag(CGPoint from, CGPoint to, int steps);

void  FFStartOverlay(void);
void  FFStartMetalOverlay(void);
void  FFRefreshOverlay(void);
