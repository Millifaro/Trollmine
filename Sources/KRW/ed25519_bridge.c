#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include "ed25519/ed25519.h"

bool lara_swift_ed25519_verify(const uint8_t *pub,
                               const uint8_t *msg,
                               size_t msgLen,
                               const uint8_t *sig,
                               size_t sigLen) {
    if (!pub || !msg || !sig || sigLen != 64) {
        return false;
    }
    return ed25519_verify(sig, msg, msgLen, pub) == 1;
}
