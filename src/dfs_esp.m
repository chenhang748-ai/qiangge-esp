// 强哥 · 三角洲行动 骨骼透视 —— UE4 实体读取 + 世界坐标转屏幕

#import "dfs_esp.h"
#import "dfs_offsets.h"
#import "dfs_config.h"
#include <math.h>
#include <string.h>

static DFSProcRef gTarget;
static BOOL gHasTarget;
static uint64_t gGameImageBase;
static float gViewW = 440.0f;
static float gViewH = 956.0f;
static DFSCamera gCamera;
static BOOL gHasCamera;
static DFSEntity gEntities[DFS_MAX_PLAYERS];
static int gEntityCount;

// 骨骼槽位 -> 游戏骨架索引（顺序与 dfs_config.h 一致）
static const int gBoneIndex[DFS_MAX_BONES] = {
    DFS_BONE_HEAD, DFS_BONE_NECK, DFS_BONE_SPINE, DFS_BONE_PELVIS,
    DFS_BONE_LSHOULDER, DFS_BONE_LELBOW, DFS_BONE_LHAND,
    DFS_BONE_RSHOULDER, DFS_BONE_RELBOW, DFS_BONE_RHAND,
    DFS_BONE_LTHIGH, DFS_BONE_LKNEE, DFS_BONE_LFOOT,
    DFS_BONE_RTHIGH, DFS_BONE_RKNEE, DFS_BONE_RFOOT,
};

typedef struct {
    float qx, qy, qz, qw;
    float tx, ty, tz;
    float sx, sy, sz;
} DFSTransform;

typedef struct {
    uint64_t data;
    uint32_t count;
    uint32_t max;
} DFSTArray;

// ---------------------------------------------------------------------------
// 读工具：全部走 DFSKReadUser（内部为 pmap 翻译 + krw_kreadbuf）
// ---------------------------------------------------------------------------

static BOOL dfs_rd(uint64_t va, void *out, size_t len)
{
    if (!gHasTarget) return NO;
    return DFSKReadUser(&gTarget, va, out, len) == (int)len;
}

static BOOL dfs_rd64(uint64_t va, uint64_t *out)
{
    return dfs_rd(va, out, sizeof(*out));
}

static BOOL dfs_rd32(uint64_t va, uint32_t *out)
{
    return dfs_rd(va, out, sizeof(*out));
}

static BOOL dfs_rdF32(uint64_t va, float *out)
{
    return dfs_rd(va, out, sizeof(*out));
}

static BOOL dfs_rdTArray(uint64_t va, DFSTArray *arr)
{
    uint8_t b[16];
    if (!dfs_rd(va, b, sizeof(b))) return NO;
    memcpy(&arr->data, b, 8);
    memcpy(&arr->count, b + 8, 4);
    memcpy(&arr->max, b + 12, 4);
    if (!arr->data || arr->count == 0 || arr->count > 65536) return NO;
    return YES;
}

static DFSTransform dfs_parseTransform(const uint8_t b[0x30])
{
    DFSTransform t = {0};
    memcpy(&t.qx, b + 0x00, 4);
    memcpy(&t.qy, b + 0x04, 4);
    memcpy(&t.qz, b + 0x08, 4);
    memcpy(&t.qw, b + 0x0C, 4);
    memcpy(&t.tx, b + 0x10, 4);
    memcpy(&t.ty, b + 0x14, 4);
    memcpy(&t.tz, b + 0x18, 4);
    memcpy(&t.sx, b + 0x20, 4);
    memcpy(&t.sy, b + 0x24, 4);
    memcpy(&t.sz, b + 0x28, 4);
    return t;
}

static BOOL dfs_rdTransform(uint64_t va, DFSTransform *out)
{
    uint8_t b[0x30];
    if (!dfs_rd(va, b, sizeof(b))) return NO;
    *out = dfs_parseTransform(b);
    return YES;
}

