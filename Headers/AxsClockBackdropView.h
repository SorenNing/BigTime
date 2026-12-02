#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import "AxsLiveBackdropView.h"

NS_ASSUME_NONNULL_BEGIN

@interface AxsClockBackdropView : AxsLiveBackdropView {
    double _cornerRadius;
    UIImage * _shapeMaskImage;
    UIImageView * _shapeMaskView;
}

@property (nonatomic) double cornerRadius;
@property (strong, nonatomic) UIImage * shapeMaskImage;
@property (strong, nonatomic) UIImageView * shapeMaskView;

- (id)initWithFrame:(CGRect)arg1;
- (void)setCornerRadius:(double)arg1;
- (void)setShapeMaskImage:(UIImage *)arg1;
- (double)cornerRadius;
- (UIImage *)shapeMaskImage;
- (UIImageView *)shapeMaskView;
- (void)setShapeMaskView:(UIImageView *)arg1;

@end

NS_ASSUME_NONNULL_END
