#import <UIKit/UIKit.h>
#import "TMAppDelegate.h"

int main(int argc, char *argv[]) {
    @autoreleasepool {
        for (int i = 1; i < argc; i++) {
            if (strcmp(argv[i], "--helper") == 0) {
                // Reserved for persistent helper entry.
            }
        }
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([TMAppDelegate class]));
    }
}
