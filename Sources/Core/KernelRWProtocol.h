#ifndef KernelRWProtocol_h
#define KernelRWProtocol_h

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

typedef struct {
    uint64_t kernel_base;
    uint64_t kernel_slide;
    uint64_t allproc;
    uint64_t kernproc;
} sm_krw_info_t;

typedef struct {
    const char *name;
    bool (*initialize)(sm_krw_info_t *out_info);
    void (*teardown)(void);
    bool (*kread)(uint64_t kaddr, void *uaddr, size_t size);
    bool (*kwrite)(uint64_t kaddr, const void *uaddr, size_t size);
} sm_krw_backend_t;

#endif /* KernelRWProtocol_h */
