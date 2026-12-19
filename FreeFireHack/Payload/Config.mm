#import "Hook.h"
FFCfg gCfg; bool gReady=false;
void *gCamera=nullptr,*gCameraClass=nullptr,*gPlayerClass=nullptr,*gEntityList=nullptr,*gLocalPlayer=nullptr;
FFMat4 gVP{}; bool gVPValid=false;
std::vector<FFEntity> gEntities; std::mutex gEntMutex;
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
