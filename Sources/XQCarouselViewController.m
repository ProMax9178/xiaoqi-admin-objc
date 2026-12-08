#import "XQCarouselViewController.h"
#import <objc/runtime.h>
#import "XQKit.h"
#import "XQStore.h"

static NSString *S(id v) {
    if ([v isKindOfClass:[NSString class]]) return v;
    if (v == nil || v == [NSNull null]) return @"";
    return [v description];
}
static NSInteger I(id v) { return [v isKindOfClass:[NSNumber class]] ? [v integerValue] : 0; }

#pragma mark - 编辑页

@interface XQCarouselEditViewController : UIViewController
- (instancetype)initWithItem:(nullable NSDictionary *)item isNew:(BOOL)isNew;
@end

@interface XQCarouselEditViewController () <UITextFieldDelegate>
@property (nonatomic, strong) NSMutableDictionary *item;
@property (nonatomic) BOOL isNew;
@property (nonatomic) NSInteger linkMode;   // 0 无 1 资源 2 链接
@property (nonatomic) NSInteger resourceId;
@property (nonatomic, copy) NSString *linkValue;
@property (nonatomic) NSInteger sortValue;

@property (nonatomic, strong) XQRemoteImage *imageView;
@property (nonatomic, strong) UIImage *pickedImage;
@property (nonatomic, strong) UILabel *missingLabel;
@property (nonatomic, strong) UISegmentedControl *seg;
@property (nonatomic, strong) UIButton *resourceButton;
@property (nonatomic, strong) UITextField *linkField;
@property (nonatomic, strong) UITextField *sortField;
@property (nonatomic, strong) UIView *resourceRow;
@property (nonatomic, strong) UIView *linkRow;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@end

@implementation XQCarouselEditViewController

- (instancetype)initWithItem:(NSDictionary *)item isNew:(BOOL)isNew {
    if ((self = [super init])) {
        _isNew = isNew;
        _item = [NSMutableDictionary dictionaryWithDictionary:item ?: @{}];
        NSInteger rid = I(_item[@"resource_id"]);
        _resourceId = rid;
        _linkValue = S(_item[@"link_value"]);
        _sortValue = I(_item[@"sort"]);
        if (rid > 0) _linkMode = 1;
        else if ([S(_item[@"link_type"]) isEqualToString:@"http"]) _linkMode = 2;
        else _linkMode = 0;
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = self.isNew ? @"新增轮播图" : @"编辑轮播图";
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

    [stack addArrangedSubview:[self imageCard]];
    [stack addArrangedSubview:[self linkCard]];
    [stack addArrangedSubview:[self sortCard]];

    [self updateLinkRows];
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

- (UIView *)imageCard {
    UIStackView *col = [[UIStackView alloc] init];
    col.axis = UILayoutConstraintAxisVertical;
    col.spacing = 10;

    self.imageView = [[XQRemoteImage alloc] init];
    self.imageView.corner = 12;
    [self.imageView setURLString:S(self.item[@"image"])];
    self.imageView.userInteractionEnabled = YES;
    [self.imageView.heightAnchor constraintEqualToConstant:170].active = YES;
    [self.imageView addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self
                                                                                action:@selector(pickImage)]];
    [col addArrangedSubview:self.imageView];

    self.missingLabel = XQLabel(@"该轮播图还没有图片", XQFont(12, UIFontWeightRegular),
                                UIColor.secondaryLabelColor);
    self.missingLabel.hidden = YES;
    [col addArrangedSubview:self.missingLabel];

    UIButton *pick = [UIButton buttonWithType:UIButtonTypeSystem];
    [pick setTitle:@"选择图片" forState:UIControlStateNormal];
    pick.titleLabel.font = XQFont(15, UIFontWeightRegular);
    pick.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
    [pick addTarget:self action:@selector(pickImage) forControlEvents:UIControlEventTouchUpInside];
    [col addArrangedSubview:pick];

    [self updateMissing];

    return [self sectionCard:@"图片" content:col];
}

- (void)updateMissing {
    self.missingLabel.hidden = !(self.pickedImage == nil && S(self.item[@"image"]).length == 0);
}

- (UIView *)linkCard {
    UIStackView *col = [[UIStackView alloc] init];
    col.axis = UILayoutConstraintAxisVertical;
    col.spacing = 12;

    self.seg = [[UISegmentedControl alloc] initWithItems:@[@"无跳转", @"跳到资源", @"外部链接"]];
    self.seg.selectedSegmentIndex = self.linkMode;
    [self.seg addTarget:self action:@selector(segChanged) forControlEvents:UIControlEventValueChanged];
    [col addArrangedSubview:self.seg];

    self.resourceButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.resourceButton setTitleColor:UIColor.labelColor forState:UIControlStateNormal];
    self.resourceButton.titleLabel.font = XQFont(15, UIFontWeightRegular);
    self.resourceButton.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
    [self.resourceButton addTarget:self action:@selector(pickResource) forControlEvents:UIControlEventTouchUpInside];
    [self updateResourceButton];

    self.resourceRow = [self labeledRow:@"资源" control:self.resourceButton];

    self.linkField = [XQField fieldWithPlaceholder:@"https://"];
    self.linkField.text = self.linkValue;
    self.linkField.keyboardType = UIKeyboardTypeURL;
    self.linkField.textColor = UIColor.labelColor;
    self.linkRow = [self labeledRow:@"链接" control:self.linkField];

    [col addArrangedSubview:self.resourceRow];
    [col addArrangedSubview:self.linkRow];

    return [self sectionCard:@"跳转" content:col];
}

