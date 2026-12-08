#import "XQStore.h"
#import "XQAPI.h"

NSString *const XQStoreChanged = @"XQStoreChanged";

static NSString *S(id v) {
    if ([v isKindOfClass:[NSString class]]) return v;
    if (v == nil || v == [NSNull null]) return @"";
    return [v description];
}
static NSInteger I(id v) { return [v isKindOfClass:[NSNumber class]] ? [v integerValue] : 0; }
static BOOL B(id v) { return [v isKindOfClass:[NSNumber class]] ? [v boolValue] : NO; }
static NSArray *A(id v) { return [v isKindOfClass:[NSArray class]] ? v : @[]; }
static NSDictionary *D(id v) { return [v isKindOfClass:[NSDictionary class]] ? v : @{}; }

@interface XQStore ()
@property (nonatomic, strong) NSTimer *toastTimer;
@end

@implementation XQStore

+ (instancetype)shared {
    static XQStore *s = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [XQStore new]; });
    return s;
}

- (instancetype)init {
    if ((self = [super init])) {
        _stats = @{};
        _apps = @[];
        _tags = @[];
        _carousel = @[];
        _settings = @{};
        _booting = YES;
    }
    return self;
}

- (void)notify {
    [[NSNotificationCenter defaultCenter] postNotificationName:XQStoreChanged object:nil];
}

#pragma mark - 启动 / 登录

- (void)boot:(void (^)(void))done {
    self.booting = YES;
    [self notify];
    __weak typeof(self) weakSelf = self;
    [[XQAPI shared] refreshCSRF:^(BOOL ok) {
        if (!ok) {
            weakSelf.loggedIn = NO;
            weakSelf.booting = NO;
            [weakSelf notify];
            done();
            return;
        }
        [weakSelf reloadAll:^(NSString *err) {
            weakSelf.loggedIn = (err == nil);
            weakSelf.booting = NO;
            [weakSelf notify];
            done();
        }];
    }];
}

- (void)loginUser:(NSString *)user
         password:(NSString *)password
          captcha:(NSString *)captcha
       completion:(void (^)(NSString * _Nullable))done {
    __weak typeof(self) weakSelf = self;
    [[XQAPI shared] loginUser:user password:password captcha:captcha completion:^(NSString *err) {
        if (err) { done(err); return; }
        [weakSelf reloadAll:^(NSString *e) {
            if (e) { done(e); return; }
            weakSelf.loggedIn = YES;
            [weakSelf notify];
            done(nil);
        }];
    }];
}

- (void)logout:(void (^)(void))done {
    [[XQAPI shared] logout:^{
        self.loggedIn = NO;
        self.stats = @{};
        self.apps = @[];
        self.tags = @[];
        self.carousel = @[];
        self.settings = @{};
        [self notify];
        if (done) done();
    }];
}

#pragma mark - 加载

- (void)reloadAll:(void (^)(NSString * _Nullable))done {
    self.loading = YES;
    [self notify];
    __weak typeof(self) weakSelf = self;
    [self loadStats:^(NSString *e1) {
        if (e1) { weakSelf.loading = NO; [weakSelf notify]; done(e1); return; }
        [weakSelf loadApps:^(NSString *e2) {
            if (e2) { weakSelf.loading = NO; [weakSelf notify]; done(e2); return; }
            [weakSelf loadTags:^(NSString *e3) {
                if (e3) { weakSelf.loading = NO; [weakSelf notify]; done(e3); return; }
                [weakSelf loadCarousel:^(NSString *e4) {
                    if (e4) { weakSelf.loading = NO; [weakSelf notify]; done(e4); return; }
                    [weakSelf loadSettings:^(NSString *e5) {
                        weakSelf.loading = NO;
                        [weakSelf notify];
                        done(e5);
                    }];
                }];
            }];
        }];
    }];
}

