#import "XQAPI.h"

NSString *const XQErrorDomain = @"XQErrorDomain";

static NSString *const kHost = @"https://6778.top";
static NSString *const kAdminPath = @"/Admins/";
static NSString *const kUA = @"XiaoQiAdmin/1.0 (iPhone; iOS 15.0)";

@implementation XQUpload
+ (instancetype)field:(NSString *)field filename:(NSString *)name mime:(NSString *)mime data:(NSData *)data {
    XQUpload *u = [XQUpload new];
    u.field = field;
    u.filename = name;
    u.mime = mime;
    u.data = data;
    return u;
}
@end

@interface XQAPI ()
@property (nonatomic, strong) NSURLSession *session;
@end

@implementation XQAPI

+ (instancetype)shared {
    static XQAPI *s = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [XQAPI new]; });
    return s;
}

- (instancetype)init {
    if ((self = [super init])) {
        NSURLSessionConfiguration *cfg = [NSURLSessionConfiguration defaultSessionConfiguration];
        cfg.HTTPCookieStorage = [NSHTTPCookieStorage sharedHTTPCookieStorage];
        cfg.HTTPShouldSetCookies = YES;
        cfg.HTTPCookieAcceptPolicy = NSHTTPCookieAcceptPolicyAlways;
        cfg.timeoutIntervalForRequest = 30;
        cfg.timeoutIntervalForResource = 60;
        cfg.requestCachePolicy = NSURLRequestReloadIgnoringLocalCacheData;
        _session = [NSURLSession sessionWithConfiguration:cfg];
        _csrf = @"";
    }
    return self;
}

#pragma mark - 错误

static NSError *XQErr(NSInteger code, NSString *msg) {
    NSString *m = msg.length > 0 ? msg : @"操作失败";
    return [NSError errorWithDomain:XQErrorDomain code:code
                           userInfo:@{NSLocalizedDescriptionKey: m}];
}

#pragma mark - 请求

- (NSString *)esc:(NSString *)s {
    return [s stringByReplacingOccurrencesOfString:@"\"" withString:@"\\\""] ?: @"";
}

- (void)perform:(NSString *)urlStr
         fields:(NSArray<NSArray<NSString *> *> *)fields
          files:(NSArray<XQUpload *> *)files
     completion:(void (^)(NSData * _Nullable data, NSError * _Nullable err))done {
    NSURL *u = [NSURL URLWithString:urlStr];
    if (!u) { done(nil, XQErr(0, @"地址无效")); return; }

    NSString *boundary = [NSString stringWithFormat:@"----XQBoundary%@",
                          [[NSUUID UUID].UUIDString stringByReplacingOccurrencesOfString:@"-" withString:@""]];
    NSMutableData *body = [NSMutableData data];

    void (^append)(NSString *) = ^(NSString *s) {
        NSData *d = [s dataUsingEncoding:NSUTF8StringEncoding];
        if (d) [body appendData:d];
    };

    for (NSArray<NSString *> *kv in fields) {
        if (kv.count < 2) continue;
        append([NSString stringWithFormat:@"--%@\r\n", boundary]);
        append([NSString stringWithFormat:@"Content-Disposition: form-data; name=\"%@\"\r\n\r\n", [self esc:kv[0]]]);
        append([NSString stringWithFormat:@"%@\r\n", kv[1]]);
    }
    for (XQUpload *f in files) {
        append([NSString stringWithFormat:@"--%@\r\n", boundary]);
        append([NSString stringWithFormat:@"Content-Disposition: form-data; name=\"%@\"; filename=\"%@\"\r\n",
                [self esc:f.field], [self esc:f.filename]]);
        append([NSString stringWithFormat:@"Content-Type: %@\r\n\r\n", f.mime]);
        [body appendData:f.data];
        append(@"\r\n");
    }
    append([NSString stringWithFormat:@"--%@--\r\n", boundary]);

    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:u];
    req.HTTPMethod = @"POST";
    [req setValue:[NSString stringWithFormat:@"multipart/form-data; boundary=%@", boundary]
        forHTTPHeaderField:@"Content-Type"];
    [req setValue:kUA forHTTPHeaderField:@"User-Agent"];
    [req setValue:[kHost stringByAppendingString:kAdminPath] forHTTPHeaderField:@"Origin"];
    [req setValue:[kHost stringByAppendingString:kAdminPath] forHTTPHeaderField:@"Referer"];
    req.HTTPBody = body;

    NSURLSessionDataTask *t = [self.session dataTaskWithRequest:req
        completionHandler:^(NSData *data, NSURLResponse *resp, NSError *error) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (error) { done(nil, XQErr(0, error.localizedDescription)); return; }
                done(data ?: [NSData data], nil);
            });
        }];
    [t resume];
}

- (NSArray<NSArray<NSString *> *> *)baseFields:(NSString *)action {
    return @[@[@"source", @"admin"], @[@"action", action], @[@"csrf", self.csrf ?: @""]];
}

- (NSDictionary *)jsonOf:(NSData *)data {
    if (data.length == 0) return nil;
    id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    return [obj isKindOfClass:[NSDictionary class]] ? obj : nil;
}

- (NSError *)errorOf:(NSDictionary *)env {
    id code = env[@"code"];
    if (![code isKindOfClass:[NSNumber class]]) return XQErr(0, @"返回格式异常");
    NSInteger c = [code integerValue];
    if (c == 401) return XQErr(401, @"会话已失效，请重新登录");
    if (c == 0) return nil;
    id msg = env[@"msg"];
    return XQErr(0, [msg isKindOfClass:[NSString class]] && [(NSString *)msg length] > 0 ? msg : @"操作失败");
}

