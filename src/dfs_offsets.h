// 强哥 · 三角洲行动 骨骼透视 —— 偏移表
//
// 上半部分：iPhone18,2 (iPhone 17 Pro Max) / iOS 27.2.1 (24B156) 的内核偏移。
//           来自 Terminus PR #8 的 device profile 与 docs/IPHONE18_2_24B156.md，已验证。
// 下半部分：三角洲行动（UE4）的游戏结构偏移，全部是占位 0。
//           必须按 docs/偏移更新.md 用 IDA/Ghidra 换成当前版本的值，否则读不出实体。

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
// 二、游戏（三角洲行动 UE4）偏移：占位 0，按 docs/偏移更新.md 更新
// ═══════════════════════════════════════════════════════════════

// -- 游戏主镜像 --
// GWorld 全局指针在游戏主二进制里的文件偏移（IDA 里看到的是 imageBase+偏移）。
// 运行时地址 = DFSGameImageBase() + DFS_GO_GWORLD_FILE_OFFSET。
#define DFS_GO_GWORLD_FILE_OFFSET            0x0000000ULL

// -- UWorld --
#define DFS_GO_UWORLD_OWNING_GAME_INSTANCE   0x000     // UWorld::OwningGameInstance
#define DFS_GO_UWORLD_GAMESTATE              0x000     // UWorld::GameState

// -- UGameInstance / ULocalPlayer / APlayerController --
#define DFS_GO_GAMEINSTANCE_LOCAL_PLAYERS    0x000     // UGameInstance::LocalPlayers  TArray<ULocalPlayer*>
#define DFS_GO_LOCALPLAYER_PLAYERCONTROLLER  0x000     // ULocalPlayer::PlayerController
#define DFS_GO_PLAYERCONTROLLER_CAMERA_MGR   0x000     // APlayerController::PlayerCameraManager

// -- APlayerCameraManager --
// 指向 FMinimalViewInfo（POV）的偏移；FMinimalViewInfo 内部固定：
//   +0x00 FVector Location, +0x0C FRotator Rotation, +0x18 float FOV
#define DFS_GO_CAMERA_POV                    0x000

// -- AGameStateBase --
#define DFS_GO_GAMESTATE_PLAYER_ARRAY        0x000     // AGameStateBase::PlayerArray  TArray<APlayerState*>

// -- APlayerState --
#define DFS_GO_PLAYERSTATE_PAWN              0x000     // APlayerState::Pawn
#define DFS_GO_PLAYERSTATE_PLAYERNAME        0x000     // APlayerState::PlayerName  FString
#define DFS_GO_PLAYERSTATE_TEAM              0x000     // APlayerState::TeamNumber（int32，可留 0 不用）

// -- APawn / ACharacter --
#define DFS_GO_PAWN_ROOT_COMPONENT           0x000     // AActor::RootComponent
#define DFS_GO_PAWN_MESH                     0x000     // ACharacter::Mesh（USkeletalMeshComponent*）
#define DFS_GO_PAWN_HEALTH                   0x000     // 血量（可留 0 不用；游戏字段，版本敏感）

// -- USceneComponent / USkinnedMeshComponent --
// 组件到世界的 FTransform（0x30 字节：Quat@0x0, Translation@0x10, Scale3D@0x20）
#define DFS_GO_COMPONENT_TO_WORLD            0x000
// USkinnedMeshComponent::BoneSpaceTransforms  TArray<FTransform>
#define DFS_GO_MESH_BONE_TRANSFORMS          0x000

#endif
