#import "Hook.h"

FFCfg gCfg;
bool gReady = false;
void *gCamera = nullptr;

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

void FFLoadConfig(void) {
    NSDictionary *d = [NSJSONSerialization JSONObjectWithData:
                       [NSData dataWithContentsOfFile:CfgPath()] ?: [NSData data] options:0 error:nil];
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
    gCfg.maxDistance = d[@"maxDistance"] ?
