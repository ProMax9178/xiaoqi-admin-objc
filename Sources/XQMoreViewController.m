#import "XQMoreViewController.h"
#import <objc/runtime.h>
#import "XQKit.h"
#import "XQStore.h"

static NSString *S(id v) {
    if ([v isKindOfClass:[NSString class]]) return v;
    if (v == nil || v == [NSNull null]) return @"";
    return [v description];
}
static NSInteger I(id v) { return [v isKindOfClass:[NSNumber class]] ? [v integerValue] : 0; }

#pragma mark - 分类标签

@interface XQTagsViewController : UIViewController
@end

@interface XQTagsViewController () <UITextFieldDelegate>
@property (nonatomic, strong) NSMutableArray<NSMutableDictionary *> *list;
@property (nonatomic, strong) UIStackView *stack;
@property (nonatomic, strong) UITextField *addField;
@property (nonatomic) BOOL saving;
@end

@implementation XQTagsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"分类标签";
    self.view.backgroundColor = XQGroupedBG();

    self.navigationItem.leftBarButtonItem =
        [[UIBarButtonItem alloc] initWithTitle:@"关闭" style:UIBarButtonItemStylePlain
                                        target:self action:@selector(close)];
    self.navigationItem.rightBarButtonItem =
        [[UIBarButtonItem alloc] initWithTitle:@"保存" style:UIBarButtonItemStyleDone
                                        target:self action:@selector(save)];

    self.list = [NSMutableArray array];
    for (NSDictionary *t in [XQStore shared].tags) {
        [self.list addObject:[NSMutableDictionary dictionaryWithDictionary:t]];
    }

    UIScrollView *scroll = [[UIScrollView alloc] init];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    scroll.alwaysBounceVertical = YES;
    scroll.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive;
    [self.view addSubview:scroll];

    self.stack = [[UIStackView alloc] init];
    self.stack.axis = UILayoutConstraintAxisVertical;
    self.stack.spacing = 14;
    self.stack.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:self.stack];

    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],

        [self.stack.topAnchor constraintEqualToAnchor:scroll.topAnchor constant:14],
        [self.stack.leadingAnchor constraintEqualToAnchor:scroll.leadingAnchor constant:16],
        [self.stack.trailingAnchor constraintEqualToAnchor:scroll.trailingAnchor constant:-16],
        [self.stack.bottomAnchor constraintEqualToAnchor:scroll.bottomAnchor constant:-28],
        [self.stack.widthAnchor constraintEqualToAnchor:scroll.widthAnchor constant:-32]
    ]];

    [self rebuild];
}

