#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>

NS_ASSUME_NONNULL_BEGIN

@interface AxsOutlineExclusionMask : CALayer {
    UIBezierPath * _excludedPath;
}

@property (strong, nonatomic) UIBezierPath * excludedPath;

- (void)drawInContext:(CGContext *)arg1;
- (id)excludedPath;
- (void)setExcludedPath:(id)arg1;
- (void).cxx_destruct;

@end

NS_ASSUME_NONNULL_END