- (void)loadStats:(void (^)(NSString * _Nullable))done {
    __weak typeof(self) weakSelf = self;
    [[XQAPI shared] call:@"get_stats" fields:@[] files:@[] completion:^(NSDictionary *json, NSError *err) {
        if (err) { done(err.localizedDescription); return; }
        id d = json[@"data"];
        weakSelf.stats = D(d);
        [weakSelf notify];
        done(nil);
    }];
}

- (void)loadApps:(void (^)(NSString * _Nullable))done {
    __weak typeof(self) weakSelf = self;
    [[XQAPI shared] call:@"get_apps" fields:@[] files:@[] completion:^(NSDictionary *json, NSError *err) {
        if (err) { done(err.localizedDescription); return; }
        weakSelf.apps = A(json[@"data"]);
        [weakSelf notify];
        done(nil);
    }];
}

- (void)loadTags:(void (^)(NSString * _Nullable))done {
    __weak typeof(self) weakSelf = self;
    [[XQAPI shared] call:@"get_tags" fields:@[] files:@[] completion:^(NSDictionary *json, NSError *err) {
        if (err) { done(err.localizedDescription); return; }
        weakSelf.tags = A(json[@"data"]);
        [weakSelf notify];
        done(nil);
    }];
}

- (void)loadCarousel:(void (^)(NSString * _Nullable))done {
    __weak typeof(self) weakSelf = self;
    [[XQAPI shared] call:@"get_carousel" fields:@[] files:@[] completion:^(NSDictionary *json, NSError *err) {
        if (err) { done(err.localizedDescription); return; }
        weakSelf.carousel = A(json[@"data"]);
        [weakSelf notify];
        done(nil);
    }];
}

- (void)loadSettings:(void (^)(NSString * _Nullable))done {
    __weak typeof(self) weakSelf = self;
    [[XQAPI shared] call:@"get_data" fields:@[] files:@[] completion:^(NSDictionary *json, NSError *err) {
        if (err) { done(err.localizedDescription); return; }
        NSDictionary *data = D(json[@"data"]);
        weakSelf.settings = D(data[@"settings"]);
        [weakSelf notify];
        done(nil);
    }];
}

#pragma mark - 应用

- (NSArray<NSArray<NSString *> *> *)fieldsForApp:(NSDictionary *)item {
    NSString *tag = S(item[@"tag"]);
    NSString *tagName = S(item[@"tag_name"]);
    if (tagName.length == 0) tagName = [self tagNameFor:tag];
    return @[
        @[@"id", [NSString stringWithFormat:@"%ld", (long)I(item[@"id"])]],
        @[@"name", S(item[@"name"])],
        @[@"tag", tag],
        @[@"tag_name", tagName],
        @[@"desc", S(item[@"desc"])],
        @[@"download_url", S(item[@"download_url"])],
        @[@"detail", S(item[@"detail"])],
        @[@"system_req", S(item[@"system_req"])],
        @[@"sort", [NSString stringWithFormat:@"%ld", (long)I(item[@"sort"])]],
        @[@"is_top", B(item[@"is_top"]) ? @"1" : @""],
        @[@"no_track", B(item[@"no_track"]) ? @"1" : @""]
    ];
}

