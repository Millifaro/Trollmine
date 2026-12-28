#import "TMEngine.h"
#import <UIKit/UIKit.h>
#import <sys/utsname.h>
#import <sys/sysctl.h>
#import "../KRW/offsets_profile.h"
#import "../KRW/TrollmineKRWBackend.h"
#import "../PostExploit/TrollminePostExploit.h"

static NSString *const kSileoManifestURL = @"https://github.com/Millifaro/Trollmine/releases/download/sileo-latest/manifest.plist";

@interface TMEngine ()
@property (nonatomic, assign, readwrite) BOOL isRunning;
@end

@implementation TMEngine

+ (instancetype)shared {
    static TMEngine *inst = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        inst = [[TMEngine alloc] init];
    });
    return inst;
}

- (instancetype)init {
    if (self = [super init]) {
        struct utsname u;
        uname(&u);
        _machine = [NSString stringWithUTF8String:u.machine] ?: @"unknown";

        char buf[64] = {0};
        size_t sz = sizeof(buf);
        if (sysctlbyname("kern.osversion", buf, &sz, NULL, 0) == 0 && buf[0]) {
            _osBuild = [NSString stringWithUTF8String:buf];
        } else {
            _osBuild = [UIDevice currentDevice].systemVersion;
        }
        _iosVersion = [UIDevice currentDevice].systemVersion;
    }
    return self;
}

- (BOOL)tweakFiveIconDock { return [[NSUserDefaults standardUserDefaults] boolForKey:@"tweak.fiveIconDock"]; }
- (void)setTweakFiveIconDock:(BOOL)v { [[NSUserDefaults standardUserDefaults] setBool:v forKey:@"tweak.fiveIconDock"]; }

- (BOOL)tweakHideLabels { return [[NSUserDefaults standardUserDefaults] boolForKey:@"tweak.hideLabels"]; }
- (void)setTweakHideLabels:(BOOL)v { [[NSUserDefaults standardUserDefaults] setBool:v forKey:@"tweak.hideLabels"]; }

- (BOOL)tweakGridSwitcher { return [[NSUserDefaults standardUserDefaults] boolForKey:@"tweak.gridSwitcher"]; }
- (void)setTweakGridSwitcher:(BOOL)v { [[NSUserDefaults standardUserDefaults] setBool:v forKey:@"tweak.gridSwitcher"]; }

- (BOOL)tweakFloatingDock { return [[NSUserDefaults standardUserDefaults] boolForKey:@"tweak.floatingDock"]; }
- (void)setTweakFloatingDock:(BOOL)v { [[NSUserDefaults standardUserDefaults] setBool:v forKey:@"tweak.floatingDock"]; }

- (BOOL)tweakDebugOverlay { return [[NSUserDefaults standardUserDefaults] boolForKey:@"tweak.debugOverlay"]; }
- (void)setTweakDebugOverlay:(BOOL)v { [[NSUserDefaults standardUserDefaults] setBool:v forKey:@"tweak.debugOverlay"]; }

- (BOOL)prepareProfileWithLog:(void (^)(NSString *))emit {
    const char *m = self.machine.UTF8String;
    const char *b = self.osBuild.UTF8String;

    if (lara_profile_init(m, b)) {
        emit(@"Loaded verified cached profile");
        return YES;
    }

    NSArray<NSString *> *bases = @[
        @"https://lara-f2-profiles.pages.dev/v1",
        @"https://lara-f2.pages.dev/v1"
    ];

    for (NSString *base in bases) {
        NSString *urlStr = [NSString stringWithFormat:@"%@/profile/%@/%@.json", base, self.machine, self.osBuild];
        NSURL *url = [NSURL URLWithString:urlStr];
        if (!url) continue;

        dispatch_semaphore_t sem = dispatch_semaphore_create(0);
        __block NSData *respData = nil;
        __block NSInteger statusCode = 0;

        [[[NSURLSession sharedSession] dataTaskWithURL:url completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
            if ([resp isKindOfClass:[NSHTTPURLResponse class]]) {
                statusCode = ((NSHTTPURLResponse *)resp).statusCode;
            }
            if (!err && statusCode == 200) {
                respData = data;
            }
            dispatch_semaphore_signal(sem);
        }] resume];
        dispatch_semaphore_wait(sem, dispatch_time(DISPATCH_TIME_NOW, 15 * NSEC_PER_SEC));

        if (!respData || respData.length == 0) continue;

        char errBuf[256] = {0};
        if (lara_profile_verify_signed_bytes((const uint8_t *)respData.bytes, respData.length, m, b, true, errBuf, sizeof(errBuf))) {
            const char *cpath = lara_profile_cached_path(m, b);
            if (cpath) {
                NSString *pathStr = [NSString stringWithUTF8String:cpath];
                NSString *dir = [pathStr stringByDeletingLastPathComponent];
                [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
                [respData writeToFile:pathStr atomically:YES];
            }
            if (lara_profile_init(m, b)) {
                emit([NSString stringWithFormat:@"Fetched and verified profile from %@", url.host ?: @"remote"]);
                return YES;
            }
            emit(@"Profile invariants check failed");
        } else {
            emit([NSString stringWithFormat:@"Profile verify failed: %s", errBuf]);
        }
    }

    return lara_profile_init(m, b);
}

