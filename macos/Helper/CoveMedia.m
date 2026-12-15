// SPDX-License-Identifier: GPL-3.0-or-later
// What any app is playing, for Cove on macOS 15.4 and later. There MediaRemote answers only processes Apple
// entitles, and /usr/bin/perl is one of them: Cove runs perl, which loads this library and calls cove_stream (or
// cove_send). It writes one JSON line per change to stdout and stops when Cove does. The same way as
// github.com/ungive/mediaremote-adapter.
// Built by scripts/package-macos.sh: clang -dynamiclib -arch arm64 -arch x86_64 -fobjc-arc.

#import <AppKit/AppKit.h>
#import <Foundation/Foundation.h>
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>

typedef void (*GetInfo)(dispatch_queue_t, void (^)(CFDictionaryRef));
typedef void (*GetPid)(dispatch_queue_t, void (^)(int));
typedef void (*GetPlaying)(dispatch_queue_t, void (^)(Boolean));
typedef void (*Register)(dispatch_queue_t);
typedef Boolean (*Send)(unsigned int, CFDictionaryRef);

static void *remote;
static NSString *sentArtwork;
static NSString *lastLine;

static void *open_remote(void) {
    if (!remote)
        remote = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_LAZY);
    return remote;
}

static void write_line(NSDictionary *out) {
    NSData *json = [NSJSONSerialization dataWithJSONObject:out options:0 error:nil];
    if (!json)
        return;
    NSString *line = [[NSString alloc] initWithData:json encoding:NSUTF8StringEncoding];
    // The artwork goes once per song; the rest only when something changed.
    if (!out[@"artwork"] && [line isEqualToString:lastLine])
        return;
    if (!out[@"artwork"])
        lastLine = line;
    fprintf(stdout, "%s\n", line.UTF8String);
    fflush(stdout);
}

static void emit(void) {
    GetInfo get = (GetInfo)dlsym(remote, "MRMediaRemoteGetNowPlayingInfo");
    GetPid pid = (GetPid)dlsym(remote, "MRMediaRemoteGetNowPlayingApplicationPID");
    if (!get)
        return;
    get(dispatch_get_main_queue(), ^(CFDictionaryRef cf) {
        NSDictionary *info = (__bridge NSDictionary *)cf;
        void (^finish)(int) = ^(int app) {
            NSMutableDictionary *out = [NSMutableDictionary dictionary];
            NSString *title = info[@"kMRMediaRemoteNowPlayingInfoTitle"] ?: @"";
            // A video in a browser may play with no title: it still plays, and its app names it.
            if (title.length || info[@"kMRMediaRemoteNowPlayingInfoDuration"] || info[@"kMRMediaRemoteNowPlayingInfoPlaybackRate"]) {
                out[@"title"] = title;
                out[@"artist"] = info[@"kMRMediaRemoteNowPlayingInfoArtist"] ?: @"";
                out[@"album"] = info[@"kMRMediaRemoteNowPlayingInfoAlbum"] ?: @"";
                out[@"duration"] = info[@"kMRMediaRemoteNowPlayingInfoDuration"] ?: @0;
                out[@"elapsed"] = info[@"kMRMediaRemoteNowPlayingInfoElapsedTime"] ?: @0;
                out[@"rate"] = info[@"kMRMediaRemoteNowPlayingInfoPlaybackRate"] ?: @0;
                NSDate *stamp = info[@"kMRMediaRemoteNowPlayingInfoTimestamp"];
                out[@"timestamp"] = @((stamp ?: [NSDate date]).timeIntervalSince1970);
                NSString *bundle = [NSRunningApplication runningApplicationWithProcessIdentifier:app].bundleIdentifier;
                out[@"bundle"] = bundle ?: @"";
                NSData *art = info[@"kMRMediaRemoteNowPlayingInfoArtworkData"];
                NSString *key = [NSString stringWithFormat:@"%@\x1f%@\x1f%lu", title, out[@"artist"], (unsigned long)art.length];
                if (art.length && ![key isEqualToString:sentArtwork]) {
                    sentArtwork = key;
                    out[@"artwork"] = [art base64EncodedStringWithOptions:0];
                }
            }
            write_line(out);
        };
        if (pid)
            pid(dispatch_get_main_queue(), finish);
        else
            finish(0);
    });
}

/// Streams what is playing until Cove, perl's parent, exits.
void cove_stream(void) {
    if (!open_remote()) {
        fprintf(stdout, "{\"error\":\"no MediaRemote\"}\n");
        fflush(stdout);
        exit(1);
    }
    Register reg = (Register)dlsym(remote, "MRMediaRemoteRegisterForNowPlayingNotifications");
    if (reg)
        reg(dispatch_get_main_queue());
    for (NSString *name in @[@"kMRMediaRemoteNowPlayingInfoDidChangeNotification",
                             @"kMRMediaRemoteNowPlayingApplicationIsPlayingDidChangeNotification",
                             @"kMRMediaRemoteNowPlayingApplicationDidChangeNotification"]) {
        [[NSNotificationCenter defaultCenter] addObserverForName:name object:nil queue:nil
                                                      usingBlock:^(NSNotification *note) { emit(); }];
    }
    pid_t parent = getppid();
    dispatch_source_t gone = dispatch_source_create(DISPATCH_SOURCE_TYPE_PROC, parent, DISPATCH_PROC_EXIT, dispatch_get_main_queue());
    dispatch_source_set_event_handler(gone, ^{ exit(0); });
    dispatch_resume(gone);
    // A slow tick as well: some players change without telling.
    dispatch_source_t tick = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
    dispatch_source_set_timer(tick, DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC, NSEC_PER_SEC / 4);
    dispatch_source_set_event_handler(tick, ^{
        if (getppid() != parent)
            exit(0);
        emit();
    });
    dispatch_resume(tick);
    emit();
    CFRunLoopRun();
}

/// Sends the command in COVE_MEDIA_COMMAND (MediaRemote's numbers: 0 play, 1 pause, 2 toggle, 4 next, 5 previous).
void cove_send(void) {
    const char *command = getenv("COVE_MEDIA_COMMAND");
    Send send = open_remote() ? (Send)dlsym(remote, "MRMediaRemoteSendCommand") : NULL;
    if (send && command)
        send((unsigned int)atoi(command), NULL);
    exit(0);
}
