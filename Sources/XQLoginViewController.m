#import "XQLoginViewController.h"
#import "XQAPI.h"
#import "XQKit.h"
#import "XQStore.h"

@interface XQLoginViewController () <UITextFieldDelegate>
@property (nonatomic, strong) UITextField *userField;
@property (nonatomic, strong) UITextField *passField;
@property (nonatomic, strong) UITextField *captchaField;
@property (nonatomic, strong) UIImageView *captchaView;
@property (nonatomic, strong) UIActivityIndicatorView *captchaSpinner;
@property (nonatomic, strong) UILabel *captchaHint;
@property (nonatomic, strong) UILabel *errorLabel;
@property (nonatomic, strong) UIButton *loginButton;
@property (nonatomic, strong) UIActivityIndicatorView *loginSpinner;
@property (nonatomic) BOOL submitting;
@property (nonatomic, strong) CAGradientLayer *gradientLayer;
@end

@implementation XQLoginViewController

- (void)viewDidLoad {
    [super viewDidLoad];

    CAGradientLayer *grad = [CAGradientLayer layer];
    grad.colors = @[(id)[UIColor colorWithRed:0.07 green:0.09 blue:0.16 alpha:1].CGColor,
                    (id)[UIColor colorWithRed:0.13 green:0.15 blue:0.28 alpha:1].CGColor];
    grad.startPoint = CGPointMake(0.5, 0);
    grad.endPoint = CGPointMake(0.5, 1);
    grad.frame = [UIScreen mainScreen].bounds;
    [self.view.layer insertSublayer:grad atIndex:0];
    self.gradientLayer = grad;

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self
                                                                         action:@selector(endEditing)];
    tap.cancelsTouchesInView = NO;
    [self.view addGestureRecognizer:tap];

    UIScrollView *scroll = [[UIScrollView alloc] init];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    scroll.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive;
    scroll.alwaysBounceVertical = YES;
    [self.view addSubview:scroll];

    UIStackView *stack = [[UIStackView alloc] init];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 26;
    stack.alignment = UIStackViewAlignmentFill;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:stack];

    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],

        [stack.topAnchor constraintEqualToAnchor:scroll.topAnchor constant:44],
        [stack.leadingAnchor constraintEqualToAnchor:scroll.leadingAnchor constant:24],
        [stack.trailingAnchor constraintEqualToAnchor:scroll.trailingAnchor constant:-24],
        [stack.bottomAnchor constraintEqualToAnchor:scroll.bottomAnchor constant:-30],
        [stack.widthAnchor constraintEqualToAnchor:scroll.widthAnchor constant:-48]
    ]];

    [stack addArrangedSubview:[self headerView]];
    [stack addArrangedSubview:[self formView]];
    [stack addArrangedSubview:[self footerView]];

    NSString *saved = [[NSUserDefaults standardUserDefaults] stringForKey:@"xq.user"];
    if (saved.length > 0) self.userField.text = saved;

    [self loadCaptcha];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    self.gradientLayer.frame = self.view.bounds;
}

- (void)endEditing {
    [self.view endEditing:YES];
}

#pragma mark - 顶部

