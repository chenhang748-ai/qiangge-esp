// 强哥 · 三角洲行动 骨骼透视 —— 内核读写 / 进程枚举 / 跨进程地址转换

#import "dfs_kernel.h"
#import "dfs_offsets.h"
#import "dfs_config.h"
#import "krw.h"
#include <string.h>
#include <unistd.h>

// 42-bit kernel VA 规范化（arm64e.x1；与 Terminus demo 的 RCPointerForAccess 同款）
static const uint64_t kDFSVAMask  = 0x3FFFFFFFFFFULL;
static const uint64_t kDFSVASign  = 0x20000000000ULL;
static const uint64_t kDFSTagMask = 0x0F00000000000000ULL;

static uint64_t DFSCanonicalize(uint64_t value)
{
    value &= kDFSVAMask;
    if (value & kDFSVASign) value |= ~kDFSVAMask;
    return value;
}

static BOOL DFSIsKernelPointer(uint64_t value)
{
    uint64_t normalized = value | kDFSTagMask;
    return value != 0 &&
        (normalized & 0xfffffc0000000000ULL) == 0xfffffc0000000000ULL &&
        (value & kDFSVASign) != 0;
}

static uint64_t DFSPointerForAccess(uint64_t raw)
{
    if (DFSIsKernelPointer(raw)) return raw;
    uint64_t canonical = DFSCanonicalize(raw);
    return (canonical & ~kDFSTagMask) | (raw & kDFSTagMask);
}

BOOL DFSKernelIsReady(void)
{
    return krw_is_ready();
}

uint64_t DFSKSym(uint64_t staticAddress)
{
    KRWInfo info = krw_info();
    if (!info.kernelBase || staticAddress < DFS_K_STATIC_BASE) return 0;
    return info.kernelBase + (staticAddress - DFS_K_STATIC_BASE);
}

int DFSKRead(uint64_t kaddr, void *buf, size_t len)
{
    if (!kaddr || !buf || !len) return -1;
    for (int attempt = 0; attempt < 3; attempt++) {
        int status = krw_kreadbuf(kaddr, buf, len);
        if (status == KRWStatusOK) return 0;
        usleep(15000);
    }
    return -1;
}

uint64_t DFSKRead64(uint64_t kaddr)
{
    uint64_t value = 0;
    DFSKRead(kaddr, &value, sizeof(value));
    return value;
}

uint32_t DFSKRead32(uint64_t kaddr)
{
    uint32_t value = 0;
    DFSKRead(kaddr, &value, sizeof(value));
    return value;
}

uint64_t DFSKReadPtr(uint64_t kaddr)
{
    uint64_t raw = DFSKRead64(kaddr);
    if (!raw) return 0;
    uint64_t resolved = DFSPointerForAccess(raw);
    return DFSIsKernelPointer(resolved) ? resolved : 0;
}

// ---------------------------------------------------------------------------
// allproc 遍历
// ---------------------------------------------------------------------------

static BOOL DFSCopyProcName(uint64_t proc, char out[17])
{
    char name[17] = {0};
    if (DFSKRead(proc + DFS_K_PROC_COMM, name, sizeof(name) - 1) != 0) return NO;
    memcpy(out, name, sizeof(name));
    return YES;
}

int DFSKListProcs(DFSProcRef *out, int maxCount)
{
    if (!out || maxCount <= 0 || !DFSKernelIsReady()) return 0;
    uint64_t allproc = DFSKSym(DFS_K_ALLPROC_STATIC);
    if (!allproc) return 0;
    uint64_t cur = DFSKReadPtr(allproc);
    int count = 0;
    for (int i = 0; cur && i < 4096 && count < maxCount; i++) {
        if (!DFSIsKernelPointer(cur)) break;
        char name[17] = {0};
        uint32_t pid = DFSKRead32(cur + DFS_K_PROC_PID);
        BOOL nameOK = DFSCopyProcName(cur, name);
        uint64_t rawNext = DFSKRead64(cur + DFS_K_PROC_LIST_NEXT);
        uint64_t next = DFSPointerForAccess(rawNext);
        if (pid && nameOK && name[0]) {
            DFSProcRef *slot = &out[count++];
            memset(slot, 0, sizeof(*slot));
            slot->proc = cur;
            slot->task = cur + DFS_K_PROC_TASK;
            slot->pid = pid;
            memcpy(slot->name, name, sizeof(slot->name));
        }
        if (!DFSIsKernelPointer(next) || next == cur) break;
        cur = next;
    }
    return count;
}

BOOL DFSKFindProcByName(const char *name, DFSProcRef *out)
{
    if (!name || !*name || !out) return NO;
    DFSProcRef list[256];
    int n = DFSKListProcs(list, 256);
    for (int i = 0; i < n; i++) {
        if (strncmp(list[i].name, name, sizeof(list[i].name) - 1) == 0) {
            *out = list[i];
            return YES;
        }
    }
    return NO;
}