- (void)rebuild {
    for (UIView *v in [self.stack.arrangedSubviews copy]) {
        [self.stack removeArrangedSubview:v];
        [v removeFromSuperview];
    }

    // 新增
    UIStackView *addRow = [[UIStackView alloc] init];
    addRow.axis = UILayoutConstraintAxisHorizontal;
    addRow.spacing = 10;
    addRow.alignment = UIStackViewAlignmentCenter;

    self.addField = [XQField fieldWithPlaceholder:@"新分类名称"];
    self.addField.textColor = UIColor.labelColor;
    self.addField.delegate = self;
    UIButton *add = [UIButton buttonWithType:UIButtonTypeSystem];
    [add setTitle:@"添加" forState:UIControlStateNormal];
    add.titleLabel.font = XQFont(15, UIFontWeightMedium);
    [add addTarget:self action:@selector(addTapped) forControlEvents:UIControlEventTouchUpInside];
    [add setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

    [addRow addArrangedSubview:self.addField];
    [addRow addArrangedSubview:add];
    [self.stack addArrangedSubview:[self card:@"新建分类" content:addRow]];

    // 列表
    UIStackView *rows = [[UIStackView alloc] init];
    rows.axis = UILayoutConstraintAxisVertical;
    rows.spacing = 10;

    for (NSUInteger i = 0; i < self.list.count; i++) {
        NSMutableDictionary *tag = self.list[i];
        BOOL locked = [S(tag[@"value"]) isEqualToString:@"all"];

        UITextField *name = [XQField fieldWithPlaceholder:@"名称"];
        name.text = S(tag[@"name"]);
        name.textColor = UIColor.labelColor;
        name.tag = (NSInteger)i;
        name.delegate = self;
        [name addTarget:self action:@selector(nameChanged:) forControlEvents:UIControlEventEditingChanged];

        UILabel *value = XQLabel(S(tag[@"value"]), [UIFont monospacedSystemFontOfSize:10 weight:UIFontWeightRegular],
                                 UIColor.tertiaryLabelColor);
        [value setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

        UITextField *sort = [XQField fieldWithPlaceholder:@"0"];
        sort.text = [NSString stringWithFormat:@"%ld", (long)I(tag[@"sort"])];
        sort.keyboardType = UIKeyboardTypeNumberPad;
        sort.textAlignment = NSTextAlignmentRight;
        sort.textColor = UIColor.labelColor;
        sort.tag = (NSInteger)i;
        sort.delegate = self;
        [sort addTarget:self action:@selector(sortChanged:) forControlEvents:UIControlEventEditingChanged];
        [sort.widthAnchor constraintEqualToConstant:44].active = YES;

        UIButton *del = [UIButton buttonWithType:UIButtonTypeSystem];
        [del setImage:[UIImage systemImageNamed:@"minus.circle"] forState:UIControlStateNormal];
        del.tintColor = locked ? UIColor.quaternaryLabelColor : UIColor.systemRedColor;
        del.enabled = !locked;
        del.tag = (NSInteger)i;
        [del addTarget:self action:@selector(deleteTapped:) forControlEvents:UIControlEventTouchUpInside];
        [del.widthAnchor constraintEqualToConstant:24].active = YES;

        UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[name, value, sort, del]];
        row.axis = UILayoutConstraintAxisHorizontal;
        row.spacing = 8;
        row.alignment = UIStackViewAlignmentCenter;
        [rows addArrangedSubview:row];
    }

    [self.stack addArrangedSubview:[self card:@"分类" content:rows]];

    UILabel *hint = XQLabel(@"「全部」为系统内置分类，不可删除。修改后点保存生效。",
                            XQFont(11.5, UIFontWeightRegular), UIColor.secondaryLabelColor);
    hint.numberOfLines = 0;
    [self.stack addArrangedSubview:[self card:@"" content:hint]];
}

- (UIView *)card:(NSString *)title content:(UIView *)content {
    UIStackView *inner = [[UIStackView alloc] init];
    inner.axis = UILayoutConstraintAxisVertical;
    inner.spacing = 10;
    if (title.length > 0) {
        [inner addArrangedSubview:XQLabel(title, XQFont(13, UIFontWeightSemibold),
                                          UIColor.secondaryLabelColor)];
    }
    [inner addArrangedSubview:content];
    return XQCard(inner);
}

- (void)nameChanged:(UITextField *)f {
    if (f.tag < 0 || f.tag >= (NSInteger)self.list.count) return;
    self.list[(NSUInteger)f.tag][@"name"] = f.text ?: @"";
}

- (void)sortChanged:(UITextField *)f {
    if (f.tag < 0 || f.tag >= (NSInteger)self.list.count) return;
    self.list[(NSUInteger)f.tag][@"sort"] = @([f.text integerValue]);
}

- (void)deleteTapped:(UIButton *)b {
    if (b.tag < 0 || b.tag >= (NSInteger)self.list.count) return;
    if ([S(self.list[(NSUInteger)b.tag][@"value"]) isEqualToString:@"all"]) return;
    [self.list removeObjectAtIndex:(NSUInteger)b.tag];
    [self rebuild];
}

- (void)addTapped {
    NSString *name = [self.addField.text stringByTrimmingCharactersInSet:
                      [NSCharacterSet whitespaceCharacterSet]];
    if (name.length == 0) return;

    NSInteger stamp = (NSInteger)([[NSDate date] timeIntervalSince1970]) % 100000;
    NSString *value = [NSString stringWithFormat:@"c%ld", (long)stamp];
    NSInteger maxId = 10;
    NSInteger maxSort = 0;
    for (NSDictionary *t in self.list) {
        maxId = MAX(maxId, I(t[@"id"]));
        maxSort = MAX(maxSort, I(t[@"sort"]));
    }
    [self.list addObject:[@{
        @"id": @(maxId + 1),
        @"name": name,
        @"value": value,
        @"sort": @(maxSort + 1)
    } mutableCopy]];
    [self rebuild];
}

- (void)close {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)save {
    if (self.saving) return;
    self.saving = YES;
    __weak typeof(self) weakSelf = self;
    [[XQStore shared] saveTags:self.list completion:^(NSString *err) {
        weakSelf.saving = NO;
        if (err) {
            XQAlert(weakSelf, @"出错了", err);
            return;
        }
        [[XQStore shared] show:@"已保存"];
        [weakSelf dismissViewControllerAnimated:YES completion:nil];
    }];
}

@end

#pragma mark - 站点设置

@interface XQSiteSettingsViewController : UIViewController
@end

@interface XQSiteSettingsViewController () <UITextFieldDelegate>
@property (nonatomic, strong) UITextField *webField;
@property (nonatomic, strong) UITextField *homeField;
@property (nonatomic, strong) UITextField *searchField;
@property (nonatomic, strong) XQRemoteImage *iconView;
@property (nonatomic, strong) UIImage *icon;
@property (nonatomic) BOOL saving;
@end

@implementation XQSiteSettingsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"站点设置";
    self.view.backgroundColor = XQGroupedBG();

    self.navigationItem.leftBarButtonItem =
        [[UIBarButtonItem alloc] initWithTitle:@"关闭" style:UIBarButtonItemStylePlain
                                        target:self action:@selector(close)];
    self.navigationItem.rightBarButtonItem =
        [[UIBarButtonItem alloc] initWithTitle:@"保存" style:UIBarButtonItemStyleDone
                                        target:self action:@selector(save)];

    NSDictionary *settings = [XQStore shared].settings;

    self.webField = [XQField fieldWithPlaceholder:@"小七资源库"];
    self.webField.text = S(settings[@"web_title"]);
    self.homeField = [XQField fieldWithPlaceholder:@"Resource"];
    self.homeField.text = S(settings[@"home_title"]);
    self.searchField = [XQField fieldWithPlaceholder:@"搜索占位文字"];
    self.searchField.text = S(settings[@"search_placeholder"]);

    for (UITextField *f in @[self.webField, self.homeField, self.searchField]) {
        f.textColor = UIColor.labelColor;
        f.delegate = self;
    }

    UIStackView *titleRows = [[UIStackView alloc] init];
    titleRows.axis = UILayoutConstraintAxisVertical;
    titleRows.spacing = 12;
    [titleRows addArrangedSubview:[self row:@"网站标题" control:self.webField]];
    [titleRows addArrangedSubview:[self row:@"首页标题" control:self.homeField]];

    UIStackView *searchRows = [[UIStackView alloc] init];
    searchRows.axis = UILayoutConstraintAxisVertical;
    [searchRows addArrangedSubview:self.searchField];

    self.iconView = [[XQRemoteImage alloc] init];
    self.iconView.corner = 13;
    [self.iconView setURLString:S(settings[@"apple_icon"])];
    [self.iconView.widthAnchor constraintEqualToConstant:58].active = YES;
    [self.iconView.heightAnchor constraintEqualToConstant:58].active = YES;

    UIButton *pick = [UIButton buttonWithType:UIButtonTypeSystem];
    [pick setTitle:@"更换图标" forState:UIControlStateNormal];
    pick.titleLabel.font = XQFont(15, UIFontWeightRegular);
    [pick addTarget:self action:@selector(pickIcon) forControlEvents:UIControlEventTouchUpInside];

    UIStackView *iconRow = [[UIStackView alloc] initWithArrangedSubviews:@[self.iconView, pick, XQSpacer()]];
    iconRow.axis = UILayoutConstraintAxisHorizontal;
    iconRow.spacing = 14;
    iconRow.alignment = UIStackViewAlignmentCenter;

    UILabel *hint = XQLabel(@"保存后前台立即生效。", XQFont(11.5, UIFontWeightRegular),
                            UIColor.secondaryLabelColor);

    UIScrollView *scroll = [[UIScrollView alloc] init];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    scroll.alwaysBounceVertical = YES;
    scroll.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive;
    [self.view addSubview:scroll];

    UIStackView *stack = [[UIStackView alloc] init];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 14;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:stack];

    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],

        [stack.topAnchor constraintEqualToAnchor:scroll.topAnchor constant:14],
        [stack.leadingAnchor constraintEqualToAnchor:scroll.leadingAnchor constant:16],
        [stack.trailingAnchor constraintEqualToAnchor:scroll.trailingAnchor constant:-16],
        [stack.bottomAnchor constraintEqualToAnchor:scroll.bottomAnchor constant:-28],
        [stack.widthAnchor constraintEqualToAnchor:scroll.widthAnchor constant:-32]
    ]];

    [stack addArrangedSubview:[self card:@"标题" content:titleRows]];
    [stack addArrangedSubview:[self card:@"搜索框" content:searchRows]];
    [stack addArrangedSubview:[self card:@"站点图标" content:iconRow]];
    [stack addArrangedSubview:[self card:@"" content:hint]];
}

