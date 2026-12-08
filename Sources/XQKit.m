#import "XQKit.h"
#import "XQAPI.h"
#import <PhotosUI/PhotosUI.h>

UIColor *XQAccent(void) { return [UIColor systemBlueColor]; }
UIColor *XQCardColor(void) { return [UIColor secondarySystemGroupedBackgroundColor]; }
UIColor *XQGroupedBG(void) { return [UIColor systemGroupedBackgroundColor]; }

UIFont *XQFont(CGFloat size, UIFontWeight weight) {
    return [UIFont systemFontOfSize:size weight:weight];
}

UILabel *XQLabel(NSString *text, UIFont *font, UIColor *color) {
    UILabel *l = [[UILabel alloc] init];
    l.text = text;
    l.font = font;
    l.textColor = color;
    l.numberOfLines = 1;
    return l;
}

UIView *XQSpacer(void) {
    UIView *v = [[UIView alloc] init];
    [v setContentHuggingPriority:1 forAxis:UILayoutConstraintAxisHorizontal];
    return v;
}

UIView *XQDivider(void) {
    UIView *v = [[UIView alloc] init];
    v.backgroundColor = [UIColor separatorColor];
    v.translatesAutoresizingMaskIntoConstraints = NO;
    [v.heightAnchor constraintEqualToConstant:0.5].active = YES;
    return v;
}

UIView *XQCard(UIView *content) {
    UIView *card = [[UIView alloc] init];
    card.backgroundColor = XQCardColor();
    card.layer.cornerRadius = 16;
    card.layer.cornerCurve = kCACornerCurveContinuous;
    card.translatesAutoresizingMaskIntoConstraints = NO;
    content.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:content];
    [NSLayoutConstraint activateConstraints:@[
        [content.topAnchor constraintEqualToAnchor:card.topAnchor constant:14],
        [content.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:14],
        [content.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-14],
        [content.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-14]
    ]];
    return card;
}

void XQToast(NSString *text) {
    if (text.length == 0) return;
    UIWindow *win = nil;
    for (UIScene *sc in UIApplication.sharedApplication.connectedScenes) {
        if (![sc isKindOfClass:[UIWindowScene class]]) continue;
        for (UIWindow *w in ((UIWindowScene *)sc).windows) {
            if (w.isKeyWindow) { win = w; break; }
        }
        if (win) break;
    }
    if (!win) return;

    UILabel *l = [[UILabel alloc] init];
    l.text = text;
    l.font = XQFont(14, UIFontWeightMedium);
    l.textColor = UIColor.whiteColor;
    l.textAlignment = NSTextAlignmentCenter;
    l.numberOfLines = 0;
    l.backgroundColor = [[UIColor blackColor] colorWithAlphaComponent:0.82];
    l.layer.cornerRadius = 18;
    l.layer.cornerCurve = kCACornerCurveContinuous;
    l.clipsToBounds = YES;
    l.alpha = 0;
    l.translatesAutoresizingMaskIntoConstraints = NO;
    [win addSubview:l];

    CGFloat maxW = win.bounds.size.width - 80;
    [NSLayoutConstraint activateConstraints:@[
        [l.centerXAnchor constraintEqualToAnchor:win.centerXAnchor],
        [l.bottomAnchor constraintEqualToAnchor:win.safeAreaLayoutGuide.bottomAnchor constant:-88],
        [l.widthAnchor constraintLessThanOrEqualToConstant:maxW]
    ]];

    [UIView animateWithDuration:0.2 animations:^{ l.alpha = 1; } completion:^(BOOL f) {
        [UIView animateWithDuration:0.25 delay:1.9 options:0 animations:^{ l.alpha = 0; }
                         completion:^(BOOL done) { [l removeFromSuperview]; }];
    }];
}

void XQAlert(UIViewController *vc, NSString *title, NSString *message) {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title
                                                              message:message
                                                       preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleCancel handler:nil]];
    [vc presentViewController:a animated:YES completion:nil];
}

#pragma mark - 远程图片

@interface XQRemoteImage ()
@property (nonatomic, strong) NSURLSessionDataTask *task;
@property (nonatomic, copy) NSString *current;
@end

@implementation XQRemoteImage

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.contentMode = UIViewContentModeScaleAspectFill;
        self.clipsToBounds = YES;
        self.backgroundColor = [UIColor tertiarySystemFillColor];
        _corner = 10;
        self.translatesAutoresizingMaskIntoConstraints = NO;
        [self setContentHuggingPriority:1 forAxis:UILayoutConstraintAxisHorizontal];
    }
    return self;
}

