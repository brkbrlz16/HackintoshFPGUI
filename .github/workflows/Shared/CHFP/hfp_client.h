/* hfp_client.h - a tiny bridge between hfpd's XPC protocol and Swift
 * SPDX-License-Identifier: GPL-2.0-or-later
 *
 * Swift talks to hfpd with dictionaries ([String: Any]); this file turns them into XPC
 * dictionaries and back (strings, integers, bools, arrays, dictionaries). Replies and events
 * arrive on the main queue. One connection per process; it reconnects by itself.
 */
#ifndef HFP_CLIENT_H
#define HFP_CLIENT_H

#include <CoreFoundation/CoreFoundation.h>

CF_ASSUME_NONNULL_BEGIN

typedef void (^hfpc_dict_block)(CFDictionaryRef _Nullable dict);
typedef void (^hfpc_void_block)(void);

/* Events (messages the daemon sends while an operation runs, or to the prompt panel), and
 * "the service restarted" (say hello again, reload). Call once, before the first send. */
void hfpc_start(hfpc_dict_block on_event, hfpc_void_block on_reset);

/* Send a request. reply gets the reply dictionary, or NULL when the service isn't there. */
void hfpc_send(CFDictionaryRef request, hfpc_dict_block _Nullable reply);

CF_ASSUME_NONNULL_END

#endif
