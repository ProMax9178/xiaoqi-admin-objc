#import "XQAppsViewController.h"
#import <objc/runtime.h>
#import "XQKit.h"
#import "XQStore.h"
#import "XQAppEditViewController.h"

static NSString *S(id v) {
    if ([v isKindOfClass:[NSString class]]) return v;
    if (v == nil || v == [NSNull null]) return @"";
    return [v description];
}
static NSInteger I(id v) { return [v isKindOfClass:[NSNumber class]] ? [v integerValue] : 0; }
static BOOL B(id v) { return [v isKindOfClass:[NSNumber class]] ? [v boolValue] : NO; }

#pragma mark - 单元格

@interface XQAppCell : UITableViewCell
@property (nonatomic, strong) XQRemoteImage *icon;
@property (nonatomic, strong) UILabel *name;
@property (nonatomic, strong) UILabel *topBadge;
@property (nonatomic, strong) UILabel *desc;
@property (nonatomic, strong) UILabel *meta;
@property (nonatomic, strong) UIImageView *chevron;
@property (nonatomic, strong) UIView *card;
@end

@implementation XQAppCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    if ((self = [super initWithStyle:style reuseIdentifier:reuseIdentifier])) {
        self.backgroundColor = UIColor.clearColor;
        self.selectionStyle = UITableViewCellSelectionStyleNone;
        self.contentView.backgroundColor = UIColor.clearColor;

        _card = [[UIView alloc] init];
        _card.backgroundColor = XQCardColor();
        _card.layer.cornerRadius = 15;
        _card.layer.cornerCurve = kCACornerCurveContinuous;
        _card.translatesAutoresizingMaskIntoConstraints = NO;
        [self.contentView addSubview:_card];

        _icon = [[XQRemoteImage alloc] init];
        _icon.corner = 12;
        [_card addSubview:_icon];

        _name = XQLabel(@"", XQFont(15, UIFontWeightSemibold), UIColor.labelColor);
        _name.lineBreakMode = NSLineBreakByTruncatingTail;

        _topBadge = XQLabel(@"置顶", XQFont(9, UIFontWeightBold), UIColor.whiteColor);
        _topBadge.textAlignment = NSTextAlignmentCenter;
        _topBadge.backgroundColor = UIColor.systemOrangeColor;
        _topBadge.layer.cornerRadius = 6;
        _topBadge.clipsToBounds = YES;
        _topBadge.translatesAutoresizingMaskIntoConstraints = NO;
        [_topBadge.widthAnchor constraintEqualToConstant:28].active = YES;
        [_topBadge.heightAnchor constraintEqualToConstant:13].active = YES;

        UIStackView *titleRow = [[UIStackView alloc] initWithArrangedSubviews:@[_name, _topBadge, XQSpacer()]];
        titleRow.axis = UILayoutConstraintAxisHorizontal;
        titleRow.spacing = 5;
        titleRow.alignment = UIStackViewAlignmentCenter;

        _desc = XQLabel(@"", XQFont(12, UIFontWeightRegular), UIColor.secondaryLabelColor);
        _desc.lineBreakMode = NSLineBreakByTruncatingTail;

        _meta = XQLabel(@"", XQFont(10.5, UIFontWeightRegular), UIColor.tertiaryLabelColor);
        _meta.lineBreakMode = NSLineBreakByTruncatingTail;

        UIStackView *col = [[UIStackView alloc] initWithArrangedSubviews:@[titleRow, _desc, _meta]];
        col.axis = UILayoutConstraintAxisVertical;
        col.spacing = 4;
        col.translatesAutoresizingMaskIntoConstraints = NO;
        [_card addSubview:col];

        _chevron = [[UIImageView alloc] initWithImage:
                    [[UIImage systemImageNamed:@"chevron.right"]
                     imageWithConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:12 weight:UIImageSymbolWeightSemibold]]];
        _chevron.tintColor = UIColor.quaternaryLabelColor;
        _chevron.translatesAutoresizingMaskIntoConstraints = NO;
        [_card addSubview:_chevron];

        [NSLayoutConstraint activateConstraints:@[
            [_card.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:5],
            [_card.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-5],
            [_card.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor],
            [_card.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor],

            [_icon.leadingAnchor constraintEqualToAnchor:_card.leadingAnchor constant:11],
            [_icon.centerYAnchor constraintEqualToAnchor:_card.centerYAnchor],
            [_icon.widthAnchor constraintEqualToConstant:54],
            [_icon.heightAnchor constraintEqualToConstant:54],

            [col.leadingAnchor constraintEqualToAnchor:_icon.trailingAnchor constant:12],
            [col.centerYAnchor constraintEqualToAnchor:_card.centerYAnchor],
            [col.topAnchor constraintGreaterThanOrEqualToAnchor:_card.topAnchor constant:11],
            [col.bottomAnchor constraintLessThanOrEqualToAnchor:_card.bottomAnchor constant:-11],

            [_chevron.leadingAnchor constraintEqualToAnchor:col.trailingAnchor constant:4],
            [_chevron.trailingAnchor constraintEqualToAnchor:_card.trailingAnchor constant:-11],
            [_chevron.centerYAnchor constraintEqualToAnchor:_card.centerYAnchor]
        ]];
    }
    return self;
}