- (UIView *)row:(NSString *)title control:(UIView *)control {
    UILabel *l = XQLabel(title, XQFont(15, UIFontWeightRegular), UIColor.labelColor);
    l.translatesAutoresizingMaskIntoConstraints = NO;
    [l.widthAnchor constraintEqualToConstant:72].active = YES;
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[l, control]];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.spacing = 10;
    row.alignment = UIStackViewAlignmentCenter;
    return row;
}

- (UIView *)card:(NSString *)title content:(UIView *)content {
    UIStackView *inner = [[UIStackView alloc] init];
    inner.axis = UILayoutConstraintAxisVertical;
    inner.spacing = 10;
    if (title.length > 0) {
        [inner addArrangedSubview:XQLabel(title, XQFont(13, UIFontWeightSemibold),
                                          UIColor.secondaryLabelColor)];
    }
    [inner addArrangedSubview:content];
    return XQCard(inner);
}

- (void)pickIcon {
    __weak typeof(self) weakSelf = self;
    [XQPhotoPicker presentFrom:self limit:1 done:^(NSArray<UIImage *> *images) {
        if (images.count == 0) return;
        weakSelf.icon = images.firstObject;
        weakSelf.iconView.image = images.firstObject;
        weakSelf.iconView.backgroundColor = UIColor.clearColor;
    }];
}

