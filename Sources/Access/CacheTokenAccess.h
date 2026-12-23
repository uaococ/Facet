// SPDX-License-Identifier: GPL-3.0-only
//
//  CacheTokenAccess.h
//  Splork
//
//  Unified MobileGestalt cache access built on top of the upstream hotd0g PoC.
//  Works with a single ordinary App Group:
//
//  iOS <= 27.2: symlink the App Group's Library/Caches to the MobileGestalt Caches
//               directory, then issue class 7 / part 3 with type3 flags
//               (0x8100000000) and consume the returned scope.
//
//  iOS 27.3+:  hotd0g PhotosFileProvider grants write access to the AppGroup
//               parent; during a single class 7 / part 3 query
//               (0xA300000000) the App Group container root is swapped to a
//               symlink at the MobileGestalt container after verify and
//               before token encoding (Splork race, GestaltX 1.2.4 fixes:
//               120-attempt sweep, crash-recoverable swap backup, verify-miss
//               retry without orphaning the container, container UUID resync,
//               LiveContainer protected-group refusal).
//
//  Both routes produce: com.apple.app-sandbox.read-write over
//  .../systemgroup.com.apple.mobilegestaltcache/Library/Caches.

#ifndef CacheTokenAccess_h
#define CacheTokenAccess_h

#import <Foundation/Foundation.h>

/// Issues (and consumes, so this process gains read-write access) a
/// type3 sandbox-extension token for the MobileGestalt Caches directory:
/// legacy symlink query on iOS <= 27.2, container-root race on iOS 27.3+.
/// The token and its consumed handle are cached for the process lifetime.
///
/// Returns @{ @"ok": @YES/@NO, @"token": NSString (on success),
///            @"path": NSString, @"mode": @"legacy"|@"race",
///            @"lines": [NSString] }.
__attribute__((swift_attr("nonisolated")))
NSDictionary *hd_cache_issue_token(void);


#endif /* CacheTokenAccess_h */
