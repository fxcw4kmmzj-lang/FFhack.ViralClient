#import "Hook.h"

FFCfg gCfg;
bool gReady = false;
void *gCamera = nullptr;
void *gCameraClass = nullptr;
void *gPlayerClass = nullptr;
std::vector<FFEntity> gEntities;
std::mutex gEntMutex;

void FFResolveGame(void) {
    if (!gPlayerClass) {
        gPlayerClass = FFFindClass(nullptr, "Player");
        if (!gPlayerClass) gPlayerClass = FFFindClass(nullptr, "PlayerNetwork");
        if (!gPlayerClass) gPlayerClass = FFFindClass(nullptr, "Enemy");
    }
    if (!gCameraClass) {
        gCameraClass = FFFindClass(nullptr, "Camera");
    }
}

void FFCollect(void) {
    // Stub implementation to resolve linker error
    // Actual entity collection logic would go here
}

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
    gCfg.fov = d[@"fov"] ? [d[@"fov"] doubleValue] : 240;
    gCfg.smooth = d[@"smooth"] ? [d[@"smooth"] doubleValue] : 0.35;
    gCfg.maxDistance = d[@"maxDistance"] ? [d[@"maxDistance"] doubleValue] : 300;
    gCfg.bone = d[@"bone"] ? [d[@"bone"] UTF8String] : "Head";
    gCfg.playerClasses = Vec(d, @"playerClasses", @[@"Player", @"PlayerNetwork", @"Enemy"]);
    gCfg.healthFields  = Vec(d, @"healthFields",  @[@"health", @"hp", @"Hp"]);
    gCfg.teamFields    = Vec(d, @"teamFields",    @[@"team", @"Team", @"teamId"]);
    gCfg.localFields   = Vec(d, @"localFields",   @[@"localPlayer", @"LocalPlayer", @"myPlayer"]);
    FFLog(@"config loaded");
}

// Companion app -> game bridge. The two apps are sandboxed apart, so the
// companion copies its ffhack.json into the shared pasteboard; the dylib
// picks it up at launch and saves it into Free Fire's own Documents.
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
        @"fov": @(gCfg.fov), @"smooth": @(gCfg.smooth), @"maxDistance": @(gCfg.maxDistance),
        @"bone": [NSString stringWithUTF8String:gCfg.bone.c_str()],
        @"playerClasses": Arr(gCfg.playerClasses), @"healthFields": Arr(gCfg.healthFields),
        @"teamFields": Arr(gCfg.teamFields), @"localFields": Arr(gCfg.localFields)
    };
    NSData *out = [NSJSONSerialization dataWithJSONObject:d options:NSJSONWritingPrettyPrinted error:nil];
    [out writeToFile:CfgPath() atomically:YES];
}