- (void)close {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)save {
    if (self.saving) return;
    self.saving = YES;
    __weak typeof(self) weakSelf = self;
    [[XQStore shared] saveSettingsWebTitle:self.webField.text ?: @""
                                 homeTitle:self.homeField.text ?: @""
                                    search:self.searchField.text ?: @""
                                      icon:self.icon
                                completion:^(NSString *err) {
        weakSelf.saving = NO;
        if (err) {
            XQAlert(weakSelf, @"出错了", err);
            return;
        }
        [[XQStore shared] show:@"已保存"];
        [weakSelf dismissViewControllerAnimated:YES completion:nil];
    }];
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [textField resignFirstResponder];
    return YES;
}

@end

#pragma mark - 修改账号密码

@interface XQAccountViewController : UIViewController
@end

@interface XQAccountViewController () <UITextFieldDelegate>
@property (nonatomic, strong) UITextField *oldUser;
@property (nonatomic, strong) UITextField *oldPass;
@property (nonatomic, strong) UITextField *freshUser;
@property (nonatomic, strong) UITextField *freshPass;
@property (nonatomic, strong) UITextField *confirmPass;
@property (nonatomic) BOOL saving;
@end

@implementation XQAccountViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"账号安全";
    self.view.backgroundColor = XQGroupedBG();

    self.navigationItem.leftBarButtonItem =
        [[UIBarButtonItem alloc] initWithTitle:@"关闭" style:UIBarButtonItemStylePlain
                                        target:self action:@selector(close)];
    self.navigationItem.rightBarButtonItem =
        [[UIBarButtonItem alloc] initWithTitle:@"修改" style:UIBarButtonItemStyleDone
                                        target:self action:@selector(save)];

    self.oldUser = [self plain:@"原账号"];
    self.oldPass = [self secure:@"原密码"];
    self.freshUser = [self plain:@"新账号（不改可留空）"];
    self.freshPass = [self secure:@"新密码（至少 8 位）"];
    self.confirmPass = [self secure:@"确认新密码"];

    UIStackView *cur = [[UIStackView alloc] init];
    cur.axis = UILayoutConstraintAxisVertical;
    cur.spacing = 12;
    [cur addArrangedSubview:self.oldUser];
    [cur addArrangedSubview:self.oldPass];

    UIStackView *fresh = [[UIStackView alloc] init];
    fresh.axis = UILayoutConstraintAxisVertical;
    fresh.spacing = 12;
    [fresh addArrangedSubview:self.freshUser];
    [fresh addArrangedSubview:self.freshPass];
    [fresh addArrangedSubview:self.confirmPass];

    UILabel *hint = XQLabel(@"修改成功后会自动退出，请用新账号重新登录。",
                            XQFont(11.5, UIFontWeightRegular), UIColor.secondaryLabelColor);
    hint.numberOfLines = 0;

    UIScrollView *scroll = [[UIScrollView alloc] init];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    scroll.alwaysBounceVertical = YES;
    scroll.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive;
    [self.view addSubview:scroll];

    UIStackView *stack = [[UIStackView alloc] init];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 14;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:stack];

    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],

        [stack.topAnchor constraintEqualToAnchor:scroll.topAnchor constant:14],
        [stack.leadingAnchor constraintEqualToAnchor:scroll.leadingAnchor constant:16],
        [stack.trailingAnchor constraintEqualToAnchor:scroll.trailingAnchor constant:-16],
        [stack.bottomAnchor constraintEqualToAnchor:scroll.bottomAnchor constant:-28],
        [stack.widthAnchor constraintEqualToAnchor:scroll.widthAnchor constant:-32]
    ]];

    [stack addArrangedSubview:[self card:@"当前凭证" content:cur]];
    [stack addArrangedSubview:[self card:@"新凭证" content:fresh]];
    [stack addArrangedSubview:[self card:@"" content:hint]];
}