- (void)setCorner:(CGFloat)corner {
    _corner = corner;
    self.layer.cornerRadius = corner;
    self.layer.cornerCurve = kCACornerCurveContinuous;
}

- (void)setURLString:(NSString *)urlString {
    NSString *abs = [[XQAPI absoluteImage:urlString] copy];
    if ((abs.length == 0 && self.current.length == 0) ||
        [abs isEqualToString:self.current]) return;
    self.current = abs;
    [self.task cancel];
    self.image = nil;
    self.backgroundColor = [UIColor tertiarySystemFillColor];
    if (abs.length == 0) return;

    NSURL *u = [NSURL URLWithString:abs];
    if (!u) return;
    __weak typeof(self) weakSelf = self;
    NSURLRequest *req = [NSURLRequest requestWithURL:u cachePolicy:NSURLRequestReturnCacheDataElseLoad
                                         timeoutInterval:20];
    self.task = [NSURLSession.sharedSession dataTaskWithRequest:req
        completionHandler:^(NSData *data, NSURLResponse *resp, NSError *error) {
            if (!data || error) return;
            UIImage *img = [UIImage imageWithData:data];
            if (!img) return;
            dispatch_async(dispatch_get_main_queue(), ^{
                if ([weakSelf.current isEqualToString:abs]) {
                    weakSelf.image = img;
                    weakSelf.backgroundColor = [UIColor clearColor];
                }
            });
        }];
    [self.task resume];
}

@end

#pragma mark - 相册

static XQPhotoPicker *gPicker = nil;

@interface XQPhotoPicker () <PHPickerViewControllerDelegate>
@property (nonatomic, copy) void (^done)(NSArray<UIImage *> *);
@end

@implementation XQPhotoPicker

+ (void)presentFrom:(UIViewController *)vc
              limit:(NSInteger)limit
               done:(void (^)(NSArray<UIImage *> *))done {
    XQPhotoPicker *p = [XQPhotoPicker new];
    p.done = done;
    gPicker = p;

    PHPickerConfiguration *cfg = [[PHPickerConfiguration alloc] init];
    cfg.filter = PHPickerFilter.imagesFilter;
    cfg.selectionLimit = limit;
    PHPickerViewController *picker = [[PHPickerViewController alloc] initWithConfiguration:cfg];
    picker.delegate = p;
    [vc presentViewController:picker animated:YES completion:nil];
}

- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results {
    [picker dismissViewControllerAnimated:YES completion:nil];
    if (results.count == 0) { gPicker = nil; return; }

    NSMutableArray<UIImage *> *images = [NSMutableArray array];
    dispatch_group_t group = dispatch_group_create();
    for (PHPickerResult *r in results) {
        if (![r.itemProvider canLoadObjectOfClass:[UIImage class]]) continue;
        dispatch_group_enter(group);
        [r.itemProvider loadObjectOfClass:[UIImage class]
                        completionHandler:^(id<NSItemProviderReading> obj, NSError *error) {
            if ([obj isKindOfClass:[UIImage class]]) {
                @synchronized (images) { [images addObject:(UIImage *)obj]; }
            }
            dispatch_group_leave(group);
        }];
    }
    __weak typeof(self) weakSelf = self;
    dispatch_group_notify(group, dispatch_get_main_queue(), ^{
        void (^cb)(NSArray<UIImage *> *) = weakSelf.done;
        gPicker = nil;
        if (cb) cb(images);
    });
}

@end

#pragma mark - 输入框

@implementation XQField

+ (instancetype)fieldWithPlaceholder:(NSString *)placeholder {
    XQField *f = [[XQField alloc] init];
    f.placeholder = placeholder;
    f.font = XQFont(15, UIFontWeightRegular);
    f.borderStyle = UITextBorderStyleNone;
    f.clearButtonMode = UITextFieldViewModeWhileEditing;
    f.autocapitalizationType = UITextAutocapitalizationTypeNone;
    f.autocorrectionType = UITextAutocorrectionTypeNo;
    f.translatesAutoresizingMaskIntoConstraints = NO;
    [f.heightAnchor constraintGreaterThanOrEqualToConstant:30].active = YES;
    return f;
}

@end