@end

#pragma mark - 列表

@interface XQAppsViewController () <UITableViewDataSource, UITableViewDelegate, UISearchResultsUpdating>
@property (nonatomic, strong) UITableView *table;
@property (nonatomic, strong) UISearchController *search;
@property (nonatomic, strong) UIScrollView *chipScroll;
@property (nonatomic, strong) UIStackView *chipStack;
@property (nonatomic, copy) NSString *tagFilter;
@property (nonatomic, copy) NSString *query;
@property (nonatomic, strong) UILabel *emptyLabel;
@end

@implementation XQAppsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"应用";
    self.view.backgroundColor = XQGroupedBG();
    self.tagFilter = @"all";
    self.query = @"";

    self.navigationItem.rightBarButtonItem =
        [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"plus.circle.fill"]
                                         style:UIBarButtonItemStylePlain
                                        target:self action:@selector(addTapped)];

    self.table = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.table.translatesAutoresizingMaskIntoConstraints = NO;
    self.table.backgroundColor = UIColor.clearColor;
    self.table.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.table.dataSource = self;
    self.table.delegate = self;
    self.table.rowHeight = UITableViewAutomaticDimension;
    self.table.estimatedRowHeight = 84;
    self.table.contentInset = UIEdgeInsetsMake(0, 16, 24, 16);
    [self.table registerClass:[XQAppCell class] forCellReuseIdentifier:@"app"];
    [self.view addSubview:self.table];

    [NSLayoutConstraint activateConstraints:@[
        [self.table.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [self.table.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.table.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.table.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor]
    ]];

    UIRefreshControl *rc = [[UIRefreshControl alloc] init];
    [rc addTarget:self action:@selector(pullRefresh) forControlEvents:UIControlEventValueChanged];
    self.table.refreshControl = rc;

    self.search = [[UISearchController alloc] initWithSearchResultsController:nil];
    self.search.searchResultsUpdater = self;
    self.search.obscuresBackgroundDuringPresentation = NO;
    self.search.searchBar.placeholder = @"搜索资源名或描述";
    self.navigationItem.searchController = self.search;
    self.navigationItem.hidesSearchBarWhenScrolling = NO;
    self.definesPresentationContext = YES;

    self.emptyLabel = XQLabel(@"", XQFont(14, UIFontWeightRegular), UIColor.secondaryLabelColor);
    self.emptyLabel.textAlignment = NSTextAlignmentCenter;
    self.emptyLabel.numberOfLines = 0;

    [self buildChips];
    [self.table setTableHeaderView:[self headerView]];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(refreshUI)
                                                 name:XQStoreChanged
                                               object:nil];
    [self refreshUI];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (UIView *)headerView {
    UIView *box = [[UIView alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 44)];
    self.chipScroll = [[UIScrollView alloc] init];
    self.chipScroll.showsHorizontalScrollIndicator = NO;
    self.chipScroll.translatesAutoresizingMaskIntoConstraints = NO;
    [box addSubview:self.chipScroll];

    self.chipStack = [[UIStackView alloc] init];
    self.chipStack.axis = UILayoutConstraintAxisHorizontal;
    self.chipStack.spacing = 8;
    self.chipStack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.chipScroll addSubview:self.chipStack];

    [NSLayoutConstraint activateConstraints:@[
        [self.chipScroll.topAnchor constraintEqualToAnchor:box.topAnchor],
        [self.chipScroll.leadingAnchor constraintEqualToAnchor:box.leadingAnchor],
        [self.chipScroll.trailingAnchor constraintEqualToAnchor:box.trailingAnchor],
        [self.chipScroll.bottomAnchor constraintEqualToAnchor:box.bottomAnchor],
        [self.chipScroll.heightAnchor constraintEqualToConstant:44],

        [self.chipStack.topAnchor constraintEqualToAnchor:self.chipScroll.topAnchor constant:4],
        [self.chipStack.bottomAnchor constraintEqualToAnchor:self.chipScroll.bottomAnchor constant:-4],
        [self.chipStack.leadingAnchor constraintEqualToAnchor:self.chipScroll.leadingAnchor],
        [self.chipStack.trailingAnchor constraintEqualToAnchor:self.chipScroll.trailingAnchor],
        [self.chipStack.heightAnchor constraintEqualToAnchor:self.chipScroll.heightAnchor constant:-8]
    ]];
    return box;
}