- (UITextField *)plain:(NSString *)placeholder {
    UITextField *f = [XQField fieldWithPlaceholder:placeholder];
    f.textColor = UIColor.labelColor;
    f.delegate = self;
    f.borderStyle = UITextBorderStyleRoundedRect;
    return f;
}

- (UITextField *)secure:(NSString *)placeholder {
    UITextField *f = [self plain:placeholder];
    f.secureTextEntry = YES;
    return f;
}

- (UIView *)card:(NSString *)title content:(UIView *)content {
    UIStackView *inner = [[UIStackView alloc] init];
    inner.axis = UILayoutConstraintAxisVertical;
    inner.spacing = 10;
    if (title.length > 0) {
        [inner addArrangedSubview:XQLabel(title, XQFont(13, UIFontWeightSemibold),
                                          UIColor.secondaryLabelColor)];
    }
    [inner addArrangedSubview:content];
    return XQCard(inner);
}

- (void)close {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)save {
    if (self.saving) return;
    NSString *ou = [self.oldUser.text stringByTrimmingCharactersInSet:
                    [NSCharacterSet whitespaceCharacterSet]];
    if (ou.length == 0 || self.oldPass.text.length == 0) {
        XQAlert(self, @"提示", @"请输入原账号和密码");
        return;
    }
    NSString *nu = [self.freshUser.text stringByTrimmingCharactersInSet:
                    [NSCharacterSet whitespaceCharacterSet]];
    NSString *np = self.freshPass.text ?: @"";
    if (nu.length == 0 && np.length == 0) {
        XQAlert(self, @"提示", @"新账号和新密码至少填写一项");
        return;
    }
    if (np.length > 0 && np.length < 8) {
        XQAlert(self, @"提示", @"新密码至少 8 位");
        return;
    }
    if (![np isEqualToString:(self.confirmPass.text ?: @"")]) {
        XQAlert(self, @"提示", @"两次新密码不一致");
        return;
    }

    self.saving = YES;
    __weak typeof(self) weakSelf = self;
    NSString *finalPass = np.length > 0 ? np : self.oldPass.text;
    [[XQStore shared] changeCredentialsOldUser:ou oldPass:self.oldPass.text
                                       newUser:nu newPass:finalPass
                                    completion:^(NSString *err) {
        weakSelf.saving = NO;
        if (err) {
            XQAlert(weakSelf, @"出错了", err);
            return;
        }
        [[XQStore shared] show:@"已修改，请重新登录"];
        [weakSelf dismissViewControllerAnimated:YES completion:^{
            [[XQStore shared] logout:nil];
        }];
    }];
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [textField resignFirstResponder];
    return YES;
}

@end

#pragma mark - 更多

@interface XQMoreViewController ()
@property (nonatomic, strong) UIScrollView *scroll;
@property (nonatomic, strong) UIStackView *stack;
@property (nonatomic, strong) UIRefreshControl *refresh;
@end

