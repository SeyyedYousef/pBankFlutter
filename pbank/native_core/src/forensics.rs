//! On-Device Binary Forensics for e-Tazkira, Passport & Live Selfie Capture.
//!
//! Edge-case hardened pipeline executed directly on decoded camera frames prior to upload:
//! 1. File-size bomb guard (rejects empty or > 12 MiB payloads)
//! 2. Minimum resolution gate (>= 800x500 for e-Tazkira/Passport, >= 480x480 for Selfie)
//! 3. Binary Magic-Byte format verification (JPEG / PNG / WebP)
//! 4. Rec. BT.709 luminance measurement
//! 5. 3x3 discrete Laplacian variance sharpness scoring (Welford numerically stable algorithm)
//! 6. Specular glare pixel ratio detection (polycarbonate hologram/flash reflection guard)
//! 7. Sobel edge-density coverage check (detects blank frames or severely cropped IDs)
//! 8. SHA-256 cryptographic digest bound to the backend KYC upload envelope

use sha2::{Digest, Sha256};

/// Failure bitmask constants shared with Dart FFI bindings.
pub const FAIL_INVALID_MAGIC: u32 = 1 << 0;
pub const FAIL_TOO_DARK: u32 = 1 << 1;
pub const FAIL_OVEREXPOSED: u32 = 1 << 2;
pub const FAIL_BLURRY: u32 = 1 << 3;
pub const FAIL_HIGH_GLARE: u32 = 1 << 4;
pub const FAIL_LOW_RESOLUTION: u32 = 1 << 5;
pub const FAIL_PAYLOAD_BOMB: u32 = 1 << 6;
pub const FAIL_INSUFFICIENT_EDGES: u32 = 1 << 7;

/// Forensic acceptance thresholds calibrated for Afghan e-Tazkira polycarbonate cards.
pub const MAX_ENCODED_BYTES: usize = 12 * 1024 * 1024; // 12 MiB
pub const MIN_DOC_WIDTH: u32 = 800;
pub const MIN_DOC_HEIGHT: u32 = 500;
pub const MIN_SELFIE_DIM: u32 = 480;
pub const MIN_MEAN_LUMA: f64 = 42.0;
pub const MAX_MEAN_LUMA: f64 = 228.0;
pub const MIN_LAPLACIAN_VARIANCE: f64 = 85.0;
pub const MAX_GLARE_RATIO: f64 = 0.085;
pub const SPECULAR_LUMA_THRESHOLD: f64 = 248.0;
pub const MIN_SOBEL_EDGE_RATIO: f64 = 0.025;

#[repr(u8)]
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ImageFormat {
    Unknown = 0,
    Jpeg = 1,
    Png = 2,
    WebP = 3,
}

#[derive(Debug, Clone, PartialEq)]
pub struct ForensicsReport {
    pub format: ImageFormat,
    pub mean_luma: f64,
    pub laplacian_variance: f64,
    pub glare_ratio: f64,
    pub edge_coverage_ratio: f64,
    pub passed: bool,
    pub failure_flags: u32,
    pub sha256_digest: [u8; 32],
}

/// Inspects binary magic-byte headers (never trusts file extensions or MIME strings).
pub fn detect_magic_format(bytes: &[u8]) -> ImageFormat {
    if bytes.len() >= 3 && bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF {
        return ImageFormat::Jpeg;
    }
    if bytes.len() >= 8
        && bytes[0..8] == [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]
    {
        return ImageFormat::Png;
    }
    if bytes.len() >= 12 && &bytes[0..4] == b"RIFF" && &bytes[8..12] == b"WEBP" {
        return ImageFormat::WebP;
    }
    ImageFormat::Unknown
}

/// Computes SHA-256 digest of the raw encoded KYC image bytes.
pub fn compute_sha256(bytes: &[u8]) -> [u8; 32] {
    let mut hasher = Sha256::new();
    hasher.update(bytes);
    let digest = hasher.finalize();
    let mut out = [0u8; 32];
    out.copy_from_slice(&digest);
    out
}

