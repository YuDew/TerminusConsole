#import <Foundation/Foundation.h>
#import <stdint.h>
#import <string.h>
#import <stdlib.h>
#import <unistd.h>
#import <mach/mach.h>

#import "demo_target.h"
#import "krw.h"

// Minimal shim of the libjailbreak surface used by the RemoteCall code, with
// exact-build constants for the legacy A13 targets iPhone12,8 / 27.2.1
// (24B156) and iPhone12,1 / 27.2 (24B119).  The spelling of
// ksymbol()/koffsetof()/ksizeof() matches libjailbreak so the ported code is
// unchanged.  The two exact kernels have identical __TEXT_EXEC instructions
// apart from ADRP operands, so the shared A13 struct offsets below apply to
// both; only the static allproc and post-mtx-lock LR addresses differ.
typedef struct { uint64_t allproc; } rc_symbols_t;

typedef struct {
    struct { uint64_t pid, struct_size; } proc;            // pid 0x60 live
    struct { uint64_t itk_space, map, threads, exc_guard, struct_size; } task;
    struct { uint64_t pmap; } vm_map;
    struct { uint64_t ttep; } pmap;
    struct { uint64_t table; } ipc_space;                  // 0x48 repo
    struct { uint64_t object, struct_size; } ipc_entry;    // 0x18 stride repo
    struct { uint64_t kobject; } ipc_port;                 // 0x50 repo
} rc_structs_t;

typedef struct { uint64_t slide; } rc_constants_t;

typedef struct {
    rc_constants_t kernelConstant;
    rc_symbols_t kernelSymbol;
    rc_structs_t kernelStruct;
} rc_system_info_t;

extern rc_system_info_t gSystemInfo;

// Exact-build static continuation after lck_mtx_lock inside
// thread_set_exception_ports_internal, selected by rc_compat_init().
extern uint64_t gRCLrAfterMtxLockStatic;

BOOL rc_compat_init(uint64_t slide, RCDemoTarget target);

int kreadbuf(uint64_t va, void *out, size_t len);
uint64_t kread64(uint64_t va);
uint32_t kread32(uint64_t va);
uint8_t kread8(uint64_t va);
uint16_t kread16(uint64_t va);
uint64_t kread_ptr(uint64_t va);
uint64_t kread_smrptr(uint64_t va);
uint64_t kvtophys(uint64_t va);

uint64_t proc_self(void);
uint64_t proc_task(uint64_t proc);
uint64_t task_self(void);
uint64_t task_get_ipc_port_object(uint64_t task, mach_port_t port);
uint64_t task_get_ipc_port_kobject(uint64_t task, mach_port_t port);

void jbinfo_initialize_boot_constants(void);
void libjailbreak_translation_init(void);

#define kconstant(name) (gSystemInfo.kernelConstant.name)
#define ksymbol(name) \
    (gSystemInfo.kernelSymbol.name ? \
        (gSystemInfo.kernelConstant.slide + gSystemInfo.kernelSymbol.name) : 0)
#define koffsetof(structname, member) (gSystemInfo.kernelStruct.structname.member)
#define ksizeof(structname) (gSystemInfo.kernelStruct.structname.struct_size)
