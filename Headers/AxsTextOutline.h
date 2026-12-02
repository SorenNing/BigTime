#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>

NS_ASSUME_NONNULL_BEGIN

@interface AxsTextOutline : CALayer {
    UIImage * _sourceMask;
    NSArray * _cachedOutlineStyle;
    UIBezierPath * _sourceGlyphPath;
    CAShapeLayer * _innerBand;
    CAShapeLayer * _outerBand;
    CGSize _sourceCanvasSize;
}

@property (strong, nonatomic) UIImage * sourceMask;
@property (copy, nonatomic) NSArray * cachedOutlineStyle;
@property (strong, nonatomic) UIBezierPath * sourceGlyphPath;
@property (nonatomic) CGSize sourceCanvasSize;
@property (strong, nonatomic) CAShapeLayer * innerBand;
@property (strong, nonatomic) CAShapeLayer * outerBand;

- (void)updateWithGlyphPath:(id)arg1 canvasSize:(CGSize)arg2 fontSize:(double)arg3 singleLayer:(BOOL)arg4;
- (void)updateWithMask:(id)arg1 fontSize:(double)arg2 singleLayer:(BOOL)arg3;
- (UIImage *)sourceMask;
- (void)setSourceMask:(UIImage *)arg1;
- (NSArray *)cachedOutlineStyle;
- (void)setCachedOutlineStyle:(NSArray *)arg1;
- (UIBezierPath *)sourceGlyphPath;
- (void)setSourceGlyphPath:(UIBezierPath *)arg1;
- (CGSize)sourceCanvasSize;
- (void)setSourceCanvasSize:(CGSize)arg1;
- (CAShapeLayer *)innerBand;
- (void)setInnerBand:(CAShapeLayer *)arg1;
- (CAShapeLayer *)outerBand;
- (void)setOuterBand:(CAShapeLayer *)arg1;

@end

NS_ASSUME_NONNULL_END