#pragma mark - 筛选条

- (void)buildChips {
    for (UIView *v in [self.chipStack.arrangedSubviews copy]) {
        [self.chipStack removeArrangedSubview:v];
        [v removeFromSuperview];
    }
    XQStore *store = [XQStore shared];

    NSMutableArray *items = [NSMutableArray array];
    [items addObject:@{@"name": @"全部", @"value": @"all"}];
    for (NSDictionary *t in [store tagsWithoutAll]) [items addObject:t];

    for (NSDictionary *t in items) {
        NSString *value = S(t[@"value"]);
        NSString *name = S(t[@"name"]);
        NSInteger count = 0;
        if ([value isEqualToString:@"all"]) count = (NSInteger)store.apps.count;
        else {
            for (NSDictionary *a in store.apps) {
                if ([S(a[@"tag"]) isEqualToString:value]) count++;
            }
        }
        [self.chipStack addArrangedSubview:[self chip:name value:value count:count]];
    }
}

- (UIView *)chip:(NSString *)title value:(NSString *)value count:(NSInteger)count {
    BOOL active = [self.tagFilter isEqualToString:value];
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:[NSString stringWithFormat:@"%@  %ld", title, (long)count] forState:UIControlStateNormal];
    b.titleLabel.font = XQFont(13, active ? UIFontWeightSemibold : UIFontWeightRegular);
    [b setTitleColor:active ? UIColor.whiteColor : UIColor.labelColor forState:UIControlStateNormal];
    b.backgroundColor = active ? XQAccent() : XQCardColor();
    b.layer.cornerRadius = 15;
    b.layer.cornerCurve = kCACornerCurveContinuous;
    b.contentEdgeInsets = UIEdgeInsetsMake(7, 13, 7, 13);
    b.tag = (NSInteger)[[XQStore shared].tags indexOfObjectPassingTest:^BOOL(NSDictionary *t, NSUInteger i, BOOL *stop) {
        return [S(t[@"value"]) isEqualToString:value];
    }];
    [b addTarget:self action:@selector(chipTapped:) forControlEvents:UIControlEventTouchUpInside];
    objc_setAssociatedObject(b, "xq.value", value, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return b;
}

- (void)chipTapped:(UIButton *)sender {
    NSString *value = objc_getAssociatedObject(sender, "xq.value");
    self.tagFilter = value.length > 0 ? value : @"all";
    [self refreshUI];
}

#pragma mark - 数据

