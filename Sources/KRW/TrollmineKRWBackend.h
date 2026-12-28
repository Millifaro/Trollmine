#ifndef TrollmineKRWBackend_h
#define TrollmineKRWBackend_h

#include "../Core/KernelRWProtocol.h"

#ifdef __cplusplus
extern "C" {
#endif

const sm_krw_backend_t *trollmine_f2_krw_backend(void);
int trollmine_krw_last_error(void);
bool trollmine_krw_verify_header(uint64_t kbase, uint32_t *out_magic);

#ifdef __cplusplus
}
#endif

#endif /* TrollmineKRWBackend_h */
