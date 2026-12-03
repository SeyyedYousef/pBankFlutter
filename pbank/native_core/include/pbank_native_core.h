/*
 * PBank Native Binary Security & Forensics Core — C-ABI Header
 * Auto-matched against `pbank/native_core/src/lib.rs`.
 * Used by iOS Swift Bridging Header (`Runner-Bridging-Header.h`) and Android NDK JNI/FFI.
 */

#ifndef PBANK_NATIVE_CORE_H
#define PBANK_NATIVE_CORE_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct {
    uint8_t image_format;        /* 0=Unknown, 1=JPEG, 2=PNG, 3=WebP */
    uint8_t magic_valid;         /* 1=valid, 0=invalid */
    double mean_luma;            /* BT.709 luminance [0.0, 255.0] */
    double laplacian_variance;   /* 3x3 Laplacian sharpness variance */
    double glare_ratio;          /* Ratio of specular pixels >= 248 luma */
    double edge_coverage_ratio;  /* Document boundary Sobel gradient ratio */
    uint8_t passed;              /* 1 if all forensic gates pass */
    uint32_t failure_flags;      /* Bitmask of FAIL_* flags */
    uint8_t sha256_digest[32];   /* SHA-256 of raw encoded image bytes */
} ForensicsReportC;

typedef struct {
    uint8_t is_compromised;
    uint8_t debugger_detected;
    uint8_t hook_framework_detected;
    uint8_t root_or_jailbreak_detected;
    uint8_t frida_port_detected;
    uint32_t threat_bitmask;
} RaspReportC;

ForensicsReportC pbank_analyze_kyc_image(
    const uint8_t *encoded_ptr,
    size_t encoded_len,
    const uint8_t *rgba_ptr,
    uint32_t width,
    uint32_t height,
    uint8_t is_document
);

RaspReportC pbank_run_rasp_check(void);

uint8_t pbank_hmac_sha256(
    const uint8_t *key_ptr,
    size_t key_len,
    const uint8_t *payload_ptr,
    size_t payload_len,
    uint8_t *out_mac_ptr
);

uint8_t pbank_derive_sqlcipher_key(
    const uint8_t *hw_secret_ptr,
    size_t hw_secret_len,
    const uint8_t *salt_ptr,
    size_t salt_len,
    uint8_t *out_key_32
);

uint8_t pbank_validate_card_pin(const char *pin_cstr);

uint8_t pbank_validate_afpay_pan(const char *pan_cstr);

uint8_t pbank_validate_afghan_iban(const char *iban_cstr);

uint8_t pbank_constant_time_eq(
    const uint8_t *a_ptr,
    const uint8_t *b_ptr,
    size_t len
);

#ifdef __cplusplus
}
#endif

#endif /* PBANK_NATIVE_CORE_H */