@implementation XQMoreViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"更多";
    self.view.backgroundColor = XQGroupedBG();

    self.scroll = [[UIScrollView alloc] init];
    self.scroll.translatesAutoresizingMaskIntoConstraints = NO;
    self.scroll.alwaysBounceVertical = YES;
    [self.view addSubview:self.scroll];

    self.refresh = [[UIRefreshControl alloc] init];
    [self.refresh addTarget:self action:@selector(pullRefresh) forControlEvents:UIControlEventValueChanged];
    [self.scroll addSubview:self.refresh];

    self.stack = [[UIStackView alloc] init];
    self.stack.axis = UILayoutConstraintAxisVertical;
    self.stack.spacing = 14;
    self.stack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.scroll addSubview:self.stack];

    [NSLayoutConstraint activateConstraints:@[
        [self.scroll.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [self.scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.scroll.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],

        [self.stack.topAnchor constraintEqualToAnchor:self.scroll.topAnchor constant:10],
        [self.stack.leadingAnchor constraintEqualToAnchor:self.scroll.leadingAnchor constant:16],
        [self.stack.trailingAnchor constraintEqualToAnchor:self.scroll.trailingAnchor constant:-16],
        [self.stack.bottomAnchor constraintEqualToAnchor:self.scroll.bottomAnchor constant:-24],
        [self.stack.widthAnchor constraintEqualToAnchor:self.scroll.widthAnchor constant:-32]
    ]];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(rebuild)
                                                 name:XQStoreChanged
                                               object:nil];
    [self rebuild];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)rebuild {
    for (UIView *v in [self.stack.arrangedSubviews copy]) {
        [self.stack removeArrangedSubview:v];
        [v removeFromSuperview];
    }

    XQStore *store = [XQStore shared];

    [self.stack addArrangedSubview:[self profileCard]];
    [self.stack addArrangedSubview:[self manageCard]];
    [self.stack addArrangedSubview:[self dataCard]];
    [self.stack addArrangedSubview:[self logoutCard]];

    UILabel *a = XQLabel(@"小七后台 1.0.0", XQFont(11, UIFontWeightRegular), UIColor.tertiaryLabelColor);
    UILabel *b = XQLabel(@"6778.top · 原生管理端", XQFont(11, UIFontWeightRegular), UIColor.tertiaryLabelColor);
    a.textAlignment = NSTextAlignmentCenter;
    b.textAlignment = NSTextAlignmentCenter;
    UIStackView *foot = [[UIStackView alloc] initWithArrangedSubviews:@[a, b]];
    foot.axis = UILayoutConstraintAxisVertical;
    foot.spacing = 4;
    [foot setLayoutMarginsRelativeArrangement:YES];
    foot.layoutMargins = UIEdgeInsetsMake(8, 0, 0, 0);
    [self.stack addArrangedSubview:foot];
    (void)store;
}

- (UIView *)sectionCard:(NSString *)title content:(UIView *)content {
    UIStackView *inner = [[UIStackView alloc] init];
    inner.axis = UILayoutConstraintAxisVertical;
    inner.spacing = 10;
    if (title.length > 0) {
        [inner addArrangedSubview:XQLabel(title, XQFont(13, UIFontWeightSemibold),
                                          UIColor.secondaryLabelColor)];
    }
    [inner addArrangedSubview:content];
    return XQCard(inner);
}

- (UIView *)profileCard {
    XQStore *store = [XQStore shared];
    XQRemoteImage *icon = [[XQRemoteImage alloc] init];
    icon.corner = 16;
    [icon setURLString:S(store.settings[@"apple_icon"])];
    [icon.widthAnchor constraintEqualToConstant:60].active = YES;
    [icon.heightAnchor constraintEqualToConstant:60].active = YES;
    icon.layer.borderWidth = 1;
    icon.layer.borderColor = [UIColor.labelColor colorWithAlphaComponent:0.06].CGColor;

    NSString *title = S(store.settings[@"web_title"]);
    if (title.length == 0) title = @"小七资源库";
    UILabel *t = XQLabel(title, XQFont(17, UIFontWeightSemibold), UIColor.labelColor);
    UILabel *s = XQLabel(@"api.php · 已登录", XQFont(12, UIFontWeightRegular), UIColor.secondaryLabelColor);
    UIStackView *col = [[UIStackView alloc] initWithArrangedSubviews:@[t, s]];
    col.axis = UILayoutConstraintAxisVertical;
    col.spacing = 4;

    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[icon, col, XQSpacer()]];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.spacing = 14;
    row.alignment = UIStackViewAlignmentCenter;

    UIView *card = XQCard(row);
    card.layer.cornerRadius = 18;
    return card;
}

