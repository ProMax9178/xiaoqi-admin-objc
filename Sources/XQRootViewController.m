#import "XQRootViewController.h"
#import "XQKit.h"
#import "XQStore.h"
#import "XQLoginViewController.h"
#import "XQDashboardViewController.h"
#import "XQAppsViewController.h"
#import "XQCarouselViewController.h"
#import "XQMoreViewController.h"

@interface XQRootViewController ()
@property (nonatomic, strong) UIViewController *current;
@property (nonatomic, copy) NSString *lastToast;
@property (nonatomic, strong) CAGradientLayer *bootGradient;
@property (nonatomic) NSInteger state;
@end

@implementation XQRootViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.state = -1;
    self.view.backgroundColor = XQGroupedBG();

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(sync)
                                                 name:XQStoreChanged
                                               object:nil];
    [self sync];
    __weak typeof(self) weakSelf = self;
    [[XQStore shared] boot:^{ [weakSelf sync]; }];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

#pragma mark - 状态切换

- (void)sync {
    XQStore *store = [XQStore shared];

    if (store.booting) {
        [self showBoot];
    } else {
        [self removeBoot];
        NSInteger want = store.loggedIn ? 2 : 1;
        if (want != self.state) {
            self.state = want;
            [self swapTo:(want == 2 ? [self makeTabs] : (UIViewController *)[XQLoginViewController new])];
        }
    }

    NSString *toast = store.toast;
    if (toast.length > 0 && ![toast isEqualToString:self.lastToast ?: @""]) {
        XQToast(toast);
    }
    self.lastToast = toast ?: @"";
}

- (UITabBarController *)makeTabs {
    UITabBarController *tab = [[UITabBarController alloc] init];
    tab.tabBar.tintColor = XQAccent();

    NSArray *pairs = @[
        @[@"概览", @"gauge.with.dots.needle.67percent", [XQDashboardViewController new]],
        @[@"应用", @"square.grid.2x2.fill", [XQAppsViewController new]],
        @[@"轮播", @"rectangle.stack.fill", [XQCarouselViewController new]],
        @[@"更多", @"ellipsis.circle.fill", [XQMoreViewController new]]
    ];
    NSMutableArray *vcs = [NSMutableArray array];
    for (NSArray *p in pairs) {
        UIViewController *root = p[2];
        UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:root];
        nav.navigationBar.prefersLargeTitles = YES;
        nav.tabBarItem = [[UITabBarItem alloc] initWithTitle:p[0]
                                                       image:[UIImage systemImageNamed:p[1]]
                                                         tag:0];
        [vcs addObject:nav];
    }
    tab.viewControllers = vcs;
    return tab;
}

- (void)swapTo:(UIViewController *)vc {
    if (!vc) return;
    if (self.current && [self.current isKindOfClass:[vc class]]) return;

    UIViewController *old = self.current;
    self.current = vc;

    [self addChildViewController:vc];
    vc.view.frame = self.view.bounds;
    vc.view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    vc.view.alpha = 0;
    [self.view addSubview:vc.view];
    [vc didMoveToParentViewController:self];

    [UIView animateWithDuration:0.22 animations:^{ vc.view.alpha = 1; } completion:^(BOOL f) {
        if (!old) return;
        [old willMoveToParentViewController:nil];
        [old.view removeFromSuperview];
        [old removeFromParentViewController];
    }];
}

#pragma mark - 启动页

- (void)showBoot {
    if (self.bootGradient) return;

    UIView *boot = [[UIView alloc] initWithFrame:self.view.bounds];
    boot.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    boot.tag = 9901;

    CAGradientLayer *g = [CAGradientLayer layer];
    g.colors = @[(id)[UIColor colorWithRed:0.07 green:0.09 blue:0.16 alpha:1].CGColor,
                 (id)[UIColor colorWithRed:0.13 green:0.15 blue:0.28 alpha:1].CGColor];
    g.frame = boot.bounds;
    [boot.layer addSublayer:g];
    self.bootGradient = g;

    UIView *iconWrap = [[UIView alloc] init];
    iconWrap.translatesAutoresizingMaskIntoConstraints = NO;
    iconWrap.layer.cornerRadius = 22;
    iconWrap.layer.cornerCurve = kCACornerCurveContinuous;
    iconWrap.clipsToBounds = YES;
    iconWrap.backgroundColor = XQAccent();

    UIImageView *icon = [[UIImageView alloc] initWithImage:
                         [UIImage systemImageNamed:@"square.stack.3d.up.fill"]];
    icon.tintColor = UIColor.whiteColor;
    icon.translatesAutoresizingMaskIntoConstraints = NO;
    [iconWrap addSubview:icon];

    UIActivityIndicatorView *spin = [[UIActivityIndicatorView alloc]
                                     initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    spin.color = [UIColor.whiteColor colorWithAlphaComponent:0.6];
    spin.translatesAutoresizingMaskIntoConstraints = NO;
    [spin startAnimating];

    [boot addSubview:iconWrap];
    [boot addSubview:spin];
    [self.view addSubview:boot];

    [NSLayoutConstraint activateConstraints:@[
        [iconWrap.centerXAnchor constraintEqualToAnchor:boot.centerXAnchor],
        [iconWrap.centerYAnchor constraintEqualToAnchor:boot.centerYAnchor constant:-20],
        [iconWrap.widthAnchor constraintEqualToConstant:74],
        [iconWrap.heightAnchor constraintEqualToConstant:74],
        [icon.widthAnchor constraintEqualToConstant:32],
        [icon.heightAnchor constraintEqualToConstant:32],
        [icon.centerXAnchor constraintEqualToAnchor:iconWrap.centerXAnchor],
        [icon.centerYAnchor constraintEqualToAnchor:iconWrap.centerYAnchor],

        [spin.centerXAnchor constraintEqualToAnchor:boot.centerXAnchor],
        [spin.topAnchor constraintEqualToAnchor:iconWrap.bottomAnchor constant:18]
    ]];
}

- (void)removeBoot {
    if (!self.bootGradient) return;
    UIView *boot = [self.view viewWithTag:9901];
    [UIView animateWithDuration:0.2 animations:^{ boot.alpha = 0; } completion:^(BOOL f) {
        [boot removeFromSuperview];
    }];
    self.bootGradient = nil;
}

@end
