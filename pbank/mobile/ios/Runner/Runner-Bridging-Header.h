//
//  Runner-Bridging-Header.h
//  PBank iOS Runner
//
//  Exposes Flutter plugins and the Rust `pbank_native_core` C-ABI symbols
//  directly to Swift (`AppDelegate.swift`).
//

#ifndef Runner_Bridging_Header_h
#define Runner_Bridging_Header_h

#import "GeneratedPluginRegistrant.h"
#include "../../../native_core/include/pbank_native_core.h"

#endif /* Runner_Bridging_Header_h */
