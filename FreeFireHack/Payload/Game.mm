#import "Hook.h"
#include <cmath>

static void *gPlayerClass = nullptr, *gCameraClass = nullptr;
static void *gComponentClass = nullptr, *gTransformClass = nullptr, *gObjectClass = nullptr;
static void *mGetTransform = nullptr, *mGetPosition = nullptr;
static void *mTransformFind = nullptr, *mWorldToScreen = nullptr, *mFindByType = nullptr;
static void *mGetMain = nullptr, *gLocalPlayer = nullptr;
static ptrdiff_t oHealth = -1, oTeam = -1, oLocalFlag = -1;

static inline void *GetPtr(void *obj, ptrdiff_t off) {
    return (off >= 0 && obj) ? *(void **)((char *)obj + off) : nullptr;
}
static inline float GetF32(void *obj, ptrdiff_t off) {
    return (off >= 0 && obj) ? *(float *)((char *)obj + off) : 0.f;
}

void FFResolveGame(void) {
    if (gPlayerClass) return;
    void *core = nullptr;
    size_t n = 0;
    void **asms = il2cpp_domain_get_assemblies(il2cpp_domain_get(), &n);

    for (const char *cn : gCfg.playerClasses) {
        void *k = FFFindClass(nullptr, cn);
        if (k) { gPlayerClass = k; FFLog(@"player class: %s", cn); break; }
    }
    if (!gPlayerClass) { FFLog(@"no player class found"); return; }

    gCameraClass    = FFFindClass("UnityEngine", "Camera");
    gComponentClass = FFFindClass("UnityEngine", "Component");
    gTransformClass = FFFindClass("UnityEngine", "Transform");
    gObjectClass    = FFFindClass("UnityEngine", "Object");
    (void)core; (void)asms;

    if (gComponentClass) mGetTransform = il2cpp_class_get_method_from_name(gComponentClass, "get_transform", 0);
    if (gTransformClass) {
        mGetPosition = il2cpp_class_get_method_from_name(gTransformClass, "get_position", 0);
        mTransformFind = il2cpp_class_get_method_from_name(gTransformClass, "Find", 1);
    }
    if (gCameraClass) {
        void *prop = il2cpp_class_get_property_from_name(gCameraClass, "main");
        if (prop) mGetMain = il2cpp_property_get_get_method(prop);
        mWorldToScreen = il2cpp_class_get_method_from_name(gCameraClass, "WorldToScreenPoint", 1);
    }
    if (gObjectClass) mFindByType = il2cpp_class_get_method_from_name(gObjectClass, "FindObjectsOfType", 1);

    oHealth = (ptrdiff_t)FFFieldOffset(gPlayerClass, gCfg.healthFields);
    oTeam   = (ptrdiff_t)FFFieldOffset(gPlayerClass, gCfg.teamFields);
    oLocalFlag = (ptrdiff_t)FFFieldOffset(gPlayerClass, gCfg.localFields);

    FFLog(@"offsets health=%td team=%td local=%td w2s=%d",
          oHealth, oTeam, oLocalFlag, mWorldToScreen != nullptr);
}

static void RefreshCamera(void) {
    if (!mGetMain) return;
    gCamera = FFInvoke(mGetMain, nullptr, nullptr);
}

static FFVec3 TransformPos(void *obj) {
    FFVec3 r{};
    void *tr = FFInvoke(mGetTransform, obj, nullptr);
    if (!tr || !mGetPosition) return r;
    void *boxed = FFInvoke(mGetPosition, tr, nullptr);
    if (boxed) memcpy(&r, (char *)boxed + 0x10, sizeof(FFVec3));
    return r;
}

static FFVec3 BonePos(void *obj) {
    FFVec3 r{};
    void *tr = FFInvoke(mGetTransform, obj, nullptr);
    if (!tr || !mTransformFind) return r;
    void *str = FFString(gCfg.bone.c_str());
    void *p[1] = { str };
    void *child = FFInvoke(mTransformFind, tr, p);
    if (!child || !mGetPosition) return r;
    void *boxed = FFInvoke(mGetPosition, child, nullptr);
    if (boxed) memcpy(&r, (char *)boxed + 0x10, sizeof(FFVec3));
    return r;
}

