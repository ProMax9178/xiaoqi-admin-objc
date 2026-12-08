#import "XQAppEditViewController.h"
#import <objc/runtime.h>
#import "XQKit.h"
#import "XQStore.h"

static NSString *S(id v) {
    if ([v isKindOfClass:[NSString class]]) return v;
    if (v == nil || v == [NSNull null]) return @"";
    return [v description];
}
static NSInteger I(id v) { return [v isKindOfClass:[NSNumber class]] ? [v integerValue] : 0; }
static BOOL B(id v) { return [v isKindOfClass:[NSNumber class]] ? [v boolValue] : NO; }

#pragma mark - 带占位的多行输入

@interface XQTextView : UIView <UITextViewDelegate>
- (instancetype)initWithPlaceholder:(NSString *)placeholder height:(CGFloat)height;
@property (nonatomic, strong) UITextView *textView;
@property (nonatomic, strong) UILabel *placeholderLabel;
- (void)setText:(NSString *)text;
- (NSString *)text;
@end

@implementation XQTextView

- (instancetype)initWithPlaceholder:(NSString *)placeholder height:(CGFloat)height {
    if ((self = [super init])) {
        self.backgroundColor = [UIColor tertiarySystemFillColor];
        self.layer.cornerRadius = 10;
        self.layer.cornerCurve = kCACornerCurveContinuous;
        self.translatesAutoresizingMaskIntoConstraints = NO;

        _textView = [[UITextView alloc] init];
        _textView.backgroundColor = UIColor.clearColor;
        _textView.font = XQFont(15, UIFontWeightRegular);
        _textView.translatesAutoresizingMaskIntoConstraints = NO;
        _textView.textContainerInset = UIEdgeInsetsMake(8, 6, 8, 6);
        [self addSubview:_textView];

        _placeholderLabel = XQLabel(placeholder, XQFont(15, UIFontWeightRegular),
                                    UIColor.placeholderTextColor);
        _placeholderLabel.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_placeholderLabel];

        [NSLayoutConstraint activateConstraints:@[
            [self.heightAnchor constraintEqualToConstant:height],
            [_textView.topAnchor constraintEqualToAnchor:self.topAnchor constant:2],
            [_textView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:2],
            [_textView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-2],
            [_textView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-2],
            [_placeholderLabel.topAnchor constraintEqualToAnchor:self.topAnchor constant:10],
            [_placeholderLabel.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:11]
        ]];

        _textView.delegate = self;
    }
    return self;
}

- (void)textViewDidChange:(UITextView *)textView {
    self.placeholderLabel.hidden = textView.text.length > 0;
}

- (void)setText:(NSString *)text {
    self.textView.text = text ?: @"";
    self.placeholderLabel.hidden = self.textView.text.length > 0;
}

- (NSString *)text {
    return self.textView.text ?: @"";
}

@end

#pragma mark - 编辑页

@interface XQAppEditViewController () <UITextFieldDelegate>
@property (nonatomic, strong) NSMutableDictionary *item;
@property (nonatomic) BOOL isNew;

@property (nonatomic, strong) UITextField *nameField;
@property (nonatomic, strong) UIButton *tagButton;
@property (nonatomic, strong) XQTextView *descView;
@property (nonatomic, strong) UITextField *systemField;
@property (nonatomic, strong) UITextField *downloadField;
@property (nonatomic, strong) XQTextView *detailView;
@property (nonatomic, strong) UITextField *sortField;
@property (nonatomic, strong) UISwitch *topSwitch;
@property (nonatomic, strong) UISwitch *trackSwitch;

@property (nonatomic, strong) XQRemoteImage *iconView;
@property (nonatomic, strong) UIImage *iconImage;
@property (nonatomic, strong) UIScrollView *shotScroll;
@property (nonatomic, strong) UIStackView *shotStack;

@property (nonatomic, strong) NSMutableArray<NSString *> *keptShots;
@property (nonatomic, strong) NSMutableArray<UIImage *> *addedShots;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@end