- (UIView *)manageCard {
    UIStackView *col = [[UIStackView alloc] init];
    col.axis = UILayoutConstraintAxisVertical;
    col.spacing = 8;

    XQStore *store = [XQStore shared];
    NSInteger tagCount = (NSInteger)[store tagsWithoutAll].count;
    NSString *webTitle = S(store.settings[@"web_title"]);
    if (webTitle.length == 0) webTitle = @"未设置";

    [col addArrangedSubview:[self manageRow:@"分类标签"
                                   subtitle:[NSString stringWithFormat:@"%ld 个分类", (long)tagCount]
                                      color:[UIColor colorWithRed:0.96 green:0.55 blue:0.25 alpha:1]
                                     action:@selector(openTags)]];
    [col addArrangedSubview:XQDivider()];
    [col addArrangedSubview:[self manageRow:@"站点设置"
                                   subtitle:webTitle
                                      color:[UIColor colorWithRed:0.29 green:0.40 blue:0.96 alpha:1]
                                     action:@selector(openSite)]];
    [col addArrangedSubview:XQDivider()];
    [col addArrangedSubview:[self manageRow:@"修改账号密码"
                                   subtitle:@"登录凭证"
                                      color:[UIColor colorWithRed:0.20 green:0.75 blue:0.55 alpha:1]
                                     action:@selector(openAccount)]];

    return [self sectionCard:@"管理" content:col];
}

- (UIView *)manageRow:(NSString *)title subtitle:(NSString *)subtitle color:(UIColor *)color action:(SEL)action {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    b.translatesAutoresizingMaskIntoConstraints = NO;

    UIView *badge = [[UIView alloc] init];
    badge.backgroundColor = [color colorWithAlphaComponent:0.16];
    badge.layer.cornerRadius = 9;
    badge.layer.cornerCurve = kCACornerCurveContinuous;
    badge.translatesAutoresizingMaskIntoConstraints = NO;
    [badge.widthAnchor constraintEqualToConstant:30].active = YES;
    [badge.heightAnchor constraintEqualToConstant:30].active = YES;

    UILabel *dot = XQLabel(@"•", XQFont(20, UIFontWeightBold), color);
    dot.textAlignment = NSTextAlignmentCenter;
    dot.translatesAutoresizingMaskIntoConstraints = NO;
    [badge addSubview:dot];
    [NSLayoutConstraint activateConstraints:@[
        [dot.centerXAnchor constraintEqualToAnchor:badge.centerXAnchor],
        [dot.centerYAnchor constraintEqualToAnchor:badge.centerYAnchor]
    ]];

    UILabel *t = XQLabel(title, XQFont(14.5, UIFontWeightMedium), UIColor.labelColor);
    UILabel *s = XQLabel(subtitle, XQFont(11.5, UIFontWeightRegular), UIColor.secondaryLabelColor);
    s.lineBreakMode = NSLineBreakByTruncatingTail;
    UIStackView *col = [[UIStackView alloc] initWithArrangedSubviews:@[t, s]];
    col.axis = UILayoutConstraintAxisVertical;
    col.spacing = 2;
    col.translatesAutoresizingMaskIntoConstraints = NO;
    col.userInteractionEnabled = NO;

    UIImageView *chev = [[UIImageView alloc] initWithImage:
                         [[UIImage systemImageNamed:@"chevron.right"]
                          imageWithConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:12
                                                                                                weight:UIImageSymbolWeightSemibold]]];
    chev.tintColor = UIColor.quaternaryLabelColor;
    chev.translatesAutoresizingMaskIntoConstraints = NO;
    [chev setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

    badge.userInteractionEnabled = NO;
    chev.userInteractionEnabled = NO;
    [b addSubview:badge];
    [b addSubview:col];
    [b addSubview:chev];

    [NSLayoutConstraint activateConstraints:@[
        [badge.leadingAnchor constraintEqualToAnchor:b.leadingAnchor],
        [badge.centerYAnchor constraintEqualToAnchor:b.centerYAnchor],
        [col.leadingAnchor constraintEqualToAnchor:badge.trailingAnchor constant:12],
        [col.topAnchor constraintEqualToAnchor:b.topAnchor constant:6],
        [col.bottomAnchor constraintEqualToAnchor:b.bottomAnchor constant:-6],
        [chev.leadingAnchor constraintEqualToAnchor:col.trailingAnchor constant:8],
        [chev.trailingAnchor constraintEqualToAnchor:b.trailingAnchor],
        [chev.centerYAnchor constraintEqualToAnchor:b.centerYAnchor],
        [b.heightAnchor constraintGreaterThanOrEqualToConstant:42]
    ]];

    [b addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return b;
}

- (UIView *)dataCard {
    XQStore *store = [XQStore shared];
    UIStackView *col = [[UIStackView alloc] init];
    col.axis = UILayoutConstraintAxisVertical;
    col.spacing = 8;

    [col addArrangedSubview:[self statRow:@"资源总数"
                                    value:[NSString stringWithFormat:@"%lu", (unsigned long)store.apps.count]]];
    [col addArrangedSubview:XQDivider()];
    [col addArrangedSubview:[self statRow:@"轮播图"
                                    value:[NSString stringWithFormat:@"%lu", (unsigned long)store.carousel.count]]];
    [col addArrangedSubview:XQDivider()];
    [col addArrangedSubview:[self statRow:@"累计访问"
                                    value:[NSString stringWithFormat:@"%ld", (long)I(store.stats[@"total_visits"])]]];
    [col addArrangedSubview:XQDivider()];
    [col addArrangedSubview:[self statRow:@"累计下载"
                                    value:[NSString stringWithFormat:@"%ld", (long)I(store.stats[@"total_downloads"])]]];

    return [self sectionCard:@"数据" content:col];
}

- (UIView *)statRow:(NSString *)key value:(NSString *)value {
    UILabel *k = XQLabel(key, XQFont(13.5, UIFontWeightRegular), UIColor.labelColor);
    UILabel *v = XQLabel(value, XQFont(13.5, UIFontWeightSemibold), UIColor.secondaryLabelColor);
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[k, XQSpacer(), v]];
    row.axis = UILayoutConstraintAxisHorizontal;
    [row setLayoutMarginsRelativeArrangement:YES];
    row.layoutMargins = UIEdgeInsetsMake(3, 0, 3, 0);
    return row;
}

