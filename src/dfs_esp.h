// 强哥 · 三角洲行动 骨骼透视 —— UE4 实体读取 + 世界坐标转屏幕

#ifndef DFS_ESP_H
#define DFS_ESP_H

#import <Foundation/Foundation.h>
#import "dfs_kernel.h"
#include <stdint.h>

#ifndef DFS_MAX_PLAYERS
#define DFS_MAX_PLAYERS 64
#endif
#ifndef DFS_MAX_BONES
#define DFS_MAX_BONES   16
#endif

typedef struct { float x, y, z; } DFSVec3;
typedef struct { float pitch, yaw, roll; } DFSRot;

typedef struct {
    int valid;
    int onScreen;
    char name[33];
    float distance;          // 米
    float health, maxHealth;
    DFSVec3 world;           // 世界坐标（UE 厘米）
    float boxTopX, boxTopY;  // 屏幕坐标：头顶
    float boxBottomX, boxBottomY; // 屏幕坐标：脚底
    float boneX[DFS_MAX_BONES];
    float boneY[DFS_MAX_BONES];
    uint8_t boneValid[DFS_MAX_BONES];
} DFSEntity;

typedef struct {
    DFSVec3 location;
    DFSRot rotation;
    float fov;
} DFSCamera;

// 游戏主镜像运行时基址（= 静态 imageBase + 游戏 ASLR slide）
void DFSSetGameImageBase(uint64_t imageBase);
uint64_t DFSGameImageBase(void);

// 设置目标进程（从 DFSKFindProcByName 拿到）
void DFSESPSetTarget(const DFSProcRef *proc);
BOOL DFSESPHasTarget(void);

// 设置绘制视口大小（一般传 view.bounds.size）
void DFSESPSetViewport(float width, float height);

// 读一轮实体：返回实体数（>=0）；-1 = 这一轮失败（KRW 未就绪 / 目标未设置 / 读链断）
int DFSESPReadOnce(void);
const DFSEntity *DFSESPEntities(int *countOut);

// 上一轮相机
DFSCamera DFSESPLastCamera(void);
BOOL DFSESPHasCamera(void);

// 演示模式：不读游戏，造 2 个假实体（验证绘制/UI）
void DFSESPInjectDemo(void);
void DFSESPResetDemo(void);

#endif