BOOL DFSKFindProcByPid(uint32_t pid, DFSProcRef *out)
{
    if (!pid || !out) return NO;
    DFSProcRef list[256];
    int n = DFSKListProcs(list, 256);
    for (int i = 0; i < n; i++) {
        if (list[i].pid == pid) {
            *out = list[i];
            return YES;
        }
    }
    return NO;
}

// ---------------------------------------------------------------------------
// 用户 VA -> 内核别名（三级页表）
//
// 算法来自 Terminus demo 的 RCPmapAliasExactProbe：pmap->tte 是 PAPT 里的页表根，
// 所有子表/叶子的物理地址都加 delta = (tte - ttep) 得到内核可读别名。
// SPTM 机型上每个 pmap 的 PAPT 独立，从本进程读别的 pmap 子表可能失败（返回 NO）。
// ---------------------------------------------------------------------------

BOOL DFSKTranslateUserVA(const DFSProcRef *proc, uint64_t va, uint64_t *kaddrOut)
{
    if (!proc || !proc->task || !kaddrOut) return NO;
    if (va < 0x100000000ULL || va > 0x0000FFFFFFFFFFFFULL) return NO;

    uint64_t map = DFSKReadPtr(proc->task + DFS_K_TASK_MAP);
    if (!map) return NO;
    uint64_t pmap = DFSKReadPtr(map + DFS_K_VM_MAP_PMAP);
    if (!pmap) return NO;

    uint64_t tte = DFSKRead64(pmap + DFS_K_PMAP_TTE);
    uint64_t ttep = DFSKRead64(pmap + DFS_K_PMAP_TTEP);
    uint64_t minVA = DFSKRead64(pmap + DFS_K_PMAP_MIN);
    uint64_t maxVA = DFSKRead64(pmap + DFS_K_PMAP_MAX);
    if (!tte || !ttep || (tte >> 48) != 0xffff || (tte & 0x3f)) return NO;
    if (!tttep || (tttep & 0x3f)) return NO;
    if (minVA && va < minVA) return NO;
    if (maxVA && va >= maxVA) return NO;

    uint64_t delta = tte - ttep;
    if ((delta >> 48) != 0xffff || (delta & DFS_PAGE_MASK)) return NO;

    static const unsigned shifts[3] = {36, 25, 14};
    uint64_t table = tte;
    for (unsigned level = 0; level < 3; level++) {
        uint64_t index = (va >> shifts[level]) & 0x7ff;
        uint64_t entry = DFSKRead64(table + index * sizeof(uint64_t));
        if (!entry || (entry & 3) != 3) return NO;
        if (level < 2) {
            uint64_t nextPhysical = entry & DFS_TABLE_ADDR_MASK;
            if (!nextPhysical) return NO;
            table = nextPhysical + delta;
            if ((table >> 48) != 0xffff || (table & 0xfff)) return NO;
        } else {
            uint64_t page = (entry & DFS_TABLE_ADDR_MASK) | (va & DFS_PAGE_MASK);
            uint64_t alias = page + delta;
            if ((alias >> 48) != 0xffff) return NO;
            *kaddrOut = alias;
        }
    }
    return YES;
}

int DFSKReadUser(const DFSProcRef *proc, uint64_t va, void *buf, size_t len)
{
    if (!proc || !buf || !len) return 0;
    uint8_t *out = (uint8_t *)buf;
    size_t done = 0;
    while (done < len) {
        uint64_t cur = va + done, kaddr = 0;
        if (!DFSKTranslateUserVA(proc, cur, &kaddr)) break;
        size_t pageOff = (size_t)(cur & DFS_PAGE_MASK);
        size_t chunk = DFS_PAGE_SIZE - pageOff;
        if (chunk > len - done) chunk = len - done;
        if (chunk > DFS_READ_CHUNK) chunk = DFS_READ_CHUNK;
        if (DFSKRead(kaddr, out + done, chunk) != 0) break;
        done += chunk;
    }
    return (int)done;
}

int DFSKWriteUser(const DFSProcRef *proc, uint64_t va, const void *buf, size_t len)
{
    if (!proc || !buf || !len) return 0;
    const uint8_t *in = (const uint8_t *)buf;
    size_t done = 0;
    while (done < len) {
        uint64_t cur = va + done, kaddr = 0;
        if (!DFSKTranslateUserVA(proc, cur, &kaddr)) break;
        size_t pageOff = (size_t)(cur & DFS_PAGE_MASK);
        size_t chunk = DFS_PAGE_SIZE - pageOff;
        if (chunk > len - done) chunk = len - done;
        if (chunk > 0x100) chunk = 0x100;
        if (krw_kwritebuf(kaddr, in + done, chunk) != KRWStatusOK) break;
        done += chunk;
    }
    return (int)done;
}