@implementation XQAppEditViewController

- (instancetype)initWithItem:(NSDictionary *)item isNew:(BOOL)isNew {
    if ((self = [super init])) {
        _isNew = isNew;
        _item = [NSMutableDictionary dictionaryWithDictionary:item ?: @{}];
        _keptShots = [NSMutableArray array];
        id shots = _item[@"screenshots"];
        if ([shots isKindOfClass:[NSArray class]]) {
            for (id p in (NSArray *)shots) {
                if ([p isKindOfClass:[NSString class]]) [_keptShots addObject:p];
            }
        }
        _addedShots = [NSMutableArray array];
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = self.isNew ? @"新增资源" : @"编辑资源";
    self.view.backgroundColor = XQGroupedBG();

    self.navigationItem.leftBarButtonItem =
        [[UIBarButtonItem alloc] initWithTitle:@"取消" style:UIBarButtonItemStylePlain
                                        target:self action:@selector(cancelTapped)];

    self.spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    self.spinner.hidesWhenStopped = YES;
    self.navigationItem.rightBarButtonItem =
        [[UIBarButtonItem alloc] initWithTitle:@"保存" style:UIBarButtonItemStyleDone
                                        target:self action:@selector(saveTapped)];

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

    [stack addArrangedSubview:[self basicCard]];
    [stack addArrangedSubview:[self detailCard]];
    [stack addArrangedSubview:[self displayCard]];
    [stack addArrangedSubview:[self iconCard]];
    [stack addArrangedSubview:[self shotsCard]];
    if (!self.isNew) [stack addArrangedSubview:[self deleteCard]];

    [self refreshShots];
}

#pragma mark - 小工具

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

- (UIView *)rowWithTitle:(NSString *)title control:(UIView *)control {
    UILabel *l = XQLabel(title, XQFont(15, UIFontWeightRegular), UIColor.labelColor);
    l.translatesAutoresizingMaskIntoConstraints = NO;
    [l.widthAnchor constraintEqualToConstant:78].active = YES;
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[l, control]];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.spacing = 10;
    row.alignment = UIStackViewAlignmentCenter;
    return row;
}

- (UITextField *)field:(NSString *)text placeholder:(NSString *)placeholder {
    UITextField *f = [XQField fieldWithPlaceholder:placeholder];
    f.text = text;
    f.textColor = UIColor.labelColor;
    f.returnKeyType = UIReturnKeyNext;
    f.delegate = self;
    return f;
}

- (UIView *)line {
    UIView *v = [[UIView alloc] init];
    v.backgroundColor = [UIColor separatorColor];
    v.translatesAutoresizingMaskIntoConstraints = NO;
    [v.heightAnchor constraintEqualToConstant:0.5].active = YES;
    return v;
}

#pragma mark - 各卡片

