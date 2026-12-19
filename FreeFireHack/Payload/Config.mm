#import "Hook.h"

FFCfg gCfg;
bool gReady = false;
void *gCamera = nullptr;
void *gEntityList = nullptr;
FFMat4 gVP{};
bool gVPValid = false;
void *gGetVP = nullptr;
std::vector<FFEntity> gEntities;
std::mutex gEntMutex;

static NSString *CfgPath(void) {
    return [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject
            stringByAppendingPathComponent:@"ffhack.json"];
}

void FFLog(NSString *fmt, ...) {
    va_list a; va_start(a, fmt);
    NSString *s = [[NSString alloc] initWithFormat:fmt arguments:a];
    va_end(a);
    NSLog(@"[FFHACK] %@", s);
}

static std::vector<std::string> Vec(NSDictionary *d, NSString *k, NSArray *def) {
    std::vector<std::string> v;
    for (id o in (d[k] ?: def)) v.push_back([o UTF8String]);
    return v;
}

static NSArray *Arr(const std::vector<std::string> &v) {
    NSMutableArray *a = [NSMutableArray array];
    for (auto &s : v) [a addObject:[NSString stringWithUTF8String:s.c_str()]];
    return a;
}

void FFLoadConfig(void) {
    NSDictionary *d = [NSJSONSerialization JSONObjectWithData:
                       ([NSData dataWithContentsOfFile:CfgPath()] ?: [NSData data])
                       options:0 error:nil];
    if (![d isKindOfClass:NSDictionary.class]) d = @{};
    
    gCfg.esp = d[@"esp"] ? [d[@"esp"] boolValue] : true;
    gCfg.aimbot = d[@"aimbot"] ? [d[@"aimbot"] boolValue] : false;
    gCfg.box = d[@"box"] ? [d[@"box"] boolValue] : true;
    gCfg.skeleton = d[@"skeleton"] ? [d[@"skeleton"] boolValue] : false;
    gCfg.healthBar = d[@"healthBar"] ? [d[@"healthBar"] boolValue] : true;
    gCfg.names = d[@"names"] ? [d[@"names"] boolValue] : true;
    gCfg.distance = d[@"distance"] ? [d[@"distance"] boolValue] : true;
    gCfg.metal = d[@"metal"] ? [d[@"metal"] boolValue] : false;
    gCfg.fov = d[@"fov"] ? [d[@"fov"] doubleValue] : 240;
    gCfg.smooth = d[@"smooth"] ? [d[@"smooth"] doubleValue] : 0.35;
    gCfg.maxDistance = d[@"maxDistance"] ? [d[@"maxDistance"] doubleValue] : 300;
    gCfg.bone = d[@"bone"] ? [d[@"bone"] UTF8String] : "Head";
    
    gCfg.noRecoil = d[@"noRecoil"] ? [d[@"noRecoil"] boolValue] : false;
    gCfg.rapidFire = d[@"rapidFire"] ? [d[@"rapidFire"] boolValue] : false;
    gCfg.fireRate = d[@"fireRate"] ? [d[@"fireRate"] floatValue] : 1.0f;
    gCfg.speedHack = d[@"speedHack"] ? [d[@"speedHack"] boolValue] : false;
    gCfg.speedMultiplier = d[@"speedMultiplier"] ? [d[@"speedMultiplier"] floatValue] : 1.0f;
    gCfg.godMode = d[@"godMode"] ? [d[@"godMode"] boolValue] : false;
    gCfg.aimFov = d[@"aimFov"] ? [d[@"aimFov"] floatValue] : 150.0f;

    NSDictionary *offDict = d[@"off"];
    if ([offDict isKindOfClass:NSDictionary.class]) {
        gCfg.off.transform = offDict[@"transform"] ? [offDict[@"transform"] UTF8String] : "transform";
        gCfg.off.healthFields = Vec(offDict, @"healthFields", @[@"health", @"hp", @"Hp"]);
        gCfg.off.teamFields = Vec(offDict, @"teamFields", @[@"team", @"Team", @"teamId"]);
        gCfg.off.playerFields = Vec(offDict, @"playerFields", @[@"Player", @"PlayerNetwork", @"Enemy"]);
        gCfg.off.localFields = Vec(offDict, @"localFields", @[@"localPlayer", @"LocalPlayer", @"myPlayer"]);
    } else {
        gCfg.off.healthFields = Vec(d, @"healthFields", @[@"health", @"hp", @"Hp"]);
        gCfg.off.teamFields = Vec(d, @"teamFields", @[@"team", @"Team", @"teamId"]);
        gCfg.off.playerFields = Vec(d, @"playerClasses", @[@"Player", @"PlayerNetwork", @"Enemy"]);
        gCfg.off.localFields = Vec(d, @"localFields", @[@"localPlayer", @"LocalPlayer", @"myPlayer"]);
    }
    FFLog(@"config loaded");
}

static NSString *const kSharedPrefix = @"FFHACKCFG:";

void FFPullSharedConfig(void) {
    NSString *s = UIPasteboard.generalPasteboard.string;
    if (![s isKindOfClass:NSString.class] || ![s hasPrefix:kSharedPrefix]) return;
    NSString *json = [s substringFromIndex:kSharedPrefix.length];
    NSData *d = [json dataUsingEncoding:NSUTF8StringEncoding];
    NSDictionary *obj = [NSJSONSerialization JSONObjectWithData:d options:0 error:nil];
    if (![obj isKindOfClass:NSDictionary.class]) return;
    [d writeToFile:CfgPath() atomically:YES];
    FFLoadConfig();
    FFLog(@"config received from companion app");
}

void FFSaveConfig(void) {
    NSDictionary *d = @{
        @"esp": @(gCfg.esp), @"aimbot": @(gCfg.aimbot), @"box": @(gCfg.box),
        @"skeleton": @(gCfg.skeleton), @"healthBar": @(gCfg.healthBar),
        @"names": @(gCfg.names), @"distance": @(gCfg.distance),
        @"metal": @(gCfg.metal),
        @"fov": @(gCfg.fov), @"smooth": @(gCfg.smooth), @"maxDistance": @(gCfg.maxDistance),
        @"bone": [NSString stringWithUTF8String:gCfg.bone.c_str()],
        @"noRecoil": @(gCfg.noRecoil), @"rapidFire": @(gCfg.rapidFire),
        @"fireRate": @(gCfg.fireRate), @"speedHack": @(gCfg.speedHack),
        @"speedMultiplier": @(gCfg.speedMultiplier), @"godMode": @(gCfg.godMode),
        @"aimFov": @(gCfg.aimFov),
        @"off": @{
            @"transform": [NSString stringWithUTF8String:gCfg.off.transform.c_str()],
            @"healthFields": Arr(gCfg.off.healthFields),
            @"teamFields": Arr(gCfg.off.teamFields),
            @"playerFields": Arr(gCfg.off.playerFields),
            @"localFields": Arr(gCfg.off.localFields)
        }
    };
    NSData *out = [NSJSONSerialization dataWithJSONObject:d options:NSJSONWritingPrettyPrinted error:nil];
    [out writeToFile:CfgPath() atomically:YES];
}
