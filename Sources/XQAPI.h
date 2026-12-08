#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

extern NSString *const XQErrorDomain;

/// 上传文件
@interface XQUpload : NSObject
@property (nonatomic, copy) NSString *field;
@property (nonatomic, copy) NSString *filename;
@property (nonatomic, copy) NSString *mime;
@property (nonatomic, strong) NSData *data;
+ (instancetype)field:(NSString *)field filename:(NSString *)name mime:(NSString *)mime data:(NSData *)data;
@end

/// 字段用 @[name, value] 表示，保持顺序
@interface XQAPI : NSObject

+ (instancetype)shared;

@property (nonatomic, copy) NSString *csrf;

/// 拉后台首页，取 CSRF 令牌
- (void)refreshCSRF:(void (^)(BOOL ok))done;

/// 验证码图片
- (void)captchaImage:(void (^)(NSData * _Nullable data))done;

- (void)loginUser:(NSString *)user
         password:(NSString *)password
          captcha:(NSString *)captcha
       completion:(void (^)(NSString * _Nullable err))done;

- (void)logout:(void (^)(void))done;

/// 返回整个 JSON 字典
- (void)call:(NSString *)action
      fields:(NSArray<NSArray<NSString *> *> *)fields
       files:(NSArray<XQUpload *> *)files
  completion:(void (^)(NSDictionary * _Nullable json, NSError * _Nullable err))done;

/// 只关心 code/msg
- (void)run:(NSString *)action
     fields:(NSArray<NSArray<NSString *> *> *)fields
      files:(NSArray<XQUpload *> *)files
 completion:(void (^)(NSString * _Nullable msg, NSError * _Nullable err))done;

/// 相对路径转绝对地址
+ (nullable NSString *)absoluteImage:(nullable NSString *)path;

@end

NS_ASSUME_NONNULL_END