- (NSArray<NSDictionary *> *)filteredApps {
    XQStore *store = [XQStore shared];
    NSMutableArray *list = [NSMutableArray array];

    for (NSDictionary *a in store.apps) {
        if (![self.tagFilter isEqualToString:@"all"] &&
            ![S(a[@"tag"]) isEqualToString:self.tagFilter]) continue;
        NSString *q = [self.query stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if (q.length > 0) {
            NSString *name = S(a[@"name"]);
            NSString *desc = S(a[@"desc"]);
            BOOL hit = [name rangeOfString:q options:NSCaseInsensitiveSearch].location != NSNotFound ||
                       [desc rangeOfString:q options:NSCaseInsensitiveSearch].location != NSNotFound;
            if (!hit) continue;
        }
        [list addObject:a];
    }

    [list sortUsingComparator:^NSComparisonResult(NSDictionary *x, NSDictionary *y) {
        NSInteger tx = B(x[@"is_top"]) ? 1 : 0;
        NSInteger ty = B(y[@"is_top"]) ? 1 : 0;
        if (tx != ty) return tx > ty ? NSOrderedAscending : NSOrderedDescending;
        NSInteger sx = I(x[@"sort"]);
        NSInteger sy = I(y[@"sort"]);
        if (sx != sy) return sx < sy ? NSOrderedAscending : NSOrderedDescending;
        NSInteger ix = I(x[@"id"]);
        NSInteger iy = I(y[@"id"]);
        if (ix == iy) return NSOrderedSame;
        return ix > iy ? NSOrderedAscending : NSOrderedDescending;
    }];
    return list;
}

- (void)refreshUI {
    [self buildChips];
    [self.table reloadData];
    [self updateEmpty];
}

- (void)updateEmpty {
    NSArray *list = [self filteredApps];
    if (list.count == 0) {
        NSString *text = [XQStore shared].apps.count == 0 ? @"还没有资源，点右上角新增" : @"没有匹配的结果";
        self.emptyLabel.text = text;
        self.table.backgroundView = self.emptyLabel;
    } else {
        self.table.backgroundView = nil;
    }
}

#pragma mark - 刷新

- (void)pullRefresh {
    XQStore *store = [XQStore shared];
    [store loadApps:^(NSString *err) {
        [self.table.refreshControl endRefreshing];
        if (err) {
            [store handle:[NSError errorWithDomain:@"XQ" code:0
                                        userInfo:@{NSLocalizedDescriptionKey: err}]];
        }
    }];
}

- (void)updateSearchResultsForSearchController:(UISearchController *)searchController {
    self.query = searchController.searchBar.text ?: @"";
    [self.table reloadData];
    [self updateEmpty];
}

#pragma mark - 表格

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)[self filteredApps].count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    XQAppCell *cell = [tableView dequeueReusableCellWithIdentifier:@"app" forIndexPath:indexPath];
    NSDictionary *app = [self filteredApps][(NSUInteger)indexPath.row];
    XQStore *store = [XQStore shared];

    [cell.icon setURLString:S(app[@"icon"])];
    cell.name.text = S(app[@"name"]);
    cell.topBadge.hidden = !B(app[@"is_top"]);

    NSString *desc = S(app[@"desc"]);
    if (desc.length == 0) desc = S(app[@"detail"]);
    cell.desc.text = desc;
    cell.desc.hidden = desc.length == 0;

    NSMutableArray *meta = [NSMutableArray array];
    [meta addObject:[NSString stringWithFormat:@"↓ %ld", (long)I(app[@"download_count"])]];
    [meta addObject:[NSString stringWithFormat:@"点击 %ld", (long)I(app[@"click_count"])]];
    NSString *tagName = [store tagNameFor:S(app[@"tag"])];
    if (tagName.length > 0) [meta addObject:tagName];
    if (B(app[@"no_track"])) [meta addObject:@"免统计"];
    cell.meta.text = [meta componentsJoinedByString:@"  ·  "];

    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NSDictionary *app = [self filteredApps][(NSUInteger)indexPath.row];
    [self openEditor:app isNew:NO];
}

- (UISwipeActionsConfiguration *)tableView:(UITableView *)tableView
    trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)indexPath {
    NSDictionary *app = [self filteredApps][(NSUInteger)indexPath.row];
    __weak typeof(self) weakSelf = self;

    UIContextualAction *del = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleDestructive
                                                                      title:@"删除"
                                                                    handler:^(UIContextualAction *a, UIView *v, void (^done)(BOOL)) {
        [weakSelf confirmDelete:app];
        done(YES);
    }];
    UIContextualAction *edit = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleNormal
                                                                       title:@"编辑"
                                                                     handler:^(UIContextualAction *a, UIView *v, void (^done)(BOOL)) {
        [weakSelf openEditor:app isNew:NO];
        done(YES);
    }];
    edit.backgroundColor = XQAccent();
    return [UISwipeActionsConfiguration configurationWithActions:@[del, edit]];
}

#pragma mark - 动作

- (void)addTapped {
    [self openEditor:nil isNew:YES];
}

- (void)openEditor:(NSDictionary *)item isNew:(BOOL)isNew {
    XQAppEditViewController *vc = [[XQAppEditViewController alloc] initWithItem:item isNew:isNew];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    [self presentViewController:nav animated:YES completion:nil];
}

- (void)confirmDelete:(NSDictionary *)app {
    NSString *name = S(app[@"name"]);
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"删除资源"
                                                              message:[NSString stringWithFormat:@"确定删除「%@」？此操作不可撤销。", name]
                                                       preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [a addAction:[UIAlertAction actionWithTitle:@"删除" style:UIAlertActionStyleDestructive
                                       handler:^(UIAlertAction *act) {
        XQStore *store = [XQStore shared];
        [store deleteApp:app completion:^(NSString *err) {
            if (err) {
                [store handle:[NSError errorWithDomain:@"XQ" code:0
                                            userInfo:@{NSLocalizedDescriptionKey: err}]];
                return;
            }
            [store show:@"已删除"];
            [weakSelf refreshUI];
        }];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

@end