- (UIView *)labeledRow:(NSString *)title control:(UIView *)control {
    UILabel *l = XQLabel(title, XQFont(15, UIFontWeightRegular), UIColor.labelColor);
    l.translatesAutoresizingMaskIntoConstraints = NO;
    [l.widthAnchor constraintEqualToConstant:56].active = YES;
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[l, control]];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.spacing = 10;
    row.alignment = UIStackViewAlignmentCenter;
    return row;
}

- (UIView *)sortCard {
    self.sortField = [XQField fieldWithPlaceholder:@"0"];
    self.sortField.text = [NSString stringWithFormat:@"%ld", (long)self.sortValue];
    self.sortField.keyboardType = UIKeyboardTypeNumberPad;
    self.sortField.textAlignment = NSTextAlignmentRight;
    self.sortField.textColor = UIColor.labelColor;
    UIView *row = [self labeledRow:@"位置权重" control:self.sortField];
    return [self sectionCard:@"排序" content:row];
}

- (void)updateResourceButton {
    NSString *name = @"请选择";
    if (self.resourceId > 0) {
        for (NSDictionary *a in [XQStore shared].apps) {
            if (I(a[@"id"]) == self.resourceId) { name = S(a[@"name"]); break; }
        }
        if (name.length == 0) name = [NSString stringWithFormat:@"#%ld", (long)self.resourceId];
    }
    [self.resourceButton setTitle:name forState:UIControlStateNormal];
}

- (void)updateLinkRows {
    self.resourceRow.hidden = self.linkMode != 1;
    self.linkRow.hidden = self.linkMode != 2;
}

- (void)segChanged {
    self.linkMode = self.seg.selectedSegmentIndex;
    [self updateLinkRows];
}

- (void)pickResource {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"选择资源"
                                                              message:nil
                                                       preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) weakSelf = self;
    NSInteger n = 0;
    for (NSDictionary *app in [XQStore shared].apps) {
        if (n++ > 60) break;
        NSString *name = S(app[@"name"]);
        NSInteger rid = I(app[@"id"]);
        [a addAction:[UIAlertAction actionWithTitle:name style:UIAlertActionStyleDefault
                                          handler:^(UIAlertAction *act) {
            weakSelf.resourceId = rid;
            [weakSelf updateResourceButton];
        }]];
    }
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    a.popoverPresentationController.sourceView = self.resourceButton;
    a.popoverPresentationController.sourceRect = self.resourceButton.bounds;
    [self presentViewController:a animated:YES completion:nil];
}

- (void)pickImage {
    __weak typeof(self) weakSelf = self;
    [XQPhotoPicker presentFrom:self limit:1 done:^(NSArray<UIImage *> *images) {
        if (images.count == 0) return;
        weakSelf.pickedImage = images.firstObject;
        weakSelf.imageView.image = images.firstObject;
        weakSelf.imageView.backgroundColor = UIColor.clearColor;
        [weakSelf updateMissing];
    }];
}

- (void)cancelTapped {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)saveTapped {
    NSMutableDictionary *out = [NSMutableDictionary dictionaryWithDictionary:self.item];
    out[@"sort"] = @([self.sortField.text integerValue]);

    switch (self.linkMode) {
        case 1:
            out[@"link_type"] = @"none";
            out[@"link_value"] = @"";
            out[@"resource_id"] = @(self.resourceId);
            break;
        case 2:
            out[@"link_type"] = @"http";
            out[@"link_value"] = [self.linkField.text stringByTrimmingCharactersInSet:
                                  [NSCharacterSet whitespaceCharacterSet]];
            out[@"resource_id"] = @(0);
            break;
        default:
            out[@"link_type"] = @"none";
            out[@"link_value"] = @"";
            out[@"resource_id"] = @(0);
            break;
    }

    self.navigationItem.rightBarButtonItem.enabled = NO;
    [self.spinner startAnimating];

    __weak typeof(self) weakSelf = self;
    [[XQStore shared] saveCarousel:out image:self.pickedImage completion:^(NSString *err) {
        weakSelf.navigationItem.rightBarButtonItem.enabled = YES;
        [weakSelf.spinner stopAnimating];
        if (err) { XQAlert(weakSelf, @"出错了", err); return; }
        [[XQStore shared] show:weakSelf.isNew ? @"已新增" : @"已保存"];
        [weakSelf dismissViewControllerAnimated:YES completion:nil];
    }];
}