- (UIView *)logoutCard {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:@"退出登录" forState:UIControlStateNormal];
    [b setImage:[UIImage systemImageNamed:@"rectangle.portrait.and.arrow.right"] forState:UIControlStateNormal];
    b.tintColor = UIColor.systemRedColor;
    b.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
    b.titleLabel.font = XQFont(14, UIFontWeightRegular);
    b.imageEdgeInsets = UIEdgeInsetsMake(0, 0, 0, 8);
    b.translatesAutoresizingMaskIntoConstraints = NO;
    [b.heightAnchor constraintEqualToConstant:32].active = YES;
    [b addTarget:self action:@selector(confirmLogout) forControlEvents:UIControlEventTouchUpInside];
    return XQCard(b);
}

#pragma mark - 动作

- (void)openTags {
    XQTagsViewController *vc = [XQTagsViewController new];
    [self presentSheet:vc];
}

- (void)openSite {
    XQSiteSettingsViewController *vc = [XQSiteSettingsViewController new];
    [self presentSheet:vc];
}

- (void)openAccount {
    XQAccountViewController *vc = [XQAccountViewController new];
    [self presentSheet:vc];
}

- (void)presentSheet:(UIViewController *)vc {
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    [self presentViewController:nav animated:YES completion:nil];
}

- (void)pullRefresh {
    XQStore *store = [XQStore shared];
    [store reloadAll:^(NSString *err) {
        [self.refresh endRefreshing];
        if (err) {
            [store handle:[NSError errorWithDomain:@"XQ" code:0
                                        userInfo:@{NSLocalizedDescriptionKey: err}]];
        }
    }];
}

- (void)confirmLogout {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"退出登录"
                                                              message:@"退出后需要重新输入账号、密码和验证码。"
                                                       preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"退出" style:UIAlertActionStyleDestructive
                                       handler:^(UIAlertAction *act) {
        [[XQStore shared] logout:nil];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

@end
