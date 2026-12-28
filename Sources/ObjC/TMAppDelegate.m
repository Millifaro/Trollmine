#import "TMAppDelegate.h"
#import "TMMainViewController.h"
#import "../KRW/TrollmineKRWBackend.h"

@implementation TMAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    if (@available(iOS 13.0, *)) {
        self.window.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    }
    self.window.rootViewController = [[TMMainViewController alloc] init];
    [self.window makeKeyAndVisible];
    return YES;
}

- (void)applicationWillTerminate:(UIApplication *)application {
    const sm_krw_backend_t *backend = trollmine_f2_krw_backend();
    if (backend && backend->teardown) {
        backend->teardown();
    }
}

@end