@end

#pragma mark - 列表

@interface XQCarouselViewController ()
@property (nonatomic, strong) UIScrollView *scroll;
@property (nonatomic, strong) UIStackView *stack;
@property (nonatomic, strong) UIRefreshControl *refresh;
@end

@implementation XQCarouselViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"轮播图";
    self.view.backgroundColor = XQGroupedBG();

    self.navigationItem.rightBarButtonItem =
        [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"plus.circle.fill"]
                                         style:UIBarButtonItemStylePlain
                                        target:self action:@selector(addTapped)];

    self.scroll = [[UIScrollView alloc] init];
    self.scroll.translatesAutoresizingMaskIntoConstraints = NO;
    self.scroll.alwaysBounceVertical = YES;
    [self.view addSubview:self.scroll];

    self.refresh = [[UIRefreshControl alloc] init];
    [self.refresh addTarget:self action:@selector(pullRefresh) forControlEvents:UIControlEventValueChanged];
    [self.scroll addSubview:self.refresh];

    self.stack = [[UIStackView alloc] init];
    self.stack.axis = UILayoutConstraintAxisVertical;
    self.stack.spacing = 12;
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

- (NSArray<NSDictionary *> *)sortedItems {
    NSMutableArray *list = [NSMutableArray arrayWithArray:[XQStore shared].carousel];
    [list sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        NSInteger sa = I(a[@"sort"]);
        NSInteger sb = I(b[@"sort"]);
        if (sa == sb) return NSOrderedSame;
        return sa < sb ? NSOrderedAscending : NSOrderedDescending;
    }];
    return list;
}

- (void)rebuild {
    for (UIView *v in [self.stack.arrangedSubviews copy]) {
        [self.stack removeArrangedSubview:v];
        [v removeFromSuperview];
    }

    NSArray *items = [self sortedItems];
    if (items.count == 0) {
        UILabel *l = XQLabel(@"暂无轮播图，点右上角新增", XQFont(14, UIFontWeightRegular),
                             UIColor.secondaryLabelColor);
        l.textAlignment = NSTextAlignmentCenter;
        UIStackView *wrap = [[UIStackView alloc] initWithArrangedSubviews:@[l]];
        wrap.axis = UILayoutConstraintAxisVertical;
        [wrap setLayoutMarginsRelativeArrangement:YES];
        wrap.layoutMargins = UIEdgeInsetsMake(46, 0, 46, 0);
        [self.stack addArrangedSubview:wrap];
        return;
    }

    for (NSDictionary *c in items) {
        [self.stack addArrangedSubview:[self cardFor:c]];
    }
}