static DFSVec3 dfs_quatRotate(float qx, float qy, float qz, float qw, DFSVec3 v)
{
    float tx = 2.0f * (qy * v.z - qz * v.y);
    float ty = 2.0f * (qz * v.x - qx * v.z);
    float tz = 2.0f * (qx * v.y - qy * v.x);
    DFSVec3 r;
    r.x = v.x + qw * tx + (qy * tz - qz * ty);
    r.y = v.y + qw * ty + (qz * tx - qx * tz);
    r.z = v.z + qw * tz + (qx * ty - qy * tx);
    return r;
}

static DFSVec3 dfs_transformPoint(DFSTransform t, DFSVec3 p)
{
    DFSVec3 s = { p.x * t.sx, p.y * t.sy, p.z * t.sz };
    DFSVec3 r = dfs_quatRotate(t.qx, t.qy, t.qz, t.qw, s);
    r.x += t.tx;
    r.y += t.ty;
    r.z += t.tz;
    return r;
}

// ---------------------------------------------------------------------------
// 世界坐标 -> 屏幕坐标（UE4 FRotationMatrix + 水平 FOV）
// ---------------------------------------------------------------------------

static BOOL dfs_worldToScreen(const DFSCamera *cam, DFSVec3 p, float *sx, float *sy)
{
    const float deg = 3.14159265358979323846f / 180.0f;
    float fov = cam->fov;
    if (fov < 1.0f || fov > 179.0f) fov = 90.0f;

    float P = cam->rotation.pitch * deg;
    float Y = cam->rotation.yaw * deg;
    float R = cam->rotation.roll * deg;
    float SP = sinf(P), CP = cosf(P), SY = sinf(Y), CY = cosf(Y);
    float SR = sinf(R), CR = cosf(R);

    // UE FRotationMatrix 的三个轴（行向量）
    float fx = CP * CY, fy = CP * SY, fz = SP;
    float rx = SR * SP * CY - CR * SY;
    float ry = SR * SP * SY + CR * CY;
    float rz = -SR * CP;
    float ux = -(CR * SP * CY + SR * SY);
    float uy = CY * SR - CR * SP * SY;
    float uz = CR * CP;

    float dx = p.x - cam->location.x;
    float dy = p.y - cam->location.y;
    float dz = p.z - cam->location.z;

    float cz = dx * fx + dy * fy + dz * fz;   // 前方
    if (cz <= 1.0f) return NO;

    float cx = dx * rx + dy * ry + dz * rz;   // 右
    float cy = dx * ux + dy * uy + dz * uz;   // 上

    float f = (gViewW * 0.5f) / tanf(fov * 0.5f * deg);
    if (f <= 0.0f) return NO;
    *sx = gViewW * 0.5f + (cx / cz) * f;
    *sy = gViewH * 0.5f - (cy / cz) * f;
    return YES;
}

// ---------------------------------------------------------------------------
// 相机 / 玩家数组 / 名字 / 骨骼
// ---------------------------------------------------------------------------

static uint64_t gLocalPC = 0;
static uint64_t gLocalPawn = 0;