- (UIView *)basicCard {
    UIStackView *col = [[UIStackView alloc] init];
    col.axis = UILayoutConstraintAxisVertical;
    col.spacing = 12;

    self.nameField = [self field:S(self.item[@"name"]) placeholder:@"名称"];
    [col addArrangedSubview:[self rowWithTitle:@"名称" control:self.nameField]];
    [col addArrangedSubview:[self line]];

    self.tagButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.tagButton setTitleColor:UIColor.labelColor forState:UIControlStateNormal];
    self.tagButton.titleLabel.font = XQFont(15, UIFontWeightRegular);
    self.tagButton.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
    [self.tagButton addTarget:self action:@selector(pickTag) forControlEvents:UIControlEventTouchUpInside];
    [self updateTagButton];
    UIImageView *chev = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.up.chevron.down"]];
    chev.tintColor = UIColor.tertiaryLabelColor;
    chev.contentMode = UIViewContentModeScaleAspectFit;
    chev.translatesAutoresizingMaskIntoConstraints = NO;
    [chev.widthAnchor constraintEqualToConstant:12].active = YES;
    [chev.heightAnchor constraintEqualToConstant:12].active = YES;
    UIStackView *tagRow = [[UIStackView alloc] initWithArrangedSubviews:@[self.tagButton, chev]];
    tagRow.axis = UILayoutConstraintAxisHorizontal;
    tagRow.spacing = 6;
    tagRow.alignment = UIStackViewAlignmentCenter;
    [col addArrangedSubview:[self rowWithTitle:@"分类" control:tagRow]];
    [col addArrangedSubview:[self line]];

    UILabel *descTitle = XQLabel(@"一句话简介", XQFont(15, UIFontWeightRegular), UIColor.labelColor);
    [col addArrangedSubview:descTitle];
    self.descView = [[XQTextView alloc] initWithPlaceholder:@"简短描述，列表里显示" height:62];
    [self.descView setText:S(self.item[@"desc"])];
    [col addArrangedSubview:self.descView];

    self.systemField = [self field:S(self.item[@"system_req"]) placeholder:@"如 iOS 15.0 以上"];
    [col addArrangedSubview:[self rowWithTitle:@"系统要求" control:self.systemField]];
    [col addArrangedSubview:[self line]];

    self.downloadField = [self field:S(self.item[@"download_url"]) placeholder:@"https://"];
    self.downloadField.keyboardType = UIKeyboardTypeURL;
    [col addArrangedSubview:[self rowWithTitle:@"下载链接" control:self.downloadField]];

    return [self sectionCard:@"基本信息" content:col];
}

- (UIView *)detailCard {
    self.detailView = [[XQTextView alloc] initWithPlaceholder:@"详细介绍" height:130];
    [self.detailView setText:S(self.item[@"detail"])];
    return [self sectionCard:@"详情" content:self.detailView];
}

- (UIView *)displayCard {
    UIStackView *col = [[UIStackView alloc] init];
    col.axis = UILayoutConstraintAxisVertical;
    col.spacing = 12;

    self.sortField = [self field:[NSString stringWithFormat:@"%ld", (long)I(self.item[@"sort"])] placeholder:@"0"];
    self.sortField.keyboardType = UIKeyboardTypeNumberPad;
    self.sortField.textAlignment = NSTextAlignmentRight;
    [col addArrangedSubview:[self rowWithTitle:@"排序" control:self.sortField]];
    [col addArrangedSubview:[self line]];

    self.topSwitch = [[UISwitch alloc] init];
    self.topSwitch.on = B(self.item[@"is_top"]);
    self.topSwitch.onTintColor = XQAccent();
    [col addArrangedSubview:[self rowWithTitle:@"置顶" control:self.topSwitch]];
    [col addArrangedSubview:[self line]];

    self.trackSwitch = [[UISwitch alloc] init];
    self.trackSwitch.on = B(self.item[@"no_track"]);
    self.trackSwitch.onTintColor = XQAccent();
    [col addArrangedSubview:[self rowWithTitle:@"不计入统计" control:self.trackSwitch]];

    return [self sectionCard:@"展示" content:col];
}

- (UIView *)iconCard {
    UIStackView *row = [[UIStackView alloc] init];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.spacing = 14;
    row.alignment = UIStackViewAlignmentCenter;

    self.iconView = [[XQRemoteImage alloc] init];
    self.iconView.corner = 14;
    [self.iconView setURLString:S(self.item[@"icon"])];
    [self.iconView.widthAnchor constraintEqualToConstant:64].active = YES;
    [self.iconView.heightAnchor constraintEqualToConstant:64].active = YES;

    UIButton *pick = [UIButton buttonWithType:UIButtonTypeSystem];
    [pick setTitle:@"选择新图标" forState:UIControlStateNormal];
    pick.titleLabel.font = XQFont(14, UIFontWeightMedium);
    [pick addTarget:self action:@selector(pickIcon) forControlEvents:UIControlEventTouchUpInside];

    UILabel *hint = XQLabel(@"建议 1:1 正方形，自动压缩上传", XQFont(11, UIFontWeightRegular),
                            UIColor.secondaryLabelColor);

    UIStackView *col = [[UIStackView alloc] initWithArrangedSubviews:@[pick, hint]];
    col.axis = UILayoutConstraintAxisVertical;
    col.spacing = 5;
    col.alignment = UIStackViewAlignmentLeading;

    [row addArrangedSubview:self.iconView];
    [row addArrangedSubview:col];
    [row addArrangedSubview:XQSpacer()];

    return [self sectionCard:@"图标" content:row];
}