- (UIView *)cardFor:(NSDictionary *)c {
    UIView *card = [[UIView alloc] init];
    card.backgroundColor = XQCardColor();
    card.layer.cornerRadius = 16;
    card.layer.cornerCurve = kCACornerCurveContinuous;
    card.clipsToBounds = YES;
    card.translatesAutoresizingMaskIntoConstraints = NO;

    XQRemoteImage *img = [[XQRemoteImage alloc] init];
    img.corner = 0;
    [img setURLString:S(c[@"image"])];
    [card addSubview:img];

    NSString *linkIcon = @"minus.circle";
    NSString *linkText = @"无跳转";
    NSInteger rid = I(c[@"resource_id"]);
    if (rid > 0) {
        linkIcon = @"app.badge";
        NSString *name = nil;
        for (NSDictionary *a in [XQStore shared].apps) {
            if (I(a[@"id"]) == rid) { name = S(a[@"name"]); break; }
        }
        linkText = [NSString stringWithFormat:@"资源：%@",
                    name.length > 0 ? name : [NSString stringWithFormat:@"#%ld", (long)rid]];
    } else if ([S(c[@"link_type"]) isEqualToString:@"http"]) {
        linkIcon = @"link";
        NSString *v = S(c[@"link_value"]);
        linkText = v.length > 0 ? v : @"无跳转";
    }

    UIImageView *icon = [[UIImageView alloc] initWithImage:
                         [[UIImage systemImageNamed:linkIcon]
                          imageWithConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:12]]];
    icon.tintColor = UIColor.secondaryLabelColor;
    icon.translatesAutoresizingMaskIntoConstraints = NO;
    [icon setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

    UILabel *text = XQLabel(linkText, XQFont(12.5, UIFontWeightRegular), UIColor.secondaryLabelColor);
    text.lineBreakMode = NSLineBreakByTruncatingTail;

    UILabel *sort = XQLabel([NSString stringWithFormat:@"排序 %ld", (long)I(c[@"sort"])],
                            XQFont(11, UIFontWeightRegular), UIColor.tertiaryLabelColor);
    [sort setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

    UIStackView *info = [[UIStackView alloc] initWithArrangedSubviews:@[icon, text, XQSpacer(), sort]];
    info.axis = UILayoutConstraintAxisHorizontal;
    info.spacing = 8;
    info.alignment = UIStackViewAlignmentCenter;
    info.translatesAutoresizingMaskIntoConstraints = NO;
    info.layoutMargins = UIEdgeInsetsMake(10, 12, 10, 12);
    [info setLayoutMarginsRelativeArrangement:YES];
    [card addSubview:info];

    [NSLayoutConstraint activateConstraints:@[
        [img.topAnchor constraintEqualToAnchor:card.topAnchor],
        [img.leadingAnchor constraintEqualToAnchor:card.leadingAnchor],
        [img.trailingAnchor constraintEqualToAnchor:card.trailingAnchor],
        [img.heightAnchor constraintEqualToConstant:150],

        [info.topAnchor constraintEqualToAnchor:img.bottomAnchor],
        [info.leadingAnchor constraintEqualToAnchor:card.leadingAnchor],
        [info.trailingAnchor constraintEqualToAnchor:card.trailingAnchor],
        [info.bottomAnchor constraintEqualToAnchor:card.bottomAnchor],
        [icon.widthAnchor constraintEqualToConstant:14]
    ]];

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(cardTapped:)];
    card.userInteractionEnabled = YES;
    [card addGestureRecognizer:tap];
    objc_setAssociatedObject(card, "xq.item", c, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    UILongPressGestureRecognizer *press = [[UILongPressGestureRecognizer alloc]
                                           initWithTarget:self action:@selector(cardPressed:)];
    [card addGestureRecognizer:press];

    return card;
}

- (void)cardTapped:(UITapGestureRecognizer *)g {
    NSDictionary *c = objc_getAssociatedObject(g.view, "xq.item");
    [self openEditor:c isNew:NO];
}

- (void)cardPressed:(UILongPressGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateBegan) return;
    NSDictionary *c = objc_getAssociatedObject(g.view, "xq.item");
    UIAlertController *a = [UIAlertController alertControllerWithTitle:nil message:nil
                                                       preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) weakSelf = self;
    [a addAction:[UIAlertAction actionWithTitle:@"编辑" style:UIAlertActionStyleDefault
                                       handler:^(UIAlertAction *act) { [weakSelf openEditor:c isNew:NO]; }]];
    [a addAction:[UIAlertAction actionWithTitle:@"删除" style:UIAlertActionStyleDestructive
                                       handler:^(UIAlertAction *act) { [weakSelf confirmDelete:c]; }]];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    a.popoverPresentationController.sourceView = g.view;
    a.popoverPresentationController.sourceRect = g.view.bounds;
    [self presentViewController:a animated:YES completion:nil];
}

- (void)openEditor:(NSDictionary *)item isNew:(BOOL)isNew {
    XQCarouselEditViewController *vc = [[XQCarouselEditViewController alloc] initWithItem:item isNew:isNew];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    [self presentViewController:nav animated:YES completion:nil];
}

- (void)addTapped {
    [self openEditor:nil isNew:YES];
}

- (void)confirmDelete:(NSDictionary *)item {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"删除轮播图"
                                                              message:@"确定删除这张轮播图？"
                                                       preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [a addAction:[UIAlertAction actionWithTitle:@"删除" style:UIAlertActionStyleDestructive
                                       handler:^(UIAlertAction *act) {
        XQStore *store = [XQStore shared];
        [store deleteCarousel:item completion:^(NSString *err) {
            if (err) {
                [store handle:[NSError errorWithDomain:@"XQ" code:0
                                            userInfo:@{NSLocalizedDescriptionKey: err}]];
                return;
            }
            [store show:@"已删除"];
            [weakSelf rebuild];
        }];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)pullRefresh {
    XQStore *store = [XQStore shared];
    [store loadCarousel:^(NSString *err) {
        [self.refresh endRefreshing];
        if (err) {
            [store handle:[NSError errorWithDomain:@"XQ" code:0
                                        userInfo:@{NSLocalizedDescriptionKey: err}]];
        }
    }];
}

@end