- (UIView *)headerView {
    UIView *box = [[UIView alloc] init];

    UIView *iconWrap = [[UIView alloc] init];
    iconWrap.translatesAutoresizingMaskIntoConstraints = NO;
    iconWrap.layer.cornerRadius = 22;
    iconWrap.layer.cornerCurve = kCACornerCurveContinuous;
    iconWrap.clipsToBounds = YES;
    CAGradientLayer *g = [CAGradientLayer layer];
    g.colors = @[(id)XQAccent().CGColor,
                 (id)[XQAccent() colorWithAlphaComponent:0.55].CGColor];
    g.startPoint = CGPointMake(0, 0);
    g.endPoint = CGPointMake(1, 1);
    g.frame = CGRectMake(0, 0, 74, 74);
    [iconWrap.layer addSublayer:g];

    UIImageView *icon = [[UIImageView alloc] initWithImage:
                         [UIImage systemImageNamed:@"square.stack.3d.up.fill"]];
    icon.tintColor = UIColor.whiteColor;
    icon.contentMode = UIViewContentModeScaleAspectFit;
    icon.translatesAutoresizingMaskIntoConstraints = NO;
    [iconWrap addSubview:icon];

    UILabel *title = XQLabel(@"小七后台", XQFont(26, UIFontWeightBold), UIColor.whiteColor);
    title.textAlignment = NSTextAlignmentCenter;
    UILabel *sub = XQLabel(@"6778.top 资源站管理", XQFont(13, UIFontWeightRegular),
                           [UIColor.whiteColor colorWithAlphaComponent:0.55]);
    sub.textAlignment = NSTextAlignmentCenter;

    UIStackView *v = [[UIStackView alloc] initWithArrangedSubviews:@[iconWrap, title, sub]];
    v.axis = UILayoutConstraintAxisVertical;
    v.alignment = UIStackViewAlignmentCenter;
    v.spacing = 12;
    v.translatesAutoresizingMaskIntoConstraints = NO;
    [box addSubview:v];

    [NSLayoutConstraint activateConstraints:@[
        [iconWrap.widthAnchor constraintEqualToConstant:74],
        [iconWrap.heightAnchor constraintEqualToConstant:74],
        [icon.widthAnchor constraintEqualToConstant:32],
        [icon.heightAnchor constraintEqualToConstant:32],
        [icon.centerXAnchor constraintEqualToAnchor:iconWrap.centerXAnchor],
        [icon.centerYAnchor constraintEqualToAnchor:iconWrap.centerYAnchor],

        [v.topAnchor constraintEqualToAnchor:box.topAnchor],
        [v.leadingAnchor constraintEqualToAnchor:box.leadingAnchor],
        [v.trailingAnchor constraintEqualToAnchor:box.trailingAnchor],
        [v.bottomAnchor constraintEqualToAnchor:box.bottomAnchor]
    ]];
    return box;
}

#pragma mark - 表单

- (UIView *)formView {
    UIStackView *stack = [[UIStackView alloc] init];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 14;

    self.userField = [XQField fieldWithPlaceholder:@"管理员账号"];
    self.userField.textColor = UIColor.whiteColor;
    self.userField.tintColor = XQAccent();
    self.userField.returnKeyType = UIReturnKeyNext;
    self.userField.delegate = self;
    self.userField.attributedPlaceholder =
        [[NSAttributedString alloc] initWithString:@"管理员账号"
                                        attributes:@{NSForegroundColorAttributeName:
                                                         [UIColor.whiteColor colorWithAlphaComponent:0.35]}];
    [stack addArrangedSubview:[self boxWithIcon:@"person.fill" content:self.userField]];

    self.passField = [XQField fieldWithPlaceholder:@"密码"];
    self.passField.secureTextEntry = YES;
    self.passField.textColor = UIColor.whiteColor;
    self.passField.tintColor = XQAccent();
    self.passField.returnKeyType = UIReturnKeyNext;
    self.passField.delegate = self;
    self.passField.attributedPlaceholder =
        [[NSAttributedString alloc] initWithString:@"密码"
                                        attributes:@{NSForegroundColorAttributeName:
                                                         [UIColor.whiteColor colorWithAlphaComponent:0.35]}];
    [stack addArrangedSubview:[self boxWithIcon:@"lock.fill" content:self.passField]];

    self.captchaField = [XQField fieldWithPlaceholder:@"验证码"];
    self.captchaField.textColor = UIColor.whiteColor;
    self.captchaField.tintColor = XQAccent();
    self.captchaField.autocapitalizationType = UITextAutocapitalizationTypeAllCharacters;
    self.captchaField.returnKeyType = UIReturnKeyGo;
    self.captchaField.delegate = self;
    self.captchaField.attributedPlaceholder =
        [[NSAttributedString alloc] initWithString:@"验证码"
                                        attributes:@{NSForegroundColorAttributeName:
                                                         [UIColor.whiteColor colorWithAlphaComponent:0.35]}];

    UIView *captchaBox = [self captchaBoxView];
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:
                        @[[self boxWithIcon:@"checkmark.shield.fill" content:self.captchaField], captchaBox]];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.spacing = 12;
    row.alignment = UIStackViewAlignmentFill;
    [captchaBox.widthAnchor constraintEqualToConstant:118].active = YES;
    [captchaBox.heightAnchor constraintEqualToConstant:50].active = YES;
    [stack addArrangedSubview:row];

    self.errorLabel = XQLabel(@"", XQFont(13, UIFontWeightRegular),
                              [UIColor colorWithRed:1 green:0.42 blue:0.42 alpha:1]);
    self.errorLabel.numberOfLines = 0;
    self.errorLabel.hidden = YES;
    [stack addArrangedSubview:self.errorLabel];

    self.loginButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.loginButton.backgroundColor = XQAccent();
    [self.loginButton setTitle:@"登 录" forState:UIControlStateNormal];
    [self.loginButton setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    self.loginButton.titleLabel.font = XQFont(16, UIFontWeightSemibold);
    self.loginButton.layer.cornerRadius = 14;
    self.loginButton.layer.cornerCurve = kCACornerCurveContinuous;
    self.loginButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.loginButton.heightAnchor constraintEqualToConstant:50].active = YES;
    [self.loginButton addTarget:self action:@selector(submit) forControlEvents:UIControlEventTouchUpInside];
    [stack addArrangedSubview:self.loginButton];

    self.loginSpinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    self.loginSpinner.color = UIColor.whiteColor;
    self.loginSpinner.hidesWhenStopped = YES;
    self.loginSpinner.translatesAutoresizingMaskIntoConstraints = NO;
    [self.loginButton addSubview:self.loginSpinner];
    [NSLayoutConstraint activateConstraints:@[
        [self.loginSpinner.centerXAnchor constraintEqualToAnchor:self.loginButton.centerXAnchor],
        [self.loginSpinner.centerYAnchor constraintEqualToAnchor:self.loginButton.centerYAnchor]
    ]];

    UIStackView *wrap = [[UIStackView alloc] initWithArrangedSubviews:@[stack]];
    wrap.axis = UILayoutConstraintAxisVertical;
    return wrap;
}