static BOOL dfs_readCamera(DFSCamera *cam)
{
    if (!gGameImageBase) return NO;
    uint64_t world = 0;
    if (!dfs_rd64(gGameImageBase + DFS_GO_GWORLD_FILE_OFFSET, &world) || !world) return NO;
    uint64_t gi = 0;
    if (!dfs_rd64(world + DFS_GO_UWORLD_OWNING_GAME_INSTANCE, &gi) || !gi) return NO;

    // UGameInstance::LocalPlayers  TArray<ULocalPlayer*>
    uint64_t lpData = 0;
    uint32_t lpCount = 0;
    if (!dfs_rd64(gi + DFS_GO_GAMEINSTANCE_LOCAL_PLAYERS, &lpData)) return NO;
    if (!dfs_rd32(gi + DFS_GO_GAMEINSTANCE_LOCAL_PLAYERS + 8, &lpCount)) return NO;
    if (!lpData || !lpCount) return NO;

    uint64_t localPlayer = 0;
    if (!dfs_rd64(lpData, &localPlayer) || !localPlayer) return NO;
    uint64_t pc = 0;
    if (!dfs_rd64(localPlayer + DFS_GO_LOCALPLAYER_PLAYERCONTROLLER, &pc) || !pc) return NO;

    gLocalPC = pc;
    gLocalPawn = 0;
    uint64_t pawn = 0;
    if (dfs_rd64(pc + DFS_GO_PLAYERCONTROLLER_PAWN, &pawn) && pawn) gLocalPawn = pawn;

    uint64_t mgr = 0;
    if (!dfs_rd64(pc + DFS_GO_PLAYERCONTROLLER_CAMERA_MGR, &mgr) || !mgr) return NO;

    // APlayerCameraManager::CameraCache(0x3E0) + 0x10 → FMinimalViewInfo POV
    // DFM 布局：Location +0x00 / Rotation +0x10 / FOV +0x1C
    uint64_t pov = mgr + DFS_GO_CAMERA_POV;
    float loc[3] = {0, 0, 0};
    float rot[3] = {0, 0, 0};
    float fov = 90.0f;
    if (!dfs_rd(pov, loc, sizeof(loc))) return NO;
    if (!dfs_rd(pov + DFS_GO_CAMERA_POV_ROT, rot, sizeof(rot))) return NO;
    if (!dfs_rdF32(pov + DFS_GO_CAMERA_POV_FOV, &fov)) return NO;

    cam->location = (DFSVec3){ loc[0], loc[1], loc[2] };
    cam->rotation = (DFSRot){ rot[0], rot[1], rot[2] };
    cam->fov = fov;
    return YES;
}

static void dfs_readFString(uint64_t va, char *out, size_t outSize)
{
    if (outSize) out[0] = 0;
    uint8_t b[16];
    if (!dfs_rd(va, b, sizeof(b))) return;
    uint64_t data = 0;
    int32_t count = 0;
    memcpy(&data, b, 8);
    memcpy(&count, b + 8, 4);
    if (!data || count <= 0 || count > 64) return;
    uint16_t w[64];
    size_t bytes = (size_t)count * 2;
    if (!dfs_rd(data, w, bytes)) return;
    NSString *s = [[NSString alloc] initWithCharacters:(const unichar *)w
                                                length:(NSUInteger)count];
    const char *utf8 = s.UTF8String;
    if (!utf8) return;
    strncpy(out, utf8, outSize - 1);
    out[outSize - 1] = 0;
}

static void dfs_setBone(DFSEntity *e, const DFSCamera *cam, int slot, DFSVec3 wp)
{
    if (slot < 0 || slot >= DFS_MAX_BONES) return;
    float sx = 0, sy = 0;
    if (!dfs_worldToScreen(cam, wp, &sx, &sy)) return;
    e->boneX[slot] = sx;
    e->boneY[slot] = sy;
    e->boneValid[slot] = 1;
}

// 没有骨骼数据时，按人体比例从脚底位置拼一个 16 点骨架（厘米）
static void dfs_fallbackSkeleton(DFSEntity *e, const DFSCamera *cam, DFSVec3 f)
{
    dfs_setBone(e, cam, 0, (DFSVec3){ f.x,        f.y, f.z + 170 });
    dfs_setBone(e, cam, 1, (DFSVec3){ f.x,        f.y, f.z + 158 });
    dfs_setBone(e, cam, 2, (DFSVec3){ f.x,        f.y, f.z + 132 });
    dfs_setBone(e, cam, 3, (DFSVec3){ f.x,        f.y, f.z + 100 });
    dfs_setBone(e, cam, 4, (DFSVec3){ f.x - 20,   f.y, f.z + 150 });
    dfs_setBone(e, cam, 5, (DFSVec3){ f.x - 32,   f.y, f.z + 120 });
    dfs_setBone(e, cam, 6, (DFSVec3){ f.x - 38,   f.y, f.z + 92 });
    dfs_setBone(e, cam, 7, (DFSVec3){ f.x + 20,   f.y, f.z + 150 });
    dfs_setBone(e, cam, 8, (DFSVec3){ f.x + 32,   f.y, f.z + 120 });
    dfs_setBone(e, cam, 9, (DFSVec3){ f.x + 38,   f.y, f.z + 92 });
    dfs_setBone(e, cam, 10, (DFSVec3){ f.x - 10,  f.y, f.z + 100 });
    dfs_setBone(e, cam, 11, (DFSVec3){ f.x - 12,  f.y, f.z + 52 });
    dfs_setBone(e, cam, 12, (DFSVec3){ f.x - 12,  f.y, f.z + 6 });
    dfs_setBone(e, cam, 13, (DFSVec3){ f.x + 10,  f.y, f.z + 100 });
    dfs_setBone(e, cam, 14, (DFSVec3){ f.x + 12,  f.y, f.z + 52 });
    dfs_setBone(e, cam, 15, (DFSVec3){ f.x + 12,  f.y, f.z + 6 });
}