- (void)saveApp:(NSDictionary *)item
      iconImage:(UIImage *)iconImage
       newShots:(NSArray<UIImage *> *)newShots
     keptShots:(NSArray<NSString *> *)keptShots
     completion:(void (^)(NSString * _Nullable))done {
    NSMutableArray *fields = [NSMutableArray arrayWithArray:[self fieldsForApp:item]];

    NSString *icon = S(item[@"icon"]);
    if (!iconImage && [icon hasPrefix:@"http"]) {
        [fields addObject:@[@"icon_url", icon]];
    }
    if (keptShots.count > 0) {
        NSData *d = [NSJSONSerialization dataWithJSONObject:keptShots options:0 error:nil];
        if (d) {
            NSString *s = [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding];
            if (s) [fields addObject:@[@"screenshot_urls", s]];
        }
    }

    NSMutableArray<XQUpload *> *files = [NSMutableArray array];
    if (iconImage) {
        NSData *d = UIImageJPEGRepresentation(iconImage, 0.88);
        if (d) [files addObject:[XQUpload field:@"icon_file" filename:@"icon.jpg" mime:@"image/jpeg" data:d]];
    }
    [newShots enumerateObjectsUsingBlock:^(UIImage *shot, NSUInteger i, BOOL *stop) {
        NSData *d = UIImageJPEGRepresentation(shot, 0.88);
        if (d) {
            [files addObject:[XQUpload field:@"screenshot_files[]"
                                   filename:[NSString stringWithFormat:@"shot%lu.jpg", (unsigned long)i]
                                       mime:@"image/jpeg" data:d]];
        }
    }];

    __weak typeof(self) weakSelf = self;
    [[XQAPI shared] run:@"save_app" fields:fields files:files completion:^(NSString *msg, NSError *err) {
        if (err) { done(err.localizedDescription); return; }
        [weakSelf loadApps:^(NSString *e1) {
            [weakSelf loadTags:^(NSString *e2) {
                done(e1 ?: e2);
            }];
        }];
    }];
}

- (void)deleteApp:(NSDictionary *)item completion:(void (^)(NSString * _Nullable))done {
    NSString *fid = [NSString stringWithFormat:@"%ld", (long)I(item[@"id"])];
    __weak typeof(self) weakSelf = self;
    [[XQAPI shared] run:@"delete_app" fields:@[@[@"id", fid]] files:@[] completion:^(NSString *msg, NSError *err) {
        if (err) { done(err.localizedDescription); return; }
        [weakSelf loadApps:^(NSString *e) { done(e); }];
    }];
}

#pragma mark - 轮播

- (void)saveCarousel:(NSDictionary *)item
               image:(UIImage *)image
          completion:(void (^)(NSString * _Nullable))done {
    NSMutableArray *fields = [NSMutableArray arrayWithArray:@[
        @[@"id", [NSString stringWithFormat:@"%ld", (long)I(item[@"id"])]],
        @[@"link_type", S(item[@"link_type"]).length ? S(item[@"link_type"]) : @"none"],
        @[@"link_value", S(item[@"link_value"])],
        @[@"resource_id", [NSString stringWithFormat:@"%ld", (long)I(item[@"resource_id"])]],
        @[@"sort", [NSString stringWithFormat:@"%ld", (long)I(item[@"sort"])]]
    ]];

    NSMutableArray<XQUpload *> *files = [NSMutableArray array];
    if (image) {
        NSData *d = UIImageJPEGRepresentation(image, 0.9);
        if (d) [files addObject:[XQUpload field:@"image_file" filename:@"carousel.jpg" mime:@"image/jpeg" data:d]];
    } else if (S(item[@"image"]).length > 0) {
        [fields addObject:@[@"image_url", S(item[@"image"])]];
    }

    __weak typeof(self) weakSelf = self;
    [[XQAPI shared] run:@"save_carousel" fields:fields files:files completion:^(NSString *msg, NSError *err) {
        if (err) { done(err.localizedDescription); return; }
        [weakSelf loadCarousel:^(NSString *e) { done(e); }];
    }];
}

- (void)deleteCarousel:(NSDictionary *)item completion:(void (^)(NSString * _Nullable))done {
    NSString *fid = [NSString stringWithFormat:@"%ld", (long)I(item[@"id"])];
    __weak typeof(self) weakSelf = self;
    [[XQAPI shared] run:@"delete_carousel" fields:@[@[@"id", fid]] files:@[] completion:^(NSString *msg, NSError *err) {
        if (err) { done(err.localizedDescription); return; }
        [weakSelf loadCarousel:^(NSString *e) { done(e); }];
    }];
}

#pragma mark - 标签 / 设置 / 账号

