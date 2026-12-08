#import "XQDashboardViewController.h"
#import "XQKit.h"
#import "XQStore.h"

static NSString *S(id v) {
    if ([v isKindOfClass:[NSString class]]) return v;
    if (v == nil || v == [NSNull null]) return @"";
    return [v description];
}
static NSInteger I(id v) { return [v isKindOfClass:[NSNumber class]] ? [v integerValue] : 0; }

@interface XQDashboardViewController ()
@property (nonatomic, strong) UIScrollView *scroll;
@property (nonatomic, strong) UIStackView *stack;
@property (nonatomic, strong) UIRefreshControl *refresh;
@property (nonatomic) BOOL refreshing;
@end

@implementation XQDashboardViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"概览";
    self.view.backgroundColor = XQGroupedBG();

    self.navigationItem.rightBarButtonItem =
        [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"arrow.clockwise"]
                                         style:UIBarButtonItemStylePlain
                                        target:self action:@selector(refreshTapped)];

    self.scroll = [[UIScrollView alloc] init];
    self.scroll.translatesAutoresizingMaskIntoConstraints = NO;
    self.scroll.alwaysBounceVertical = YES;
    [self.view addSubview:self.scroll];

    self.refresh = [[UIRefreshControl alloc] init];
    [self.refresh addTarget:self action:@selector(refreshTapped) forControlEvents:UIControlEventValueChanged];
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

#pragma mark - 构建

- (void)rebuild {
    for (UIView *v in [self.stack.arrangedSubviews copy]) {
        [self.stack removeArrangedSubview:v];
        [v removeFromSuperview];
    }

    XQStore *store = [XQStore shared];
    NSDictionary *stats = store.stats;

    [self.stack addArrangedSubview:[self headerView]];

    UIStackView *row1 = [self rowWithViews:@[
        [self tile:@"今日访问" value:I(stats[@"today_visits"]) accent:XQAccent() footnote:@"实时"],
        [self tile:@"今日下载" value:I(stats[@"today_downloads"])
             accent:[UIColor colorWithRed:0.2 green:0.75 blue:0.55 alpha:1] footnote:@"资源下载"]
    ]];
    [self.stack addArrangedSubview:row1];

    UIStackView *row2 = [self rowWithViews:@[
        [self tile:@"累计访问" value:I(stats[@"total_visits"]) accent:UIColor.labelColor footnote:nil],
        [self tile:@"累计下载" value:I(stats[@"total_downloads"]) accent:UIColor.labelColor footnote:nil]
    ]];
    [self.stack addArrangedSubview:row2];

    [self.stack addArrangedSubview:[self rankingCard]];
    [self.stack addArrangedSubview:[self distributionCard]];
    [self.stack addArrangedSubview:[self resetCard]];

    UILabel *foot = XQLabel(@"数据来源 6778.top · 下拉刷新", XQFont(11, UIFontWeightRegular),
                            UIColor.tertiaryLabelColor);
    foot.textAlignment = NSTextAlignmentCenter;
    UIStackView *footWrap = [[UIStackView alloc] initWithArrangedSubviews:@[foot]];
    footWrap.axis = UILayoutConstraintAxisVertical;
    [footWrap setLayoutMarginsRelativeArrangement:YES];
    footWrap.layoutMargins = UIEdgeInsetsMake(6, 0, 0, 0);
    [self.stack addArrangedSubview:footWrap];
}

- (UIStackView *)rowWithViews:(NSArray<UIView *> *)views {
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:views];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.spacing = 12;
    row.distribution = UIStackViewDistributionFillEqually;
    return row;
}