- (void)call:(NSString *)action
      fields:(NSArray<NSArray<NSString *> *> *)fields
       files:(NSArray<XQUpload *> *)files
  completion:(void (^)(NSDictionary * _Nullable json, NSError * _Nullable err))done {
    NSMutableArray *all = [NSMutableArray arrayWithArray:[self baseFields:action]];
    if (fields) [all addObjectsFromArray:fields];
    NSString *url = [kHost stringByAppendingString:kAdminPath];
    url = [url stringByAppendingString:@"api.php"];
    [self perform:url fields:all files:files ?: @[] completion:^(NSData *data, NSError *err) {
        if (err) { done(nil, err); return; }
        NSDictionary *env = [self jsonOf:data];
        if (!env) { done(nil, XQErr(0, @"数据解析失败")); return; }
        NSError *e = [self errorOf:env];
        if (e) { done(nil, e); return; }
        done(env, nil);
    }];
}

- (void)run:(NSString *)action
     fields:(NSArray<NSArray<NSString *> *> *)fields
      files:(NSArray<XQUpload *> *)files
 completion:(void (^)(NSString * _Nullable msg, NSError * _Nullable err))done {
    [self call:action fields:fields files:files completion:^(NSDictionary *json, NSError *err) {
        if (err) { done(nil, err); return; }
        id msg = json[@"msg"];
        done([msg isKindOfClass:[NSString class]] && [(NSString *)msg length] > 0 ? msg : @"成功", nil);
    }];
}

#pragma mark - 登录态

- (void)refreshCSRF:(void (^)(BOOL))done {
    NSString *urlStr = [kHost stringByAppendingString:kAdminPath];
    NSURL *u = [NSURL URLWithString:urlStr];
    if (!u) { self.csrf = @""; done(NO); return; }
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:u];
    [req setValue:kUA forHTTPHeaderField:@"User-Agent"];
    NSURLSessionDataTask *t = [self.session dataTaskWithRequest:req
        completionHandler:^(NSData *data, NSURLResponse *resp, NSError *error) {
            NSString *html = data ? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] : nil;
            NSString *found = @"";
            if (html.length > 0) {
                NSRange r = [html rangeOfString:@"var CSRF='"];
                if (r.location != NSNotFound) {
                    NSUInteger start = r.location + r.length;
                    NSRange rest = NSMakeRange(start, html.length - start);
                    NSRange end = [html rangeOfString:@"'" options:0 range:rest];
                    if (end.location != NSNotFound) {
                        found = [html substringWithRange:NSMakeRange(start, end.location - start)];
                    }
                }
            }
            dispatch_async(dispatch_get_main_queue(), ^{
                self.csrf = found;
                done(found.length > 0);
            });
        }];
    [t resume];
}

- (void)captchaImage:(void (^)(NSData * _Nullable))done {
    NSString *ts = [NSString stringWithFormat:@"%lld", (long long)([[NSDate date] timeIntervalSince1970] * 1000)];
    NSString *urlStr = [NSString stringWithFormat:@"%@/captcha.php?t=%@", kHost, ts];
    NSURL *u = [NSURL URLWithString:urlStr];
    if (!u) { done(nil); return; }
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:u];
    [req setValue:kUA forHTTPHeaderField:@"User-Agent"];
    NSURLSessionDataTask *t = [self.session dataTaskWithRequest:req
        completionHandler:^(NSData *data, NSURLResponse *resp, NSError *error) {
            dispatch_async(dispatch_get_main_queue(), ^{
                done(error ? nil : (data.length > 0 ? data : nil));
            });
        }];
    [t resume];
}

- (void)loginUser:(NSString *)user
         password:(NSString *)password
          captcha:(NSString *)captcha
       completion:(void (^)(NSString * _Nullable))done {
    self.csrf = @"";
    NSArray *fields = @[@[@"username", user ?: @""],
                        @[@"password", password ?: @""],
                        @[@"captcha", captcha ?: @""]];
    [self call:@"login" fields:fields files:@[] completion:^(NSDictionary *json, NSError *err) {
        if (err) { done(err.localizedDescription); return; }
        [self refreshCSRF:^(BOOL ok) {
            if (!ok) { done(@"登录成功但令牌获取失败，请重试"); return; }
            done(nil);
        }];
    }];
}

- (void)logout:(void (^)(void))done {
    [self run:@"logout" fields:@[] files:@[] completion:^(NSString *msg, NSError *err) {
        self.csrf = @"";
        [self clearCookies];
        done();
    }];
}

- (void)clearCookies {
    NSHTTPCookieStorage *st = [NSHTTPCookieStorage sharedHTTPCookieStorage];
    for (NSHTTPCookie *c in [st.cookies copy]) {
        if ([c.domain containsString:@"6778.top"]) [st deleteCookie:c];
    }
}

#pragma mark - 图片地址

+ (NSString *)absoluteImage:(NSString *)path {
    if (![path isKindOfClass:[NSString class]]) return nil;
    NSString *p = [path stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (p.length == 0) return nil;
    if ([p hasPrefix:@"http://"] || [p hasPrefix:@"https://"]) return p;
    if ([p hasPrefix:@"/"]) p = [p substringFromIndex:1];
    return [NSString stringWithFormat:@"%@/%@", kHost, p];
}

@end