- (UIView *)boxWithIcon:(NSString *)iconName content:(UIView *)content {
    UIView *box = [[UIView alloc] init];
    box.backgroundColor = [UIColor.whiteColor colorWithAlphaComponent:0.07];
    box.layer.cornerRadius = 14;
    box.layer.cornerCurve = kCACornerCurveContinuous;
    box.layer.borderWidth = 1;
    box.layer.borderColor = [UIColor.whiteColor colorWithAlphaComponent:0.08].CGColor;
    box.translatesAutoresizingMaskIntoConstraints = NO;
    [box.heightAnchor constraintEqualToConstant:50].active = YES;

    UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:iconName]];
    icon.tintColor = [UIColor.whiteColor colorWithAlphaComponent:0.45];
    icon.contentMode = UIViewContentModeScaleAspectFit;
    icon.translatesAutoresizingMaskIntoConstraints = NO;
    [box addSubview:icon];
    [box addSubview:content];

    [NSLayoutConstraint activateConstraints:@[
        [icon.leadingAnchor constraintEqualToAnchor:box.leadingAnchor constant:14],
        [icon.centerYAnchor constraintEqualToAnchor:box.centerYAnchor],
        [icon.widthAnchor constraintEqualToConstant:18],
        [icon.heightAnchor constraintEqualToConstant:18],

        [content.leadingAnchor constraintEqualToAnchor:icon.trailingAnchor constant:10],
        [content.trailingAnchor constraintEqualToAnchor:box.trailingAnchor constant:-12],
        [content.centerYAnchor constraintEqualToAnchor:box.centerYAnchor]
    ]];
    return box;
}

- (UIView *)captchaBoxView {
    UIView *box = [[UIView alloc] init];
    box.backgroundColor = [UIColor.whiteColor colorWithAlphaComponent:0.9];
    box.layer.cornerRadius = 14;
    box.layer.cornerCurve = kCACornerCurveContinuous;
    box.translatesAutoresizingMaskIntoConstraints = NO;

    self.captchaView = [[UIImageView alloc] init];
    self.captchaView.contentMode = UIViewContentModeScaleAspectFit;
    self.captchaView.translatesAutoresizingMaskIntoConstraints = NO;
    [box addSubview:self.captchaView];

    self.captchaSpinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    self.captchaSpinner.hidesWhenStopped = YES;
    self.captchaSpinner.translatesAutoresizingMaskIntoConstraints = NO;
    [box addSubview:self.captchaSpinner];

    self.captchaHint = XQLabel(@"点击刷新", XQFont(9, UIFontWeightRegular), UIColor.grayColor);
    self.captchaHint.textAlignment = NSTextAlignmentCenter;
    self.captchaHint.translatesAutoresizingMaskIntoConstraints = NO;
    [box addSubview:self.captchaHint];

    [NSLayoutConstraint activateConstraints:@[
        [self.captchaView.leadingAnchor constraintEqualToAnchor:box.leadingAnchor constant:7],
        [self.captchaView.trailingAnchor constraintEqualToAnchor:box.trailingAnchor constant:-7],
        [self.captchaView.topAnchor constraintEqualToAnchor:box.topAnchor constant:6],
        [self.captchaView.bottomAnchor constraintEqualToAnchor:box.bottomAnchor constant:-6],

        [self.captchaSpinner.centerXAnchor constraintEqualToAnchor:box.centerXAnchor],
        [self.captchaSpinner.centerYAnchor constraintEqualToAnchor:box.centerYAnchor],

        [self.captchaHint.centerXAnchor constraintEqualToAnchor:box.centerXAnchor],
        [self.captchaHint.centerYAnchor constraintEqualToAnchor:box.centerYAnchor]
    ]];

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(loadCaptcha)];
    [box addGestureRecognizer:tap];
    box.userInteractionEnabled = YES;
    return box;
}

