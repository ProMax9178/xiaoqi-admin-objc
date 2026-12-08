#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

UIColor *XQAccent(void);
UIColor *XQCardColor(void);
UIColor *XQGroupedBG(void);
UIFont *XQFont(CGFloat size, UIFontWeight weight);
UILabel *XQLabel(NSString *text, UIFont *font, UIColor *color);

/// 圆角卡片容器，内部用 stack 排版
UIView *XQCard(UIView *content);
UIView *XQSpacer(void);
UIView *XQDivider(void);

void XQToast(NSString *text);
void XQAlert(UIViewController *vc, NSString *title, NSString *message);

/// 带圆角与占位色的远程图片
@interface XQRemoteImage : UIImageView
@property (nonatomic) CGFloat corner;
- (void)setURLString:(nullable NSString *)urlString;
@end

/// 相册选择（PHPicker），选完回调
@interface XQPhotoPicker : NSObject
+ (void)presentFrom:(UIViewController *)vc
              limit:(NSInteger)limit
               done:(void (^)(NSArray<UIImage *> *images))done;
@end

/// 统一风格的行内输入框
@interface XQField : UITextField
+ (instancetype)fieldWithPlaceholder:(NSString *)placeholder;
@end

NS_ASSUME_NONNULL_END