- (UIView *)shotsCard {
    self.shotScroll = [[UIScrollView alloc] init];
    self.shotScroll.showsHorizontalScrollIndicator = NO;
    self.shotScroll.translatesAutoresizingMaskIntoConstraints = NO;
    [self.shotScroll.heightAnchor constraintEqualToConstant:182].active = YES;

    self.shotStack = [[UIStackView alloc] init];
    self.shotStack.axis = UILayoutConstraintAxisHorizontal;
    self.shotStack.spacing = 10;
    self.shotStack.alignment = UIStackViewAlignmentCenter;
    self.shotStack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.shotScroll addSubview:self.shotStack];

    [NSLayoutConstraint activateConstraints:@[
        [self.shotStack.topAnchor constraintEqualToAnchor:self.shotScroll.topAnchor constant:4],
        [self.shotStack.bottomAnchor constraintEqualToAnchor:self.shotScroll.bottomAnchor constant:-4],
        [self.shotStack.leadingAnchor constraintEqualToAnchor:self.shotScroll.leadingAnchor],
        [self.shotStack.trailingAnchor constraintEqualToAnchor:self.shotScroll.trailingAnchor],
        [self.shotStack.heightAnchor constraintEqualToAnchor:self.shotScroll.heightAnchor constant:-8]
    ]];

    return [self sectionCard:@"截图" content:self.shotScroll];
}

- (UIView *)deleteCard {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
    [btn setTitle:@"删除此资源" forState:UIControlStateNormal];
    [btn setTitleColor:UIColor.systemRedColor forState:UIControlStateNormal];
    btn.titleLabel.font = XQFont(15, UIFontWeightRegular);
    btn.translatesAutoresizingMaskIntoConstraints = NO;
    [btn.heightAnchor constraintEqualToConstant:32].active = YES;
    [btn addTarget:self action:@selector(confirmDelete) forControlEvents:UIControlEventTouchUpInside];
    return XQCard(btn);
}

#pragma mark - 截图

- (void)refreshShots {
    for (UIView *v in [self.shotStack.arrangedSubviews copy]) {
        [self.shotStack removeArrangedSubview:v];
        [v removeFromSuperview];
    }

    for (NSUInteger i = 0; i < self.keptShots.count; i++) {
        NSString *path = self.keptShots[i];
        XQRemoteImage *img = [[XQRemoteImage alloc] init];
        img.corner = 10;
        [img setURLString:path];
        [img.widthAnchor constraintEqualToConstant:96].active = YES;
        [img.heightAnchor constraintEqualToConstant:170].active = YES;
        [self.shotStack addArrangedSubview:[self shotCell:img index:i isNew:NO]];
    }
    for (NSUInteger i = 0; i < self.addedShots.count; i++) {
        UIImageView *img = [[UIImageView alloc] initWithImage:self.addedShots[i]];
        img.contentMode = UIViewContentModeScaleAspectFill;
        img.clipsToBounds = YES;
        img.layer.cornerRadius = 10;
        img.layer.cornerCurve = kCACornerCurveContinuous;
        img.translatesAutoresizingMaskIntoConstraints = NO;
        [img.widthAnchor constraintEqualToConstant:96].active = YES;
        [img.heightAnchor constraintEqualToConstant:170].active = YES;
        [self.shotStack addArrangedSubview:[self shotCell:img index:i isNew:YES]];
    }

    UIButton *add = [UIButton buttonWithType:UIButtonTypeSystem];
    [add setTitle:@"+ 添加" forState:UIControlStateNormal];
    [add setTitleColor:UIColor.secondaryLabelColor forState:UIControlStateNormal];
    add.titleLabel.font = XQFont(12, UIFontWeightRegular);
    add.backgroundColor = [UIColor tertiarySystemFillColor];
    add.layer.cornerRadius = 10;
    add.layer.cornerCurve = kCACornerCurveContinuous;
    add.translatesAutoresizingMaskIntoConstraints = NO;
    [add.widthAnchor constraintEqualToConstant:96].active = YES;
    [add.heightAnchor constraintEqualToConstant:170].active = YES;
    [add addTarget:self action:@selector(addShots) forControlEvents:UIControlEventTouchUpInside];
    [self.shotStack addArrangedSubview:add];
}

