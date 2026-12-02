#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>

NS_ASSUME_NONNULL_BEGIN

@interface AxsOutlineExclusionMask : CALayer {
    UIBezierPath * _excludedPath;
}

@property (strong, nonatomic) UIBezierPath * excludedPath;

- (void)drawInContext:(CGContextRef)arg1;
- (UIBezierPath *)excludedPath;
- (void)setExcludedPath:(UIBezierPath *)arg1;

@end

NS_ASSUME_NONNULL_END