- (UIView *)headerView {
    XQStore *store = [XQStore shared];
    NSString *title = S(store.settings[@"web_title"]);
    if (title.length == 0) title = @"小七资源库";

    NSDateFormatter *f = [[NSDateFormatter alloc] init];
    f.locale = [NSLocale localeWithLocaleIdentifier:@"zh_CN"];
    f.dateFormat = @"yyyy年M月d日 · EEEE";

    UILabel *t = XQLabel(title, XQFont(15, UIFontWeightSemibold), UIColor.labelColor);
    UILabel *d = XQLabel([f stringFromDate:[NSDate date]], XQFont(12, UIFontWeightRegular),
                         UIColor.secondaryLabelColor);

    UIStackView *left = [[UIStackView alloc] initWithArrangedSubviews:@[t, d]];
    left.axis = UILayoutConstraintAxisVertical;
    left.spacing = 3;

    UIView *dot = [[UIView alloc] init];
    dot.backgroundColor = [UIColor colorWithRed:0.2 green:0.75 blue:0.55 alpha:1];
    dot.layer.cornerRadius = 3.5;
    dot.translatesAutoresizingMaskIntoConstraints = NO;
    [dot.widthAnchor constraintEqualToConstant:7].active = YES;
    [dot.heightAnchor constraintEqualToConstant:7].active = YES;

    UILabel *online = XQLabel(@"在线", XQFont(11, UIFontWeightRegular), UIColor.secondaryLabelColor);

    UIStackView *right = [[UIStackView alloc] initWithArrangedSubviews:@[dot, online]];
    right.axis = UILayoutConstraintAxisHorizontal;
    right.spacing = 5;
    right.alignment = UIStackViewAlignmentCenter;

    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[left, XQSpacer(), right]];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.alignment = UIStackViewAlignmentCenter;
    return row;
}

- (UIView *)tile:(NSString *)label value:(NSInteger)value accent:(UIColor *)accent footnote:(NSString *)footnote {
    UIView *box = [[UIView alloc] init];
    box.backgroundColor = XQCardColor();
    box.layer.cornerRadius = 16;
    box.layer.cornerCurve = kCACornerCurveContinuous;

    UILabel *l = XQLabel(label, XQFont(12, UIFontWeightRegular), UIColor.secondaryLabelColor);
    UILabel *v = XQLabel([NSString stringWithFormat:@"%ld", (long)value],
                         XQFont(26, UIFontWeightBold), accent);

    UIStackView *s = [[UIStackView alloc] initWithArrangedSubviews:@[l, v]];
    s.axis = UILayoutConstraintAxisVertical;
    s.spacing = 6;

    if (footnote.length > 0) {
        UILabel *fn = XQLabel(footnote, XQFont(11, UIFontWeightRegular), UIColor.tertiaryLabelColor);
        [s addArrangedSubview:fn];
    }

    s.translatesAutoresizingMaskIntoConstraints = NO;
    [box addSubview:s];
    [NSLayoutConstraint activateConstraints:@[
        [s.topAnchor constraintEqualToAnchor:box.topAnchor constant:14],
        [s.leadingAnchor constraintEqualToAnchor:box.leadingAnchor constant:14],
        [s.trailingAnchor constraintEqualToAnchor:box.trailingAnchor constant:-14],
        [s.bottomAnchor constraintEqualToAnchor:box.bottomAnchor constant:-14]
    ]];
    return box;
}

- (UIView *)sectionCard:(NSString *)title content:(UIView *)content {
    UIStackView *inner = [[UIStackView alloc] init];
    inner.axis = UILayoutConstraintAxisVertical;
    inner.spacing = 10;
    if (title.length > 0) {
        UILabel *t = XQLabel(title, XQFont(13, UIFontWeightSemibold), UIColor.secondaryLabelColor);
        [inner addArrangedSubview:t];
    }
    [inner addArrangedSubview:content];
    return XQCard(inner);
}

- (UIView *)emptyHint:(NSString *)text {
    UILabel *l = XQLabel(text, XQFont(14, UIFontWeightRegular), UIColor.secondaryLabelColor);
    l.textAlignment = NSTextAlignmentCenter;
    UIStackView *s = [[UIStackView alloc] initWithArrangedSubviews:@[l]];
    s.axis = UILayoutConstraintAxisVertical;
    [s setLayoutMarginsRelativeArrangement:YES];
    s.layoutMargins = UIEdgeInsetsMake(34, 0, 34, 0);
    return s;
}

- (NSArray<NSDictionary *> *)topDownloads {
    XQStore *store = [XQStore shared];
    NSMutableArray *out = [NSMutableArray array];
    for (NSDictionary *d in store.stats[@"top_downloads"]) {
        if (![d isKindOfClass:[NSDictionary class]]) continue;
        if (I(d[@"download_count"]) > 0) [out addObject:d];
    }
    return out;
}