- (UIView *)shotCell:(UIView *)content index:(NSUInteger)index isNew:(BOOL)isNew {
    UIView *wrap = [[UIView alloc] init];
    wrap.translatesAutoresizingMaskIntoConstraints = NO;
    content.translatesAutoresizingMaskIntoConstraints = NO;
    [wrap addSubview:content];

    UIButton *x = [UIButton buttonWithType:UIButtonTypeSystem];
    [x setImage:[UIImage systemImageNamed:@"xmark.circle.fill"] forState:UIControlStateNormal];
    x.tintColor = UIColor.whiteColor;
    x.backgroundColor = [[UIColor blackColor] colorWithAlphaComponent:0.55];
    x.layer.cornerRadius = 9.5;
    x.translatesAutoresizingMaskIntoConstraints = NO;
    x.tag = (NSInteger)index;
    objc_setAssociatedObject(x, "xq.new", @(isNew), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [x addTarget:self action:@selector(removeShot:) forControlEvents:UIControlEventTouchUpInside];
    [wrap addSubview:x];

    [NSLayoutConstraint activateConstraints:@[
        [content.topAnchor constraintEqualToAnchor:wrap.topAnchor],
        [content.leadingAnchor constraintEqualToAnchor:wrap.leadingAnchor],
        [content.bottomAnchor constraintEqualToAnchor:wrap.bottomAnchor],
        [content.trailingAnchor constraintEqualToAnchor:wrap.trailingAnchor],

        [x.topAnchor constraintEqualToAnchor:wrap.topAnchor constant:-5],
        [x.trailingAnchor constraintEqualToAnchor:wrap.trailingAnchor constant:5],
        [x.widthAnchor constraintEqualToConstant:19],
        [x.heightAnchor constraintEqualToConstant:19]
    ]];
    return wrap;
}

- (void)removeShot:(UIButton *)sender {
    NSNumber *isNew = objc_getAssociatedObject(sender, "xq.new");
    NSUInteger idx = (NSUInteger)sender.tag;
    if (isNew.boolValue) {
        if (idx < self.addedShots.count) [self.addedShots removeObjectAtIndex:idx];
    } else {
        if (idx < self.keptShots.count) [self.keptShots removeObjectAtIndex:idx];
    }
    [self refreshShots];
}

- (void)addShots {
    __weak typeof(self) weakSelf = self;
    [XQPhotoPicker presentFrom:self limit:9 done:^(NSArray<UIImage *> *images) {
        [weakSelf.addedShots addObjectsFromArray:images];
        [weakSelf refreshShots];
    }];
}

#pragma mark - 选择

- (void)updateTagButton {
    NSString *tag = S(self.item[@"tag"]);
    if (tag.length == 0) tag = @"tool";
    NSString *name = [[XQStore shared] tagNameFor:tag];
    [self.tagButton setTitle:(name.length > 0 ? name : tag) forState:UIControlStateNormal];
}

- (void)pickTag {
    NSArray<NSDictionary *> *tags = [[XQStore shared] tagsWithoutAll];
    if (tags.count == 0) return;
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"选择分类"
                                                              message:nil
                                                       preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) weakSelf = self;
    for (NSDictionary *t in tags) {
        NSString *name = S(t[@"name"]);
        NSString *value = S(t[@"value"]);
        [a addAction:[UIAlertAction actionWithTitle:name style:UIAlertActionStyleDefault
                                          handler:^(UIAlertAction *act) {
            weakSelf.item[@"tag"] = value;
            weakSelf.item[@"tag_name"] = name;
            [weakSelf updateTagButton];
        }]];
    }
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    a.popoverPresentationController.sourceView = self.tagButton;
    a.popoverPresentationController.sourceRect = self.tagButton.bounds;
    [self presentViewController:a animated:YES completion:nil];
}

