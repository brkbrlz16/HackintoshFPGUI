/* hfp_client.c - hfpd's XPC protocol <-> CoreFoundation dictionaries
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
#include <dispatch/dispatch.h>
#include <xpc/xpc.h>
#include <string.h>
#include <stdlib.h>
#include <Block.h>
#include "hfp-protocol.h"
#include "hfp_client.h"

static dispatch_queue_t g_q;
static xpc_connection_t g_conn;       /* on g_q */
static hfpc_dict_block g_on_event;
static hfpc_void_block g_on_reset;

/* ---------------------------------------------------------------- conversions */

static xpc_object_t cf_to_xpc(CFTypeRef v);

static void add_pair(const void *key, const void *value, void *ctx)
{
    char k[256];
    if (CFGetTypeID(key) != CFStringGetTypeID() ||
        !CFStringGetCString((CFStringRef)key, k, sizeof(k), kCFStringEncodingUTF8))
        return;
    xpc_object_t x = cf_to_xpc((CFTypeRef)value);
    if (x) {
        xpc_dictionary_set_value((xpc_object_t)ctx, k, x);
        xpc_release(x);
    }
}

static xpc_object_t cf_to_xpc(CFTypeRef v)
{
    if (!v)
        return NULL;
    CFTypeID t = CFGetTypeID(v);
    if (t == CFBooleanGetTypeID())
        return xpc_bool_create(CFBooleanGetValue((CFBooleanRef)v));
    if (t == CFNumberGetTypeID()) {
        int64_t n = 0;
        CFNumberGetValue((CFNumberRef)v, kCFNumberSInt64Type, &n);
        return xpc_int64_create(n);
    }
    if (t == CFStringGetTypeID()) {
        CFIndex len = CFStringGetMaximumSizeForEncoding(CFStringGetLength((CFStringRef)v),
                                                        kCFStringEncodingUTF8) + 1;
        char *buf = calloc(1, (size_t)len);
        if (!buf)
            return NULL;
        CFStringGetCString((CFStringRef)v, buf, len, kCFStringEncodingUTF8);
        xpc_object_t x = xpc_string_create(buf);
        memset(buf, 0, (size_t)len);                  /* passwords pass through here */
        free(buf);
        return x;
    }
    if (t == CFDictionaryGetTypeID()) {
        xpc_object_t d = xpc_dictionary_create(NULL, NULL, 0);
        CFDictionaryApplyFunction((CFDictionaryRef)v, add_pair, d);
        return d;
    }
    if (t == CFArrayGetTypeID()) {
        xpc_object_t a = xpc_array_create(NULL, 0);
        for (CFIndex i = 0; i < CFArrayGetCount((CFArrayRef)v); i++) {
            xpc_object_t x = cf_to_xpc(CFArrayGetValueAtIndex((CFArrayRef)v, i));
            if (x) { xpc_array_append_value(a, x); xpc_release(x); }
        }
        return a;
    }
    return NULL;
}

static CFTypeRef xpc_to_cf(xpc_object_t v)
{
    xpc_type_t t = xpc_get_type(v);
    if (t == XPC_TYPE_BOOL)
        return CFRetain(xpc_bool_get_value(v) ? kCFBooleanTrue : kCFBooleanFalse);
    if (t == XPC_TYPE_INT64) {
        int64_t n = xpc_int64_get_value(v);
        return CFNumberCreate(NULL, kCFNumberSInt64Type, &n);
    }
    if (t == XPC_TYPE_UINT64) {
        int64_t n = (int64_t)xpc_uint64_get_value(v);
        return CFNumberCreate(NULL, kCFNumberSInt64Type, &n);
    }
    if (t == XPC_TYPE_STRING)
        return CFStringCreateWithCString(NULL, xpc_string_get_string_ptr(v), kCFStringEncodingUTF8);
    if (t == XPC_TYPE_ARRAY) {
        CFMutableArrayRef a = CFArrayCreateMutable(NULL, 0, &kCFTypeArrayCallBacks);
        xpc_array_apply(v, ^bool(size_t i, xpc_object_t x) {
            (void)i;
            CFTypeRef c = xpc_to_cf(x);
            if (c) { CFArrayAppendValue(a, c); CFRelease(c); }
            return true;
        });
        return a;
    }
    if (t == XPC_TYPE_DICTIONARY) {
        CFMutableDictionaryRef d = CFDictionaryCreateMutable(NULL, 0, &kCFTypeDictionaryKeyCallBacks,
                                                             &kCFTypeDictionaryValueCallBacks);
        xpc_dictionary_apply(v, ^bool(const char *key, xpc_object_t x) {
            CFTypeRef c = xpc_to_cf(x);
            CFStringRef k = CFStringCreateWithCString(NULL, key, kCFStringEncodingUTF8);
            if (c && k) CFDictionarySetValue(d, k, c);
            if (c) CFRelease(c);
            if (k) CFRelease(k);
            return true;
        });
        return d;
    }
    return NULL;
}

/* Hand a dictionary (or NULL) to a block on the main queue. */
static void deliver(hfpc_dict_block b, xpc_object_t x)
{
    CFDictionaryRef d = x && xpc_get_type(x) == XPC_TYPE_DICTIONARY ? (CFDictionaryRef)xpc_to_cf(x) : NULL;
    dispatch_async(dispatch_get_main_queue(), ^{
        b(d);
        if (d) CFRelease(d);
    });
}

/* ---------------------------------------------------------------- connection */

static void connect_locked(void)
{
    if (g_conn)
        return;
    g_conn = xpc_connection_create_mach_service(HFP_SERVICE_NAME, g_q, XPC_CONNECTION_MACH_SERVICE_PRIVILEGED);
    xpc_connection_set_event_handler(g_conn, ^(xpc_object_t ev) {
        if (xpc_get_type(ev) == XPC_TYPE_DICTIONARY) {
            if (g_on_event)
                deliver(g_on_event, ev);
        } else if (ev == XPC_ERROR_CONNECTION_INTERRUPTED) {
            /* hfpd restarted: the connection comes back by itself on the next message */
            if (g_on_reset) {
                hfpc_void_block r = g_on_reset;
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), r);
            }
        } else if (ev == XPC_ERROR_CONNECTION_INVALID) {
            /* not installed / not running: make a new one next time */
            if (g_conn) {
                xpc_release(g_conn);
                g_conn = NULL;
            }
        }
    });
    xpc_connection_resume(g_conn);
}

static void ensure_queue(void)
{
    static dispatch_once_t once;
    dispatch_once(&once, ^{ g_q = dispatch_queue_create("org.hackintoshfp.client", DISPATCH_QUEUE_SERIAL); });
}

void hfpc_start(hfpc_dict_block on_event, hfpc_void_block on_reset)
{
    ensure_queue();
    hfpc_dict_block e = Block_copy(on_event);
    hfpc_void_block r = Block_copy(on_reset);
    dispatch_sync(g_q, ^{
        g_on_event = e;
        g_on_reset = r;
        connect_locked();
    });
}

void hfpc_send(CFDictionaryRef request, hfpc_dict_block reply)
{
    ensure_queue();
    xpc_object_t msg = cf_to_xpc(request);
    if (!msg)
        return;
    hfpc_dict_block r = reply ? Block_copy(reply) : NULL;
    dispatch_async(g_q, ^{
        connect_locked();
        if (!r) {
            xpc_connection_send_message(g_conn, msg);
        } else {
            xpc_connection_send_message_with_reply(g_conn, msg, g_q, ^(xpc_object_t rep) {
                deliver(r, rep);
                Block_release(r);
            });
        }
        xpc_release(msg);
    });
}