- (NSInteger)maxDownload {
    NSInteger m = 1;
    for (NSDictionary *d in [self topDownloads]) {
        m = MAX(m, I(d[@"download_count"]));
    }
    return m;
}

- (UIView *)rankingCard {
    NSArray *tops = [self topDownloads];
    UIStackView *list = [[UIStackView alloc] init];
    list.axis = UILayoutConstraintAxisVertical;
    list.spacing = 6;

    if (tops.count == 0) {
        [list addArrangedSubview:[self emptyHint:@"暂无下载记录"]];
    } else {
        NSInteger maxV = [self maxDownload];
        NSUInteger n = MIN(tops.count, 12);
        for (NSUInteger i = 0; i < n; i++) {
            NSDictionary *d = tops[i];
            [list addArrangedSubview:[self barRow:S(d[@"name"])
                                            value:I(d[@"download_count"])
                                           maxValue:maxV
                                              index:(NSInteger)i + 1]];
        }
    }
    return [self sectionCard:@"下载排行" content:list];
}

- (UIView *)barRow:(NSString *)name value:(NSInteger)value maxValue:(NSInteger)maxValue index:(NSInteger)index {
    UILabel *idx = XQLabel([NSString stringWithFormat:@"%ld", (long)index],
                           XQFont(11, UIFontWeightSemibold), UIColor.tertiaryLabelColor);
    idx.textAlignment = NSTextAlignmentRight;
    idx.translatesAutoresizingMaskIntoConstraints = NO;
    [idx.widthAnchor constraintEqualToConstant:18].active = YES;

    UILabel *nameLabel = XQLabel(name, XQFont(13, UIFontWeightMedium), UIColor.labelColor);
    UILabel *valueLabel = XQLabel([NSString stringWithFormat:@"%ld", (long)value],
                                  XQFont(12, UIFontWeightSemibold), UIColor.secondaryLabelColor);
    valueLabel.textAlignment = NSTextAlignmentRight;

    UIStackView *top = [[UIStackView alloc] initWithArrangedSubviews:@[nameLabel, XQSpacer(), valueLabel]];
    top.axis = UILayoutConstraintAxisHorizontal;
    top.spacing = 6;

    UIView *track = [[UIView alloc] init];
    track.backgroundColor = [UIColor tertiarySystemFillColor];
    track.layer.cornerRadius = 3;
    track.translatesAutoresizingMaskIntoConstraints = NO;
    [track.heightAnchor constraintEqualToConstant:6].active = YES;

    UIView *fill = [[UIView alloc] init];
    fill.backgroundColor = XQAccent();
    fill.layer.cornerRadius = 3;
    fill.translatesAutoresizingMaskIntoConstraints = NO;
    [track addSubview:fill];

    CGFloat ratio = maxValue > 0 ? (CGFloat)value / (CGFloat)maxValue : 0;
    ratio = MAX(0.03, MIN(1.0, ratio));

    [NSLayoutConstraint activateConstraints:@[
        [fill.leadingAnchor constraintEqualToAnchor:track.leadingAnchor],
        [fill.topAnchor constraintEqualToAnchor:track.topAnchor],
        [fill.bottomAnchor constraintEqualToAnchor:track.bottomAnchor],
        [fill.widthAnchor constraintEqualToAnchor:track.widthAnchor multiplier:ratio]
    ]];

    UIStackView *col = [[UIStackView alloc] initWithArrangedSubviews:@[top, track]];
    col.axis = UILayoutConstraintAxisVertical;
    col.spacing = 4;

    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[idx, col]];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.spacing = 10;
    row.alignment = UIStackViewAlignmentCenter;

    UIStackView *wrap = [[UIStackView alloc] initWithArrangedSubviews:@[row]];
    wrap.axis = UILayoutConstraintAxisVertical;
    [wrap setLayoutMarginsRelativeArrangement:YES];
    wrap.layoutMargins = UIEdgeInsetsMake(3, 0, 3, 0);
    return wrap;
}