- (void)saveTags:(NSArray<NSDictionary *> *)list completion:(void (^)(NSString * _Nullable))done {
    NSData *d = [NSJSONSerialization dataWithJSONObject:list options:0 error:nil];
    if (!d) { done(@"标签序列化失败"); return; }
    NSString *s = [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding];
    __weak typeof(self) weakSelf = self;
    [[XQAPI shared] run:@"save_tags" fields:@[@[@"tags", s ?: @"[]"]] files:@[] completion:^(NSString *msg, NSError *err) {
        if (err) { done(err.localizedDescription); return; }
        [weakSelf loadTags:^(NSString *e) { done(e); }];
    }];
}

- (void)saveSettingsWebTitle:(NSString *)webTitle
                   homeTitle:(NSString *)homeTitle
                      search:(NSString *)search
                        icon:(UIImage *)icon
                  completion:(void (^)(NSString * _Nullable))done {
    NSMutableArray<XQUpload *> *files = [NSMutableArray array];
    if (icon) {
        NSData *d = UIImageJPEGRepresentation(icon, 0.9);
        if (d) [files addObject:[XQUpload field:@"apple_icon_file" filename:@"apple.jpg" mime:@"image/jpeg" data:d]];
    }
    NSArray *fields = @[@[@"web_title", webTitle ?: @""],
                        @[@"home_title", homeTitle ?: @""],
                        @[@"search_placeholder", search ?: @""]];
    __weak typeof(self) weakSelf = self;
    [[XQAPI shared] run:@"save_settings" fields:fields files:files completion:^(NSString *msg, NSError *err) {
        if (err) { done(err.localizedDescription); return; }
        [weakSelf loadSettings:^(NSString *e) { done(e); }];
    }];
}

- (void)changeCredentialsOldUser:(NSString *)oldUser
                         oldPass:(NSString *)oldPass
                         newUser:(NSString *)newUser
                         newPass:(NSString *)newPass
                      completion:(void (^)(NSString * _Nullable))done {
    NSArray *fields = @[@[@"old_username", oldUser ?: @""],
                        @[@"old_password", oldPass ?: @""],
                        @[@"new_username", newUser ?: @""],
                        @[@"new_password", newPass ?: @""]];
    [[XQAPI shared] run:@"change_credentials" fields:fields files:@[] completion:^(NSString *msg, NSError *err) {
        if (err) { done(err.localizedDescription); return; }
        done(nil);
    }];
}

- (void)resetStats:(void (^)(NSString * _Nullable))done {
    __weak typeof(self) weakSelf = self;
    [[XQAPI shared] run:@"reset_stats" fields:@[] files:@[] completion:^(NSString *msg, NSError *err) {
        if (err) { done(err.localizedDescription); return; }
        [weakSelf loadStats:^(NSString *e) { done(e); }];
    }];
}

#pragma mark - 辅助

- (NSArray<NSDictionary *> *)tagsWithoutAll {
    NSMutableArray *out = [NSMutableArray array];
    for (NSDictionary *t in self.tags) {
        if (![S(t[@"value"]) isEqualToString:@"all"]) [out addObject:t];
    }
    return out;
}

- (NSString *)tagNameFor:(NSString *)value {
    for (NSDictionary *t in self.tags) {
        if ([S(t[@"value"]) isEqualToString:value]) return S(t[@"name"]);
    }
    return value ?: @"";
}

- (NSInteger)downloadCountOf:(NSDictionary *)app {
    return I(app[@"download_count"]);
}

- (NSInteger)visitTotal {
    return I(self.stats[@"total_visits"]);
}

- (void)show:(NSString *)msg {
    [self.toastTimer invalidate];
    self.toast = msg;
    [self notify];
    __weak typeof(self) weakSelf = self;
    self.toastTimer = [NSTimer scheduledTimerWithTimeInterval:2.2 repeats:NO block:^(NSTimer *t) {
        weakSelf.toast = nil;
        [weakSelf notify];
    }];
}

- (void)handle:(NSError *)err {
    if (err.code == 401) {
        self.loggedIn = NO;
        [self notify];
        [self show:@"会话已失效，请重新登录"];
        return;
    }
    [self show:err.localizedDescription];
}

@end
