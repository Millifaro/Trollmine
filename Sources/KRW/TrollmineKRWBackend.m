#import "TrollmineKRWBackend.h"
#import "krw_bridge.h"
#import "libkrw.h"
#include <string.h>

extern void offsets_apply_profile_layout(void);

static int g_last_krw_rc = 0;

int trollmine_krw_last_error(void) {
    return g_last_krw_rc;
}

static bool f2_init(sm_krw_info_t *out_info) {
    offsets_apply_profile_layout();
    g_last_krw_rc = ds_run();
    if (g_last_krw_rc != 0) {
        return false;
    }
    const krw_ctx_t *ctx = krw_ctx();
    if (!ctx || !ctx->ready) {
        return false;
    }
    if (out_info) {
        memset(out_info, 0, sizeof(*out_info));
        out_info->kernel_base = ctx->kernel_base;
        out_info->kernel_slide = ctx->slide;
    }
    return true;
}

static void f2_teardown(void) {
    krw_fini();
}

static bool f2_kread(uint64_t kaddr, void *uaddr, size_t size) {
    return kread_buf(kaddr, uaddr, size) == 0;
}

static bool f2_kwrite(uint64_t kaddr, const void *uaddr, size_t size) {
    return kwrite_buf(kaddr, uaddr, size) == 0;
}

static const sm_krw_backend_t g_f2_backend = {
    .name = "ane-f2",
    .initialize = f2_init,
    .teardown = f2_teardown,
    .kread = f2_kread,
    .kwrite = f2_kwrite,
};

const sm_krw_backend_t *trollmine_f2_krw_backend(void) {
    return &g_f2_backend;
}

bool trollmine_krw_verify_header(uint64_t kbase, uint32_t *out_magic) {
    uint32_t magic = 0;
    if (kread32(kbase, &magic) != 0) {
        return false;
    }
    if (out_magic) {
        *out_magic = magic;
    }
    return magic == 0xfeedfacfU;
}
