#import <Foundation/Foundation.h>

@interface TMEngine : NSObject

@property (nonatomic, readonly) NSString *machine;
@property (nonatomic, readonly) NSString *osBuild;
@property (nonatomic, readonly) NSString *iosVersion;
@property (nonatomic, assign, readonly) BOOL isRunning;

@property (nonatomic, assign) BOOL tweakFiveIconDock;
@property (nonatomic, assign) BOOL tweakHideLabels;
@property (nonatomic, assign) BOOL tweakGridSwitcher;
@property (nonatomic, assign) BOOL tweakFloatingDock;
@property (nonatomic, assign) BOOL tweakDebugOverlay;

+ (instancetype)shared;
- (void)runPipelineWithRespringOnly:(BOOL)respringOnly
                           logBlock:(void (^)(NSString *stage, NSString *line))logBlock
                         completion:(void (^)(BOOL success, NSString *finalStage))completion;
- (BOOL)triggerSileoOTAInstall;

@end