// ---------------------------------------------------------------------------
// 对外 API
// ---------------------------------------------------------------------------

void DFSSetGameImageBase(uint64_t imageBase) { gGameImageBase = imageBase; }
uint64_t DFSGameImageBase(void) { return gGameImageBase; }

void DFSESPSetTarget(const DFSProcRef *proc)
{
    if (proc && proc->proc) {
        gTarget = *proc;
        gHasTarget = YES;
    } else {
        memset(&gTarget, 0, sizeof(gTarget));
        gHasTarget = NO;
    }
}

BOOL DFSESPHasTarget(void) { return gHasTarget; }

void DFSESPSetViewport(float width, float height)
{
    if (width > 0) gViewW = width;
    if (height > 0) gViewH = height;
}

const DFSEntity *DFSESPEntities(int *countOut)
{
    if (countOut) *countOut = gEntityCount;
    return gEntities;
}

DFSCamera DFSESPLastCamera(void) { return gCamera; }
BOOL DFSESPHasCamera(void) { return gHasCamera; }

static BOOL dfs_bonesConfigured(void)
{
    for (int i = 0; i < DFS_MAX_BONES; i++)
        if (gBoneIndex[i] != 0) return YES;
    return NO;
}

int DFSESPReadOnce(void)
{
    if (!gHasTarget || !gGameImageBase || !DFSKernelIsReady()) return -1;

    DFSCamera cam;
    if (!dfs_readCamera(&cam)) return -1;
    gCamera = cam;
    gHasCamera = YES;

    uint64_t world = 0;
    if (!dfs_rd64(gGameImageBase + DFS_GO_GWORLD_FILE_OFFSET, &world) || !world) return -1;
    uint64_t level = 0;
    if (!dfs_rd64(world + DFS_GO_UWORLD_PERSISTENT_LEVEL, &level) || !level) return -1;

    // ULevel::Actors  TArray<AActor*>
    DFSTArray actors;
    if (!dfs_rdTArray(level + DFS_GO_LEVEL_ACTORS, &actors)) return -1;

    int count = 0;
    uint32_t n = actors.count;
    if (n > 4096) n = 4096;   // 一帧最多扫 4096 个 actor
    BOOL bonesOn = dfs_bonesConfigured();

    for (uint32_t i = 0; i < n && count < DFS_MAX_PLAYERS; i++) {
        uint64_t actor = 0;
        if (!dfs_rd64(actors.data + (uint64_t)i * 8, &actor) || !actor) continue;
        if (gLocalPawn && actor == gLocalPawn) continue;

        // 只认带 SkeletalMeshComponent 的角色（ACharacter::Mesh @ 0x3D0）
        uint64_t mesh = 0;
        if (!dfs_rd64(actor + DFS_GO_PAWN_MESH, &mesh) || !mesh) continue;
        uint64_t root = 0;
        if (!dfs_rd64(actor + DFS_GO_PAWN_ROOT_COMPONENT, &root) || !root) continue;

        DFSTransform rootT;
        if (!dfs_rdTransform(root + DFS_GO_COMPONENT_TO_WORLD, &rootT)) continue;
        DFSVec3 loc = { rootT.tx, rootT.ty, rootT.tz };
        if (loc.x == 0.0f && loc.y == 0.0f && loc.z == 0.0f) continue;
        if (fabsf(loc.x) > 200000.0f || fabsf(loc.y) > 200000.0f ||
            fabsf(loc.z) > 200000.0f) continue;

        DFSVec3 d = { loc.x - cam.location.x, loc.y - cam.location.y, loc.z - cam.location.z };
        float dist = sqrtf(d.x * d.x + d.y * d.y + d.z * d.z) / 100.0f;
        if (dist < 1.5f || dist > 800.0f) continue;

        DFSEntity *e = &gEntities[count];
        memset(e, 0, sizeof(*e));
        e->valid = 1;
        e->distance = dist;
        e->world = loc;

        // 骨骼：USkeletalMeshComponent::CachedComponentSpaceTransforms (TArray<FTransform> @ 0xA18)
        DFSTransform meshT = rootT;
        dfs_rdTransform(mesh + DFS_GO_COMPONENT_TO_WORLD, &meshT);

        BOOL usedBones = NO;
        if (bonesOn) {
            DFSTArray boneArr;
            if (dfs_rdTArray(mesh + DFS_GO_MESH_BONE_TRANSFORMS, &boneArr)) {
                usedBones = YES;
                for (int b = 0; b < DFS_MAX_BONES; b++) {
                    int idx = gBoneIndex[b];
                    if (idx < 0 || (uint32_t)idx >= boneArr.count) continue;
                    DFSTransform bt;
                    if (!dfs_rdTransform(boneArr.data + (uint64_t)idx * 0x30, &bt)) continue;
                    DFSVec3 local = { bt.tx, bt.ty, bt.tz };
                    DFSVec3 wp = dfs_transformPoint(meshT, local);
                    dfs_setBone(e, &cam, b, wp);
                }
                for (int b = 0; b < DFS_MAX_BONES; b++) {
                    if (e->boneValid[b]) continue;
                    usedBones = NO;
                    break;
                }
            }
        }
        if (!usedBones) dfs_fallbackSkeleton(e, &cam, loc);

        // 包围框：头顶 +170cm，脚底 root 位置
        float topX = 0, topY = 0, botX = 0, botY = 0;
        BOOL haveTop = dfs_worldToScreen(&cam, (DFSVec3){ loc.x, loc.y, loc.z + 170 },
                                         &topX, &topY);
        BOOL haveBot = dfs_worldToScreen(&cam, loc, &botX, &botY);
        if (haveTop && haveBot) {
            e->boxTopX = topX; e->boxTopY = topY;
            e->boxBottomX = botX; e->boxBottomY = botY;
            e->onScreen = 1;
        } else if (e->boneValid[0] && e->boneValid[3]) {
            e->boxTopX = e->boneX[0]; e->boxTopY = e->boneY[0];
            e->boxBottomX = e->boneX[3]; e->boxBottomY = e->boneY[3] + 40.0f;
            e->onScreen = 1;
        }
        count++;
    }

    gEntityCount = count;
    return count;
}