- (UIView *)distributionCard {
    NSArray *tops = [self topDownloads];
    UIStackView *list = [[UIStackView alloc] init];
    list.axis = UILayoutConstraintAxisVertical;
    list.spacing = 9;

    if (tops.count == 0) {
        [list addArrangedSubview:[self emptyHint:@"暂无数据"]];
    } else {
        NSInteger total = 0;
        for (NSDictionary *d in tops) total += I(d[@"download_count"]);
        if (total < 1) total = 1;

        NSArray<UIColor *> *colors = @[
            [UIColor colorWithRed:0.29 green:0.40 blue:0.96 alpha:1],
            [UIColor colorWithRed:0.20 green:0.75 blue:0.55 alpha:1],
            [UIColor colorWithRed:0.96 green:0.55 blue:0.25 alpha:1],
            [UIColor colorWithRed:0.85 green:0.35 blue:0.55 alpha:1],
            [UIColor colorWithRed:0.45 green:0.60 blue:0.95 alpha:1],
            [UIColor colorWithRed:0.62 green:0.50 blue:0.92 alpha:1]
        ];

        NSUInteger n = MIN(tops.count, 6);
        for (NSUInteger i = 0; i < n; i++) {
            NSDictionary *d = tops[i];
            UIView *swatch = [[UIView alloc] init];
            swatch.backgroundColor = colors[i % colors.count];
            swatch.layer.cornerRadius = 3;
            swatch.translatesAutoresizingMaskIntoConstraints = NO;
            [swatch.widthAnchor constraintEqualToConstant:9].active = YES;
            [swatch.heightAnchor constraintEqualToConstant:9].active = YES;

            UILabel *name = XQLabel(S(d[@"name"]), XQFont(12.5, UIFontWeightRegular), UIColor.labelColor);
            name.lineBreakMode = NSLineBreakByTruncatingTail;

            double pct = (double)I(d[@"download_count"]) / (double)total * 100.0;
            UILabel *p = XQLabel([NSString stringWithFormat:@"%.0f%%", pct],
                                 XQFont(12, UIFontWeightMedium), UIColor.secondaryLabelColor);
            p.textAlignment = NSTextAlignmentRight;

            UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:
                                @[swatch, name, XQSpacer(), p]];
            row.axis = UILayoutConstraintAxisHorizontal;
            row.spacing = 9;
            row.alignment = UIStackViewAlignmentCenter;
            [list addArrangedSubview:row];
        }
    }
    return [self sectionCard:@"资源下载分布 · TOP 6" content:list];
}

- (UIView *)resetCard {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
    [btn setTitle:@"重置统计数据" forState:UIControlStateNormal];
    [btn setImage:[UIImage systemImageNamed:@"arrow.counterclockwise"] forState:UIControlStateNormal];
    btn.tintColor = UIColor.systemRedColor;
    btn.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
    btn.titleLabel.font = XQFont(14, UIFontWeightRegular);
    btn.imageEdgeInsets = UIEdgeInsetsMake(0, 0, 0, 8);
    btn.translatesAutoresizingMaskIntoConstraints = NO;
    [btn.heightAnchor constraintEqualToConstant:32].active = YES;
    [btn addTarget:self action:@selector(confirmReset) forControlEvents:UIControlEventTouchUpInside];
    return XQCard(btn);
}

#pragma mark - 动作

- (void)refreshTapped {
    if (self.refreshing) return;
    self.refreshing = YES;
    XQStore *store = [XQStore shared];
    [store loadStats:^(NSString *e1) {
        [store loadSettings:^(NSString *e2) {
            self.refreshing = NO;
            [self.refresh endRefreshing];
            if (e1 || e2) {
                NSError *err = [NSError errorWithDomain:@"XQ" code:0
                                              userInfo:@{NSLocalizedDescriptionKey: e1 ?: e2}];
                [store handle:err];
            }
        }];
    }];
}

- (void)confirmReset {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"重置统计"
                                                              message:@"累计访问与下载数据将清零，不可恢复。"
                                                       preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"重置" style:UIAlertActionStyleDestructive
                                       handler:^(UIAlertAction *act) {
        XQStore *store = [XQStore shared];
        [store resetStats:^(NSString *err) {
            if (err) {
                [store handle:[NSError errorWithDomain:@"XQ" code:0
                                            userInfo:@{NSLocalizedDescriptionKey: err}]];
                return;
            }
            [store show:@"已重置"];
        }];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

@end