- (NSString *)stageRootlessEnvironment {
    NSString *root = @"/var/mobile/Trollmine/jb";
    NSArray<NSString *> *subdirs = @[
        root,
        [root stringByAppendingPathComponent:@"usr/bin"],
        [root stringByAppendingPathComponent:@"usr/lib"],
        [root stringByAppendingPathComponent:@"Library/TweakInject"],
        [root stringByAppendingPathComponent:@"var/log"]
    ];
    NSFileManager *fm = [NSFileManager defaultManager];
    NSError *err = nil;
    for (NSString *dir in subdirs) {
        if (![fm fileExistsAtPath:dir]) {
            if (![fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:&err]) {
                return [NSString stringWithFormat:@"%@ write failed: %@", root, err.localizedDescription];
            }
        }
    }
    NSString *stamp = [root stringByAppendingPathComponent:@".trollmine_boot"];
    if (![@"Trollmine 0.1.0\n" writeToFile:stamp atomically:YES encoding:NSUTF8StringEncoding error:&err]) {
        return [NSString stringWithFormat:@"%@ write failed: %@", root, err.localizedDescription];
    }
    return [NSString stringWithFormat:@"%@ staged & writable", root];
}

- (BOOL)triggerSileoOTAInstall {
    NSString *encoded = [kSileoManifestURL stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet URLQueryAllowedCharacterSet]];
    if (!encoded) return NO;
    NSURL *url = [NSURL URLWithString:[NSString stringWithFormat:@"itms-services://?action=download-manifest&url=%@", encoded]];
    if (!url) return NO;
    dispatch_async(dispatch_get_main_queue(), ^{
        [[UIApplication sharedApplication] openURL:url options:@{} completionHandler:nil];
    });
    return YES;
}

- (void)runPipelineWithRespringOnly:(BOOL)respringOnly
                           logBlock:(void (^)(NSString *stage, NSString *line))logBlock
                         completion:(void (^)(BOOL success, NSString *finalStage))completion {
    if (self.isRunning) return;
    self.isRunning = YES;

    trollmine_tweak_config_t cfg = {
        .five_icon_dock = self.tweakFiveIconDock,
        .hide_icon_labels = self.tweakHideLabels,
        .grid_app_switcher = self.tweakGridSwitcher,
        .floating_dock = self.tweakFloatingDock,
        .debug_overlay = self.tweakDebugOverlay,
    };

    void (^emit)(NSString *, NSString *) = ^(NSString *st, NSString *msg) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (logBlock) logBlock(st, [NSString stringWithFormat:@"[%@] %@", st, msg]);
        });
    };

    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        emit(@"Profile", [NSString stringWithFormat:@"Target: %@ / %@", self.machine, self.osBuild]);
        BOOL profOK = [self prepareProfileWithLog:^(NSString *msg) {
            emit(@"Profile", msg);
        }];
        if (!profOK) {
            emit(@"Failed", [NSString stringWithFormat:@"No signed profile for %@ / %@", self.machine, self.osBuild]);
            dispatch_async(dispatch_get_main_queue(), ^{
                self.isRunning = NO;
                if (completion) completion(NO, @"Failed");
            });
            return;
        }

        emit(@"Kernel R/W", @"Initializing ANE F2 KRW backend...");
        sm_krw_info_t info = {0};
        const sm_krw_backend_t *backend = trollmine_f2_krw_backend();
        if (!backend || !backend->initialize || !backend->initialize(&info)) {
            int rc = trollmine_krw_last_error();
            emit(@"Failed", [NSString stringWithFormat:@"KRW initialization failed (ds_run rc=%d)", rc]);
            dispatch_async(dispatch_get_main_queue(), ^{
                self.isRunning = NO;
                if (completion) completion(NO, @"Failed");
            });
            return;
        }

        uint32_t magic = 0;
        BOOL hdrOK = trollmine_krw_verify_header(info.kernel_base, &magic);
        emit(@"Kernel R/W", [NSString stringWithFormat:@"KRW ready: kbase=0x%llx slide=0x%llx", info.kernel_base, info.kernel_slide]);
        emit(@"Kernel R/W", [NSString stringWithFormat:@"Kernel header magic=0x%08x (%@)", magic, hdrOK ? @"OK" : @"MISMATCH"]);

        BOOL sbxOK = trollmine_pe_escape_sandbox();
        BOOL vfsOK = trollmine_pe_init_vfs();
        emit(@"Post-Exploit", [NSString stringWithFormat:@"SBX escape: %@", sbxOK ? @"OK" : @"FAILED"]);
        emit(@"Post-Exploit", [NSString stringWithFormat:@"VFS init: %@", vfsOK ? @"OK" : @"FAILED"]);

        if (respringOnly) {
            trollmine_pe_respring();
            if (backend->teardown) backend->teardown();
            emit(@"Ready", @"SpringBoard respring triggered");
            dispatch_async(dispatch_get_main_queue(), ^{
                self.isRunning = NO;
                if (completion) completion(YES, @"Ready");
            });
            return;
        }

        NSString *bootMsg = [self stageRootlessEnvironment];
        int appliedMask = 0;
        int32_t sbPid = trollmine_pe_run_springboard_stage(cfg, &appliedMask);
        if (backend->teardown) backend->teardown();

        if (sbPid > 0) {
            emit(@"Post-Exploit", [NSString stringWithFormat:@"SpringBoard RemoteCall getpid=%d (OK)", sbPid]);
        } else {
            emit(@"Post-Exploit", [NSString stringWithFormat:@"SpringBoard RemoteCall FAILED (code %d)", sbPid]);
        }
        if (appliedMask != 0) {
            emit(@"Post-Exploit", [NSString stringWithFormat:@"Applied SpringBoard tweaks mask=0x%x", appliedMask]);
        }
        emit(@"Bootstrap", bootMsg);
        emit(@"Ready", @"Ready");

        if ([self triggerSileoOTAInstall]) {
            emit(@"Ready", @"Requested Sileo OTA install");
        }

        dispatch_async(dispatch_get_main_queue(), ^{
            self.isRunning = NO;
            if (completion) completion(YES, @"Ready");
        });
    });
}

@end