void DFSESPInjectDemo(void)
{
    gHasCamera = YES;
    gCamera.location = (DFSVec3){ 0, 0, 150 };
    gCamera.rotation = (DFSRot){ 0, 0, 0 };
    gCamera.fov = 90;
    gEntityCount = 2;

    const DFSVec3 feet[2] = {
        { 420, 80, 0 },
        { 560, -180, 0 },
    };
    const char *names[2] = { "DEMO-1", "DEMO-2" };
    for (int i = 0; i < 2; i++) {
        DFSEntity *e = &gEntities[i];
        memset(e, 0, sizeof(*e));
        e->valid = 1;
        e->distance = feet[i].x / 100.0f;
        e->world = feet[i];
        strncpy(e->name, names[i], sizeof(e->name) - 1);
        dfs_fallbackSkeleton(e, &gCamera, feet[i]);
        float tx = 0, ty = 0, bx = 0, by = 0;
        if (dfs_worldToScreen(&gCamera, (DFSVec3){ feet[i].x, feet[i].y, feet[i].z + 170 }, &tx, &ty) &&
            dfs_worldToScreen(&gCamera, feet[i], &bx, &by)) {
            e->boxTopX = tx; e->boxTopY = ty;
            e->boxBottomX = bx; e->boxBottomY = by;
            e->onScreen = 1;
        }
    }
}

void DFSESPResetDemo(void)
{
    gEntityCount = 0;
    gHasCamera = NO;
}
