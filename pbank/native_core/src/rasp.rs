//! Runtime Application Self-Protection (RASP) — Android ELF & iOS Mach-O Native Checks.
//!
//! Performs low-level runtime integrity checks directly in compiled native code:
//! - Android: `/proc/self/status` `TracerPid`, `/proc/self/maps` Frida/Xposed/LSPosed scan,
//!   `/proc/self/mounts` Magisk/KernelSU mount tampering, loopback Frida port `27042` probe, root paths.
//! - iOS: `DYLD_INSERT_LIBRARIES`, Cydia/Sileo/ElleKit/Substitute jailbreak paths, loopback Frida port `27042`.

use std::fs;
use std::net::{SocketAddr, TcpStream};
use std::path::Path;
use std::time::Duration;

pub const THREAT_DEBUGGER_ATTACHED: u32 = 1 << 0;
pub const THREAT_FRIDA_OR_HOOK_INJECTED: u32 = 1 << 1;
pub const THREAT_ROOT_OR_JAILBREAK: u32 = 1 << 2;
pub const THREAT_FRIDA_PORT_OPEN: u32 = 1 << 3;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct RaspReport {
    pub debugger_detected: bool,
    pub hook_framework_detected: bool,
    pub root_or_jailbreak_detected: bool,
    pub frida_port_detected: bool,
    pub threat_bitmask: u32,
}

impl RaspReport {
    pub const fn is_compromised(&self) -> bool {
        self.threat_bitmask != 0
    }
}

/// Evaluates platform-specific native runtime integrity checks.
pub fn evaluate_runtime_integrity() -> RaspReport {
    let debugger_detected = detect_debugger();
    let hook_framework_detected = detect_hooking_frameworks();
    let root_or_jailbreak_detected = detect_root_or_jailbreak();
    let frida_port_detected = detect_frida_loopback_port();

    let mut threat_bitmask = 0_u32;
    if debugger_detected {
        threat_bitmask |= THREAT_DEBUGGER_ATTACHED;
    }
    if hook_framework_detected {
        threat_bitmask |= THREAT_FRIDA_OR_HOOK_INJECTED;
    }
    if root_or_jailbreak_detected {
        threat_bitmask |= THREAT_ROOT_OR_JAILBREAK;
    }
    if frida_port_detected {
        threat_bitmask |= THREAT_FRIDA_PORT_OPEN;
    }

    RaspReport {
        debugger_detected,
        hook_framework_detected,
        root_or_jailbreak_detected,
        frida_port_detected,
        threat_bitmask,
    }
}

/// Non-blocking 35ms loopback probe on Frida's default instrumentation TCP port (`127.0.0.1:27042`).
fn detect_frida_loopback_port() -> bool {
    let addr: SocketAddr = ([127, 0, 0, 1], 27042).into();
    TcpStream::connect_timeout(&addr, Duration::from_millis(35)).is_ok()
}

fn detect_debugger() -> bool {
    #[cfg(any(target_os = "android", target_os = "linux"))]
    {
        if let Ok(status) = fs::read_to_string("/proc/self/status") {
            for line in status.lines() {
                if let Some(val) = line.strip_prefix("TracerPid:") {
                    if let Ok(pid) = val.trim().parse::<i32>() {
                        if pid != 0 {
                            return true;
                        }
                    }
                }
            }
        }
        false
    }

    #[cfg(target_os = "ios")]
    {
        std::env::var_os("DYLD_INSERT_LIBRARIES").is_some()
    }

    #[cfg(not(any(target_os = "android", target_os = "linux", target_os = "ios")))]
    {
        false
    }
}

fn detect_hooking_frameworks() -> bool {
    const HOOK_SIGNATURES: &[&str] = &[
        "frida-agent",
        "frida-gadget",
        "libfrida",
        "gmain",
        "xposedbridge",
        "lsposed",
        "libsubstrate",
        "cycript",
        "substitute",
        "ellekit",
    ];

    #[cfg(any(target_os = "android", target_os = "linux"))]
    {
        if let Ok(maps) = fs::read_to_string("/proc/self/maps") {
            let lower = maps.to_ascii_lowercase();
            if HOOK_SIGNATURES.iter().any(|sig| lower.contains(sig)) {
                return true;
            }
        }
        if let Ok(mounts) = fs::read_to_string("/proc/self/mounts") {
            let lower = mounts.to_ascii_lowercase();
            if lower.contains("magisk") || lower.contains("ksu") || lower.contains("apatch") {
                return true;
            }
        }
    }

    if let Ok(preload) = std::env::var("LD_PRELOAD") {
        let lower = preload.to_ascii_lowercase();
        if !lower.is_empty() && HOOK_SIGNATURES.iter().any(|sig| lower.contains(sig)) {
            return true;
        }
    }
    if let Ok(dyld) = std::env::var("DYLD_INSERT_LIBRARIES") {
        if !dyld.is_empty() {
            return true;
        }
    }

    false
}

fn detect_root_or_jailbreak() -> bool {
    #[cfg(target_os = "android")]
    const SUSPICIOUS_PATHS: &[&str] = &[
        "/system/app/Superuser.apk",
        "/sbin/su",
        "/system/bin/su",
        "/system/xbin/su",
        "/data/local/xbin/su",
        "/data/local/bin/su",
        "/system/sd/xbin/su",
        "/sbin/.magisk",
        "/data/adb/magisk",
        "/data/adb/ksu",
        "/data/adb/apatch",
    ];

    #[cfg(target_os = "ios")]
    const SUSPICIOUS_PATHS: &[&str] = &[
        "/Applications/Cydia.app",
        "/Applications/Sileo.app",
        "/Applications/Zebra.app",
        "/Library/MobileSubstrate/MobileSubstrate.dylib",
        "/bin/bash",
        "/usr/sbin/sshd",
        "/etc/apt",
        "/private/var/lib/apt",
        "/var/jb/usr/bin/su",
        "/var/jb/Library/MobileSubstrate",
    ];

    #[cfg(not(any(target_os = "android", target_os = "ios")))]
    const SUSPICIOUS_PATHS: &[&str] = &[];

    SUSPICIOUS_PATHS.iter().any(|p| Path::new(p).exists())
}