bool FFWorldToScreen(FFVec3 w, CGPoint *out) {
    if (!gCamera || !mWorldToScreen) return false;
    FFVec3 copy = w;
    void *p[1] = { &copy };
    void *boxed = FFInvoke(mWorldToScreen, gCamera, p);
    if (!boxed) return false;
    FFVec3 s{};
    memcpy(&s, (char *)boxed + 0x10, sizeof(FFVec3));
    if (s.z <= 0.01f) return false;
    CGFloat scale = UIScreen.mainScreen.scale;
    CGFloat h = UIScreen.mainScreen.bounds.size.height;
    out->x = s.x / scale;
    out->y = h - (s.y / scale);
    return true;
}

static void FindLocal(void) {
    if (gLocalPlayer) return;
    for (auto &f : gCfg.localFields) {
        void *field = il2cpp_class_get_field_from_name(gPlayerClass, f.c_str());
        if (!field) continue;
        void *val = nullptr;
        il2cpp_field_static_get_value(field, &val);
        if (val) { gLocalPlayer = val; FFLog(@"local player via %s", f.c_str()); return; }
    }
}

void FFCollect(void) {
    if (!gReady || !gPlayerClass || !mFindByType) return;
    RefreshCamera();
    FindLocal();

    void *type = il2cpp_type_get_object(il2cpp_class_get_type(gPlayerClass));
    if (!type) return;
    void *p[1] = { type };
    void *arr = FFInvoke(mFindByType, nullptr, p);
    int32_t count = FFArrayLength(arr);
    if (count <= 0) return;

    int myTeam = -1;
    if (gLocalPlayer && oTeam >= 0)
        myTeam = *(int *)((char *)gLocalPlayer + oTeam);

    std::vector<FFEntity> fresh;
    fresh.reserve(64);
    CGPoint me = { UIScreen.mainScreen.bounds.size.width / 2,
                   UIScreen.mainScreen.bounds.size.height / 2 };

    for (int32_t i = 0; i < count && fresh.size() < 64; i++) {
        void *obj = FFArrayAt(arr, i);
        if (!obj || obj == gLocalPlayer) continue;
        if (oLocalFlag >= 0 && *(bool *)((char *)obj + oLocalFlag)) continue;

        float hp = oHealth >= 0 ? GetF32(obj, oHealth) : 100.f;
        if (oHealth >= 0 && hp <= 0.5f) continue;
        if (oTeam >= 0 && myTeam >= 0 && *(int *)((char *)obj + oTeam) == myTeam) continue;

        FFEntity e;
        e.obj = obj;
        e.world = TransformPos(obj);
        if (e.world.x == 0 && e.world.y == 0 && e.world.z == 0) continue;
        if (gLocalPlayer) {
            FFVec3 lw = TransformPos(gLocalPlayer);
            e.distance = sqrtf(powf(lw.x - e.world.x, 2) +
                               powf(lw.y - e.world.y, 2) +
                               powf(lw.z - e.world.z, 2));
        }
        if (e.distance > gCfg.maxDistance) continue;
        e.health = hp;
        e.team = oTeam >= 0 ? *(int *)((char *)obj + oTeam) : -1;

        CGPoint feet, head;
        bool okFeet = FFWorldToScreen(e.world, &feet);
        e.headWorld = BonePos(obj);
        bool okHead = FFWorldToScreen(e.headWorld, &head);
        if (!okFeet || !okHead) continue;

        CGFloat hgt = feet.y - head.y;
        if (hgt < 6 || hgt > 900) continue;
        CGFloat wid = hgt * 0.55;
        e.box = CGRectMake(head.x - wid / 2, head.y, wid, hgt);
        e.head = head;
        e.visible = true;
        (void)me;
        fresh.push_back(e);
    }

    std::lock_guard<std::mutex> lk(gEntMutex);
    gEntities = std::move(fresh);
}
