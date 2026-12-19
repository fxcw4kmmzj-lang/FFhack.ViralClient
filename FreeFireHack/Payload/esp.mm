#import "Hook.h"

void *gGetPos = nullptr, *gGetMain = nullptr, *gGetHealth = nullptr, *gGetTeam = nullptr;

void FFResolveGame(void) {
    if (gPlayerClass) return;
    for (auto &cn : gCfg.playerClasses) {
        void *k = FFFindClass(nullptr, cn.c_str());
        if (k) { gPlayerClass = k; break; }
    }
    if (!gPlayerClass) { FFLog(@"no player class found"); return; }

    gCameraClass = FFFindClass("UnityEngine", "Camera");
    void *gComponentClass = FFFindClass("UnityEngine", "Component");
    
    if (gComponentClass) gGetPos = il2cpp_class_get_method_from_name(gComponentClass, "get_transform", 0);
    if (gCameraClass) {
        void *prop = il2cpp_class_get_property_from_name(gCameraClass, "main");
        if (prop) gGetMain = il2cpp_property_get_get_method(prop);
    }
    FFLog(@"resolve game: player=%p cam=%p", gPlayerClass, gCameraClass);
}

static FFMat4 mul4(FFMat4 a, FFMat4 b) {
    FFMat4 r{};
    for (int c = 0; c < 4; c++) {
        for (int rw = 0; rw < 4; rw++) {
            float s = 0;
            for (int k = 0; k < 4; k++) s += a.m[rw][k] * b.m[k][c];
            r.m[rw][c] = s;
        }
    }
    return r;
}

static FFVec3 TransformPoint(FFMat4 m, FFVec3 v) {
    float cx = m.m[0][0]*v.x + m.m[0][1]*v.y + m.m[0][2]*v.z + m.m[0][3];
    float cy = m.m[1][0]*v.x + m.m[1][1]*v.y + m.m[1][2]*v.z + m.m[1][3];
    float cz = m.m[2][0]*v.x + m.m[2][1]*v.y + m.m[2][2]*v.z + m.m[2][3];
    float cw = m.m[3][0]*v.x + m.m[3][1]*v.y + m.m[3][2]*v.z + m.m[3][3];
    if (cw < 0.01f) return {0,0,0};
    return {cx/cw, cy/cw, cz/cw};
}

bool FFWorldToScreen(FFVec3 w, CGPoint *out) {
    if (!gVPValid) return false;
    FFVec3 s = TransformPoint(gVP, w);
    if (s.z <= 0.01f) return false;
    CGFloat scale = UIScreen.mainScreen.scale;
    CGFloat h = UIScreen.mainScreen.bounds.size.height;
    out->x = (s.x + 1.0f) / 2.0f * UIScreen.mainScreen.bounds.size.width / scale;
    out->y = h - ((s.y + 1.0f) / 2.0f * h / scale);
    return true;
}
