#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

extern NSString *const XQStoreChanged;

@interface XQStore : NSObject

+ (instancetype)shared;

@property (nonatomic) BOOL booting;
@property (nonatomic) BOOL loggedIn;
@property (nonatomic) BOOL loading;
@property (nonatomic, copy, nullable) NSString *toast;

@property (nonatomic, strong) NSDictionary *stats;
@property (nonatomic, strong) NSArray<NSDictionary *> *apps;
@property (nonatomic, strong) NSArray<NSDictionary *> *tags;
@property (nonatomic, strong) NSArray<NSDictionary *> *carousel;
@property (nonatomic, strong) NSDictionary *settings;

- (void)boot:(void (^)(void))done;

- (void)loginUser:(NSString *)user
         password:(NSString *)password
          captcha:(NSString *)captcha
       completion:(void (^)(NSString * _Nullable err))done;

- (void)logout:(void (^)(void))done;

- (void)reloadAll:(void (^)(NSString * _Nullable err))done;
- (void)loadStats:(void (^)(NSString * _Nullable err))done;
- (void)loadApps:(void (^)(NSString * _Nullable err))done;
- (void)loadTags:(void (^)(NSString * _Nullable err))done;
- (void)loadCarousel:(void (^)(NSString * _Nullable err))done;
- (void)loadSettings:(void (^)(NSString * _Nullable err))done;

- (void)saveApp:(NSDictionary *)item
      iconImage:(nullable UIImage *)iconImage
       newShots:(NSArray<UIImage *> *)newShots
     keptShots:(NSArray<NSString *> *)keptShots
     completion:(void (^)(NSString * _Nullable err))done;

- (void)deleteApp:(NSDictionary *)item completion:(void (^)(NSString * _Nullable err))done;

- (void)saveCarousel:(NSDictionary *)item
               image:(nullable UIImage *)image
          completion:(void (^)(NSString * _Nullable err))done;
- (void)deleteCarousel:(NSDictionary *)item completion:(void (^)(NSString * _Nullable err))done;

- (void)saveTags:(NSArray<NSDictionary *> *)list completion:(void (^)(NSString * _Nullable err))done;

- (void)saveSettingsWebTitle:(NSString *)webTitle
                   homeTitle:(NSString *)homeTitle
                    search:(NSString *)search
                       icon:(nullable UIImage *)icon
                 completion:(void (^)(NSString * _Nullable err))done;

- (void)changeCredentialsOldUser:(NSString *)oldUser
                         oldPass:(NSString *)oldPass
                         newUser:(NSString *)newUser
                         newPass:(NSString *)newPass
                      completion:(void (^)(NSString * _Nullable err))done;

- (void)resetStats:(void (^)(NSString * _Nullable err))done;

- (NSString *)tagNameFor:(NSString *)value;
- (NSArray<NSDictionary *> *)tagsWithoutAll;
- (NSInteger)downloadCountOf:(NSDictionary *)app;
- (NSInteger)visitTotal;

- (void)show:(NSString *)msg;
- (void)handle:(NSError *)err;

@end

NS_ASSUME_NONNULL_END
