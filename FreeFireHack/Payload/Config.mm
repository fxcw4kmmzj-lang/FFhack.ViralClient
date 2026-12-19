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
static double Dbl(NSDictionary*d, NSString*k, double def){ return d[k]?[d[k] doubleValue]:def; }
static bool B(NSDictionary*d, NSString*k, bool def){ return d[k]?[d[k] boolValue]:def; }
void FFLoadConfig(void){
    NSDictionary *d=[NSJSONSerialization JSONObjectWithData:([NSData dataWithContentsOfFile:CfgPath()]?:[NSData data]) options:0 error:nil];
    if(![d isKindOfClass:NSDictionary.class]) d=@{};
    // Combat
    gCfg.aimbot=B(d,@"aimbot",false); gCfg.autoFire=B(d,@"autoFire",false); gCfg.targetHead=B(d,@"targetHead",true);
    gCfg.aimFov=Dbl(d,@"aimFov",120); gCfg.smooth=Dbl(d,@"smooth",0.35);
    gCfg.noRecoil=B(d,@"noRecoil",true); gCfg.noSpread=B(d,@"noSpread",false); gCfg.recoilReduction=Dbl(d,@"recoilReduction",100);
    gCfg.rapidFire=B(d,@"rapidFire",false); gCfg.fireRate=Dbl(d,@"fireRate",5);
    gCfg.magicBullet=B(d,@"magicBullet",false); gCfg.throughWalls=B(d,@"throughWalls",false);
    // Visuals
    gCfg.esp=B(d,@"esp",true); gCfg.box=B(d,@"box",true); gCfg.skeleton=B(d,@"skeleton",false);
    gCfg.healthBar=B(d,@"healthBar",true); gCfg.names=B(d,@"names",true); gCfg.distance=B(d,@"distance",true);
    gCfg.visCheck=B(d,@"visCheck",false); gCfg.chams=B(d,@"chams",false); gCfg.xray=B(d,@"xray",false);
    gCfg.radar=B(d,@"radar",false); gCfg.radarRange=Dbl(d,@"radarRange",200);
    gCfg.fov=Dbl(d,@"fov",240); gCfg.maxDistance=Dbl(d,@"maxDistance",300);
    gCfg.bone=d[@"bone"]?[d[@"bone"] UTF8String]:"Head";
    gCfg.enemyColor=d[@"enemyColor"]?[d[@"enemyColor"] UTF8String]:"#FF0000";
    // Movement
    gCfg.speedHack=B(d,@"speedHack",false); gCfg.speedMultiplier=Dbl(d,@"speedMultiplier",2.0);
    gCfg.teleport=B(d,@"teleport",false); gCfg.flyHack=B(d,@"flyHack",false); gCfg.flyHeight=Dbl(d,@"flyHeight",10);
    gCfg.godMode=B(d,@"godMode",false); gCfg.infiniteAmmo=B(d,@"infiniteAmmo",false);
    // Config
    gCfg.off.klass=Num(d,@"offKlass",0x10); gCfg.off.transform=Num(d,@"offTransform",0x20);
    gCfg.off.listItems=Num(d,@"offListItems",0x20); gCfg.off.listCount=Num(d,@"offListCount",0x18);
    gCfg.off.entityList=Num(d,@"offEntityList",0x0);
    gCfg.playerClasses=Vec(d,@"playerClasses",@[@"Player",@"Avatar",@"PlayerEntity",@"PlayerNetwork"]);
    gCfg.healthFields=Vec(d,@"healthFields",@[@"health",@"hp",@"m_Health",@"Health"]);
    gCfg.teamFields=Vec(d,@"teamFields",@[@"team",@"Team",@"m_Team"]);
    gCfg.localFields=Vec(d,@"localFields",@[@"isLocal",@"IsLocal",@"isLocalPlayer",@"IsMainPlayer"]);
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
    NSMutableDictionary *d=[@{
        @"aimbot":@(gCfg.aimbot),@"autoFire":@(gCfg.autoFire),@"targetHead":@(gCfg.targetHead),
        @"aimFov":@(gCfg.aimFov),@"smooth":@(gCfg.smooth),
        @"noRecoil":@(gCfg.noRecoil),@"noSpread":@(gCfg.noSpread),@"recoilReduction":@(gCfg.recoilReduction),
        @"rapidFire":@(gCfg.rapidFire),@"fireRate":@(gCfg.fireRate),
        @"magicBullet":@(gCfg.magicBullet),@"throughWalls":@(gCfg.throughWalls),
        @"esp":@(gCfg.esp),@"box":@(gCfg.box),@"skeleton":@(gCfg.skeleton),
        @"healthBar":@(gCfg.healthBar),@"names":@(gCfg.names),@"distance":@(gCfg.distance),
        @"visCheck":@(gCfg.visCheck),@"chams":@(gCfg.chams),@"xray":@(gCfg.xray),
        @"radar":@(gCfg.radar),@"radarRange":@(gCfg.radarRange),
        @"fov":@(gCfg.fov),@"maxDistance":@(gCfg.maxDistance),
        @"bone":[NSString stringWithUTF8String:gCfg.bone.c_str()],
        @"enemyColor":[NSString stringWithUTF8String:gCfg.enemyColor.c_str()],
        @"speedHack":@(gCfg.speedHack),@"speedMultiplier":@(gCfg.speedMultiplier),
        @"teleport":@(gCfg.teleport),@"flyHack":@(gCfg.flyHack),@"flyHeight":@(gCfg.flyHeight),
        @"godMode":@(gCfg.godMode),@"infiniteAmmo":@(gCfg.infiniteAmmo),
        @"offKlass":@(gCfg.off.klass),@"offTransform":@(gCfg.off.transform),
        @"offListItems":@(gCfg.off.listItems),@"offListCount":@(gCfg.off.listCount),@"offEntityList":@(gCfg.off.entityList),
        @"playerClasses":Arr(gCfg.playerClasses),@"healthFields":Arr(gCfg.healthFields),
        @"teamFields":Arr(gCfg.teamFields),@"localFields":Arr(gCfg.localFields)
    } mutableCopy];
    NSData *out=[NSJSONSerialization dataWithJSONObject:d options:NSJSONWritingPrettyPrinted error:nil];
    [out writeToFile:CfgPath() atomically:YES];
}
