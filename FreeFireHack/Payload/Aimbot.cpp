#include <cmath>
#include <cstdint>

// Pure C++ math helpers for Aimbot
float CalcDistance2D(float x1, float y1, float x2, float y2) {
    return sqrtf((x2 - x1) * (x2 - x1) + (y2 - y1) * (y2 - y1));
}

float CalcDistance3D(float x1, float y1, float z1, float x2, float y2, float z2) {
    return sqrtf((x2 - x1) * (x2 - x1) + (y2 - y1) * (y2 - y1) + (z2 - z1) * (z2 - z1));
}

void NormalizeAngle(float& pitch, float& yaw) {
    while (pitch > 180.0f) pitch -= 360.0f;
    while (pitch < -180.0f) pitch += 360.0f;
    while (yaw > 180.0f) yaw -= 360.0f;
    while (yaw < -180.0f) yaw += 360.0f;
}

float SmoothAim(float current, float target, float smoothness) {
    float delta = target - current;
    return current + (delta / smoothness);
}
