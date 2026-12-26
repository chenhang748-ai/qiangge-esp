// 强哥 · 三角洲行动 骨骼透视 —— 内核读写 / 进程枚举 / 跨进程地址转换

#ifndef DFS_KERNEL_H
#define DFS_KERNEL_H

#import <Foundation/Foundation.h>
#include <stdint.h>

typedef struct {
    uint64_t proc;      // struct proc 内核地址
    uint64_t task;      // struct task = proc + 0x768
    uint32_t pid;
    char name[17];      // p_comm（最多 16 字节 + NUL）
} DFSProcRef;

// Terminus krw 是否已就绪（先跑过 RUN TESTS 或调用过 krw_init）
BOOL DFSKernelIsReady(void);

// 内核静态地址 -> 运行时地址（自动加 KASLR slide）
uint64_t DFSKSym(uint64_t staticAddress);

// 内核地址读写（自动重试 3 次）
int DFSKRead(uint64_t kaddr, void *buf, size_t len);
uint64_t DFSKRead64(uint64_t kaddr);
uint32_t DFSKRead32(uint64_t kaddr);
// 读一个内核指针并解 PAC / 42-bit tag
uint64_t DFSKReadPtr(uint64_t kaddr);

// allproc 进程表遍历
int DFSKListProcs(DFSProcRef *out, int maxCount);
BOOL DFSKFindProcByName(const char *name, DFSProcRef *out);
BOOL DFSKFindProcByPid(uint32_t pid, DFSProcRef *out);

// 用户态 VA -> 内核可读别名（走 task->map->pmap 的三级页表）
// 注意：Terminus 作者在 SPTM 机型上把这条路标为 retired（PAPT 每个 pmap 独立），
// 失败时返回 NO；成功后返回的 kaddr 可直接交给 DFSKRead。
BOOL DFSKTranslateUserVA(const DFSProcRef *proc, uint64_t va, uint64_t *kaddrOut);

// 跨进程读/写：返回实际完成的字节数（< len 表示中途失败）
int DFSKReadUser(const DFSProcRef *proc, uint64_t va, void *buf, size_t len);
int DFSKWriteUser(const DFSProcRef *proc, uint64_t va, const void *buf, size_t len);

#endif