- (UIView *)footerView {
    UILabel *a = XQLabel(@"未签名版 · 仅本机使用", XQFont(11, UIFontWeightRegular),
                         [UIColor.whiteColor colorWithAlphaComponent:0.3]);
    UILabel *b = XQLabel(@"api.php · 原生客户端", XQFont(10, UIFontWeightRegular),
                         [UIColor.whiteColor colorWithAlphaComponent:0.3]);
    a.textAlignment = NSTextAlignmentCenter;
    b.textAlignment = NSTextAlignmentCenter;
    UIStackView *v = [[UIStackView alloc] initWithArrangedSubviews:@[a, b]];
    v.axis = UILayoutConstraintAxisVertical;
    v.spacing = 6;
    return v;
}

#pragma mark - 动作

- (void)loadCaptcha {
    [self.captchaSpinner startAnimating];
    self.captchaHint.hidden = YES;
    __weak typeof(self) weakSelf = self;
    [[XQAPI shared] captchaImage:^(NSData *data) {
        [weakSelf.captchaSpinner stopAnimating];
        if (data.length > 0) {
            weakSelf.captchaView.image = [UIImage imageWithData:data];
            weakSelf.captchaHint.hidden = YES;
        } else {
            weakSelf.captchaView.image = nil;
            weakSelf.captchaHint.hidden = NO;
        }
    }];
}

- (void)submit {
    if (self.submitting) return;
    self.errorLabel.hidden = YES;

    NSString *u = [self trim:self.userField.text];
    NSString *p = self.passField.text ?: @"";
    NSString *c = [self trim:self.captchaField.text];

    if (u.length == 0 || p.length == 0) { [self fail:@"请输入账号和密码"]; return; }
    if (c.length == 0) { [self fail:@"请输入验证码"]; return; }

    self.submitting = YES;
    [self.loginButton setTitle:@"" forState:UIControlStateNormal];
    [self.loginSpinner startAnimating];
    self.loginButton.alpha = 0.7;

    __weak typeof(self) weakSelf = self;
    [[XQStore shared] loginUser:u password:p captcha:c completion:^(NSString *err) {
        weakSelf.submitting = NO;
        [weakSelf.loginSpinner stopAnimating];
        [weakSelf.loginButton setTitle:@"登 录" forState:UIControlStateNormal];
        weakSelf.loginButton.alpha = 1;
        if (err) {
            [weakSelf fail:err];
            weakSelf.captchaField.text = @"";
            [weakSelf loadCaptcha];
            UINotificationFeedbackGenerator *g = [UINotificationFeedbackGenerator new];
            [g notificationOccurred:UINotificationFeedbackTypeError];
            return;
        }
        [[NSUserDefaults standardUserDefaults] setObject:u forKey:@"xq.user"];
        UINotificationFeedbackGenerator *g = [UINotificationFeedbackGenerator new];
        [g notificationOccurred:UINotificationFeedbackTypeSuccess];
    }];
}

- (void)fail:(NSString *)text {
    self.errorLabel.text = text;
    self.errorLabel.hidden = NO;
}

- (NSString *)trim:(NSString *)s {
    return [s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]] ?: @"";
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    if (textField == self.userField) [self.passField becomeFirstResponder];
    else if (textField == self.passField) [self.captchaField becomeFirstResponder];
    else [self submit];
    return YES;
}

@end
