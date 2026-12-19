#pragma once
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#include <vector>
#include <string>

typedef struct { float x, y, z; } FFVec3;

struct FFEntity {
    void *obj = nullptr;
    FFVec3 pos{};
    FFVec3 head{};
    float health = 0;
    float distance = 0;
    int team = -1;
    bool valid = false;
};

struct FFCfg {
    bool esp = true, aimbot = false, box = true, skeleton = false;
    bool healthBar = true, names = true, distance = true;
    double fov = 240, smooth = 0.35, maxDistance = 300;
    std::string bone = "Head";
    std::vector<std::string> playerClasses, healthFields, teamFields, localFields;
};

extern FFCfg gCfg;
extern bool gReady;
extern void *gCamera;

void FFLoadConfig(void);
void FFSaveConfig(void);
void FFLog(NSString *fmt, ...);
