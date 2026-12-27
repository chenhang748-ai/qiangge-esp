// 强哥 · 三角洲行动 骨骼透视 —— 可调配置
// 改名字 / 颜色 / 线宽 / 开关 / 刷新率，全在这个文件。

#ifndef DFS_CONFIG_H
#define DFS_CONFIG_H

// ===== 面板与界面文字 =====
#define DFS_PANEL_TITLE      @"强哥 · 三角洲骨骼"
#define DFS_WATERMARK        @"强哥"
#define DFS_BUTTON_OPEN      @"强哥 · 骨骼透视"

// 目标进程名（p_comm，最多 15 个字符；先用面板里的「进程」按钮确认真实名字，再改这里）
#define DFS_TARGET_PROC_NAME "DeltaForceClient"

// ===== 功能开关（1 开 / 0 关）=====
#define DFS_ENABLE_SKELETON   1   // 骨骼线
#define DFS_ENABLE_NAMES      0   // 名字
#define DFS_ENABLE_DISTANCE   1   // 距离
#define DFS_ENABLE_HP_BAR     0   // 血条
#define DFS_ENABLE_RADAR      1   // App 内雷达
#define DFS_ENABLE_TEAM_COLOR 0   // 队伍着色（需要填队伍偏移）

// ===== 颜色（0.0 ~ 1.0）=====
#define DFS_COLOR_ENEMY_R 0.96f
#define DFS_COLOR_ENEMY_G 0.22f
#define DFS_COLOR_ENEMY_B 0.22f
#define DFS_COLOR_TEAM_R  0.20f
#define DFS_COLOR_TEAM_G  0.64f
#define DFS_COLOR_TEAM_B  1.00f
#define DFS_COLOR_TEXT_R  1.00f
#define DFS_COLOR_TEXT_G  1.00f
#define DFS_COLOR_TEXT_B  1.00f
#define DFS_COLOR_RADAR_R 0.10f
#define DFS_COLOR_RADAR_G 0.90f
#define DFS_COLOR_RADAR_B 0.45f

// ===== 线条 / 文字 =====
#define DFS_LINE_WIDTH        1.6f
#define DFS_LINE_WIDTH_HEAD   1.8f
#define DFS_HEAD_RADIUS       3.0f
#define DFS_FONT_SIZE         11.0f
#define DFS_RADAR_SIZE        128.0f
#define DFS_RADAR_RANGE       120.0f   // 雷达半径对应多少米

// ===== 读取频率 / 防封（低频率、带抖动）=====
#define DFS_REFRESH_HZ        4        // 每秒最多读几轮
#define DFS_REFRESH_JITTER_MS 350      // 每轮间隔随机再加 0~350ms
#define DFS_MAX_PLAYERS       64
#define DFS_MAX_BONES         16
#define DFS_READ_CHUNK        0x1000   // 单次内核读上限（字节）

// ===== 骨骼槽位编号（0 = 未配置）=====
// 槽位顺序固定：[0]头 [1]颈 [2]脊柱 [3]骨盆 [4]左肩 [5]左肘 [6]左手
//               [7]右肩 [8]右肘 [9]右手 [10]左髋 [11]左膝 [12]左脚
//               [13]右髋 [14]右膝 [15]右脚
// 把每个槽位改成当前游戏骨架里的真实骨骼索引（找法见 docs/偏移更新.md）
#define DFS_BONE_HEAD        0
#define DFS_BONE_NECK        0
#define DFS_BONE_SPINE       0
#define DFS_BONE_PELVIS      0
#define DFS_BONE_LSHOULDER   0
#define DFS_BONE_LELBOW      0
#define DFS_BONE_LHAND       0
#define DFS_BONE_RSHOULDER   0
#define DFS_BONE_RELBOW      0
#define DFS_BONE_RHAND       0
#define DFS_BONE_LTHIGH      0
#define DFS_BONE_LKNEE       0
#define DFS_BONE_LFOOT       0
#define DFS_BONE_RTHIGH      0
#define DFS_BONE_RKNEE       0
#define DFS_BONE_RFOOT       0

// ===== 自瞄（默认关；开启只算角度，发触摸需另接触摸注入）=====
#define DFS_ENABLE_AIMBOT    0
#define DFS_AIM_FOV          6.0f
#define DFS_AIM_SMOOTH       0.3f

#endif
