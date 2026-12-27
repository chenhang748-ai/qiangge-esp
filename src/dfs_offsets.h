// 强哥 · 三角洲行动 骨骼透视 —— 偏移表
//
// 上半部分：iPhone18,2 (iPhone 17 Pro Max) / iOS 27.2.1 (24B156) 的内核偏移。
//           来自 Terminus PR #8 的 device profile 与 docs/IPHONE18_2_24B156.md，已验证。
// 下半部分：三角洲行动手游（DeltaForceClient 1.201.37117，UE4.27 定制）游戏结构偏移。
//   来源：DeltaForce-iOS-SDK 实机 dump（MobileDumper-7）的 RVA 与字段偏移；
//         ComponentToWorld 非 UPROPERTY，为运行时实测值 0x1B0。
//   游戏更新后重新 dump，把这一段按新 SDK 改掉即可。

#ifndef DFS_OFFSETS_H
#define DFS_OFFSETS_H

// ═══════════════════════════════════════════════════════════════
// 一、内核偏移：iPhone18,2 / 24B156（已验证，不用动）
// ═══════════════════════════════════════════════════════════════

// 内核静态基址与符号（未加 KASLR slide）
#define DFS_K_STATIC_BASE            0xfffffe000700c000ULL
#define DFS_K_ALLPROC_STATIC         0xfffffe000b7f4940ULL   // struct proclist allproc

// struct proc（24B156）
#define DFS_K_PROC_LIST_NEXT         0x0     // p_list.le_next
#define DFS_K_PROC_PID               0x60    // p_pid
#define DFS_K_PROC_COMM              0x56d   // p_comm（16 字节）
#define DFS_K_PROC_TASK              0x768   // struct task 紧跟 struct proc

// struct task / vm_map / pmap（24B156）
#define DFS_K_TASK_MAP               0x28    // task->map
#define DFS_K_TASK_SHARED_SLIDE      0x640   // task->shared_region_slide（共享缓存 slide）
#define DFS_K_VM_MAP_PMAP            0x58    // vm_map->pmap
#define DFS_K_PMAP_TTE               0x0     // pmap->tte（页表根，PAPT 虚拟地址）
#define DFS_K_PMAP_TTEP              0x8     // pmap->ttep（页表根物理地址）
#define DFS_K_PMAP_MIN               0x10
#define DFS_K_PMAP_MAX               0x18
#define DFS_K_PMAP_PT_ATTR           0x20

// 16 KiB 页 / 3 级页表（arm64e，levelShifts 来自 Terminus demo 的 pmap 走法）
#define DFS_PAGE_SHIFT               14
#define DFS_PAGE_SIZE                (1ULL << DFS_PAGE_SHIFT)
#define DFS_PAGE_MASK                (DFS_PAGE_SIZE - 1)
#define DFS_TABLE_ADDR_MASK          0x0000fffffffff000ULL

// ═══════════════════════════════════════════════════════════════
// 二、游戏（三角洲行动手游 DeltaForceClient 1.201.37117，UE4.27 定制）
// ═══════════════════════════════════════════════════════════════

// -- 游戏主镜像（RVA，相对 DeltaForceClient __TEXT 起点）--
#define DFS_GO_GWORLD_FILE_OFFSET            0x1178B44E0ULL
#define DFS_GO_GOBJECTS_FILE_OFFSET          0x1177A17B8ULL
#define DFS_GO_GNAMES_FILE_OFFSET            0x1173776C0ULL
#define DFS_GO_GENGINE_FILE_OFFSET           0x1178B1C98ULL

// -- UWorld --
#define DFS_GO_UWORLD_PERSISTENT_LEVEL       0x0F8    // UWorld::PersistentLevel
#define DFS_GO_UWORLD_LEVELS                 0x158    // UWorld::Levels
#define DFS_GO_UWORLD_OWNING_GAME_INSTANCE   0x190    // UWorld::OwningGameInstance

// -- ULevel --
#define DFS_GO_LEVEL_ACTORS                  0x098    // ULevel::Actors  TArray<AActor*>

// -- AActor / ACharacter --
#define DFS_GO_PAWN_ROOT_COMPONENT           0x180    // AActor::RootComponent
#define DFS_GO_PAWN_MESH                     0x3D0    // ACharacter::Mesh（USkeletalMeshComponent*）

// -- UGameInstance / ULocalPlayer / APlayerController --
#define DFS_GO_GAMEINSTANCE_LOCAL_PLAYERS    0x38     // UGameInstance::LocalPlayers  TArray
#define DFS_GO_LOCALPLAYER_PLAYERCONTROLLER  0x30     // ULocalPlayer::PlayerController
#define DFS_GO_PLAYERCONTROLLER_PAWN         0x3F0    // APlayerController::AcknowledgedPawn
#define DFS_GO_PLAYERCONTROLLER_CAMERA_MGR   0x408    // APlayerController::PlayerCameraManager
#define DFS_GO_PLAYERCONTROLLER_CONTROL_ROT  0x3D8    // APlayerController::ControlRotation

// -- APlayerCameraManager / FMinimalViewInfo --
// manager + 0x3E0 (CameraCache, FCameraCacheEntry) + 0x10 (POV) = 0x3F0
#define DFS_GO_CAMERA_POV                    0x3F0
#define DFS_GO_CAMERA_POV_ROT                0x10     // FMinimalViewInfo::Rotation
#define DFS_GO_CAMERA_POV_FOV                0x1C     // FMinimalViewInfo::FOV

// -- USkinnedMeshComponent / USkeletalMeshComponent --
#define DFS_GO_MESH_BONE_TRANSFORMS          0x0A18   // CachedComponentSpaceTransforms TArray<FTransform>
#define DFS_GO_MESH_BONE_TRANSFORMS_ALT      0x0A08   // CachedBoneSpaceTransforms（备选）
#define DFS_GO_MESH_SKELETAL_MESH            0x718    // USkinnedMeshComponent::SkeletalMesh

// -- USceneComponent --
// ComponentToWorld：FTransform 0x30（Quat@0x0, Translation@0x10, Scale@0x20）
// UE4.27 里不是 UPROPERTY，dump 不出，这里是运行时打分实测值。
#define DFS_GO_COMPONENT_TO_WORLD            0x1B0

#endif