/// Runs full BT.709 luminance, 3x3 Laplacian sharpness, Sobel edge coverage, glare ratio,
/// resolution/size bomb guard, magic-byte check, and SHA-256 analysis.
pub fn analyze_kyc_frame(
    encoded_bytes: &[u8],
    rgba_pixels: &[u8],
    width: u32,
    height: u32,
    is_document: bool,
) -> ForensicsReport {
    let format = detect_magic_format(encoded_bytes);
    let sha256_digest = compute_sha256(encoded_bytes);

    let mut failure_flags = 0_u32;
    if encoded_bytes.is_empty() || encoded_bytes.len() > MAX_ENCODED_BYTES {
        failure_flags |= FAIL_PAYLOAD_BOMB;
    }
    if format == ImageFormat::Unknown {
        failure_flags |= FAIL_INVALID_MAGIC;
    }
    if is_document {
        if width < MIN_DOC_WIDTH || height < MIN_DOC_HEIGHT {
            failure_flags |= FAIL_LOW_RESOLUTION;
        }
    } else if width < MIN_SELFIE_DIM || height < MIN_SELFIE_DIM {
        failure_flags |= FAIL_LOW_RESOLUTION;
    }

    let w = width as usize;
    let h = height as usize;
    let pixel_count = w.saturating_mul(h);

    if pixel_count == 0 || rgba_pixels.len() < pixel_count.saturating_mul(4) {
        return ForensicsReport {
            format,
            mean_luma: 0.0,
            laplacian_variance: 0.0,
            glare_ratio: 1.0,
            edge_coverage_ratio: 0.0,
            passed: false,
            failure_flags: failure_flags
                | FAIL_TOO_DARK
                | FAIL_BLURRY
                | FAIL_HIGH_GLARE
                | FAIL_INSUFFICIENT_EDGES,
            sha256_digest,
        };
    }

    // 1. Convert RGBA to BT.709 luminance plane: Y = 0.2126 R + 0.7152 G + 0.0722 B
    let mut luma_plane = Vec::with_capacity(pixel_count);
    let mut luma_sum = 0.0_f64;
    let mut glare_pixels = 0_usize;

    for chunk in rgba_pixels.chunks_exact(4).take(pixel_count) {
        let y = 0.2126 * f64::from(chunk[0])
            + 0.7152 * f64::from(chunk[1])
            + 0.0722 * f64::from(chunk[2]);
        luma_sum += y;
        if y >= SPECULAR_LUMA_THRESHOLD {
            glare_pixels += 1;
        }
        luma_plane.push(y);
    }

    let mean_luma = luma_sum / (pixel_count as f64);
    let glare_ratio = (glare_pixels as f64) / (pixel_count as f64);

    // 2. 3x3 Laplacian variance + Sobel edge magnitude ratio in a single cache-friendly pass
    let (laplacian_variance, edge_coverage_ratio) = if w >= 3 && h >= 3 {
        let mut count = 0.0_f64;
        let mut mean = 0.0_f64;
        let mut m2 = 0.0_f64;
        let mut strong_edges = 0_usize;

        for row in 1..(h - 1) {
            let up = (row - 1) * w;
            let mid = row * w;
            let dn = (row + 1) * w;
            for col in 1..(w - 1) {
                let tl = luma_plane[up + col - 1];
                let tc = luma_plane[up + col];
                let tr = luma_plane[up + col + 1];
                let ml = luma_plane[mid + col - 1];
                let mc = luma_plane[mid + col];
                let mr = luma_plane[mid + col + 1];
                let bl = luma_plane[dn + col - 1];
                let bc = luma_plane[dn + col];
                let br = luma_plane[dn + col + 1];

                // Discrete Laplacian
                let lap = tc + bc + ml + mr - 4.0 * mc;
                count += 1.0;
                let delta = lap - mean;
                mean += delta / count;
                let delta2 = lap - mean;
                m2 += delta * delta2;

                // Sobel edge gradient magnitude (L1 fast approximation)
                let gx = (tr + 2.0 * mr + br) - (tl + 2.0 * ml + bl);
                let gy = (bl + 2.0 * bc + br) - (tl + 2.0 * tc + tr);
                if gx.abs() + gy.abs() >= 110.0 {
                    strong_edges += 1;
                }
            }
        }
        let variance = if count > 1.0 { m2 / count } else { 0.0 };
        let edge_ratio = if count > 0.0 {
            (strong_edges as f64) / count
        } else {
            0.0
        };
        (variance, edge_ratio)
    } else {
        (0.0, 0.0)
    };

    if mean_luma < MIN_MEAN_LUMA {
        failure_flags |= FAIL_TOO_DARK;
    }
    if mean_luma > MAX_MEAN_LUMA {
        failure_flags |= FAIL_OVEREXPOSED;
    }
    if laplacian_variance < MIN_LAPLACIAN_VARIANCE {
        failure_flags |= FAIL_BLURRY;
    }
    if glare_ratio > MAX_GLARE_RATIO {
        failure_flags |= FAIL_HIGH_GLARE;
    }
    if edge_coverage_ratio < MIN_SOBEL_EDGE_RATIO {
        failure_flags |= FAIL_INSUFFICIENT_EDGES;
    }

    ForensicsReport {
        format,
        mean_luma,
        laplacian_variance,
        glare_ratio,
        edge_coverage_ratio,
        passed: failure_flags == 0,
        failure_flags,
        sha256_digest,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn enforces_resolution_and_edge_density_gates() {
        let jpeg_header = [0xFF, 0xD8, 0xFF, 0xE1, 0x00, 0x10];
        let small_rgba = vec![128u8; 16 * 16 * 4];
        let report = analyze_kyc_frame(&jpeg_header, &small_rgba, 16, 16, true);
        assert!(!report.passed);
        assert_ne!(report.failure_flags & FAIL_LOW_RESOLUTION, 0);
        assert_ne!(report.failure_flags & FAIL_BLURRY, 0);
        assert_ne!(report.failure_flags & FAIL_INSUFFICIENT_EDGES, 0);
    }
}