- (void)pickIcon {
    __weak typeof(self) weakSelf = self;
    [XQPhotoPicker presentFrom:self limit:1 done:^(NSArray<UIImage *> *images) {
        if (images.count == 0) return;
        weakSelf.iconImage = images.firstObject;
        weakSelf.iconView.image = images.firstObject;
        weakSelf.iconView.backgroundColor = UIColor.clearColor;
    }];
}

#pragma mark - 动作

- (void)cancelTapped {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)saveTapped {
    NSString *name = [self.nameField.text stringByTrimmingCharactersInSet:
                      [NSCharacterSet whitespaceCharacterSet]];
    if (name.length == 0) { XQAlert(self, @"提示", @"名称不能为空"); return; }

    self.item[@"name"] = name;
    self.item[@"desc"] = self.descView.text;
    self.item[@"system_req"] = self.systemField.text ?: @"";
    self.item[@"download_url"] = self.downloadField.text ?: @"";
    self.item[@"detail"] = self.detailView.text;
    self.item[@"sort"] = @([self.sortField.text integerValue]);
    self.item[@"is_top"] = @(self.topSwitch.isOn);
    self.item[@"no_track"] = @(self.trackSwitch.isOn);

    NSString *tag = S(self.item[@"tag"]);
    if (tag.length == 0) tag = @"tool";
    self.item[@"tag"] = tag;
    self.item[@"tag_name"] = [[XQStore shared] tagNameFor:tag];

    self.navigationItem.rightBarButtonItem.enabled = NO;
    [self.spinner startAnimating];

    __weak typeof(self) weakSelf = self;
    [[XQStore shared] saveApp:self.item
                    iconImage:self.iconImage
                     newShots:self.addedShots
                   keptShots:self.keptShots
                   completion:^(NSString *err) {
        weakSelf.navigationItem.rightBarButtonItem.enabled = YES;
        [weakSelf.spinner stopAnimating];
        if (err) {
            XQAlert(weakSelf, @"出错了", err);
            return;
        }
        [[XQStore shared] show:weakSelf.isNew ? @"已新增" : @"已保存"];
        UINotificationFeedbackGenerator *g = [UINotificationFeedbackGenerator new];
        [g notificationOccurred:UINotificationFeedbackTypeSuccess];
        [weakSelf dismissViewControllerAnimated:YES completion:nil];
    }];
}

- (void)confirmDelete {
    NSString *name = S(self.item[@"name"]);
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"删除资源"
                                                              message:[NSString stringWithFormat:@"确定删除「%@」？", name]
                                                       preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [a addAction:[UIAlertAction actionWithTitle:@"删除" style:UIAlertActionStyleDestructive
                                       handler:^(UIAlertAction *act) {
        XQStore *store = [XQStore shared];
        [store deleteApp:weakSelf.item completion:^(NSString *err) {
            if (err) { XQAlert(weakSelf, @"出错了", err); return; }
            [store show:@"已删除"];
            [weakSelf dismissViewControllerAnimated:YES completion:nil];
        }];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [textField resignFirstResponder];
    return YES;
}

@end
