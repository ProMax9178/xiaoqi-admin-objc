#import <UIKit/UIKit.h>
#import "XQRootViewController.h"

@interface XQAppDelegate : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@end

@implementation XQAppDelegate

- (BOOL)application:(UIApplication *)application
    didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    self.window.rootViewController = [XQRootViewController new];
    [self.window makeKeyAndVisible];
    return YES;
}

@end
