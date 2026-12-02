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
    CGRect _sourceCanvasSize;
}

@property (strong, nonatomic) UIImage * sourceMask;
@property (copy, nonatomic) NSArray * cachedOutlineStyle;
@property (strong, nonatomic) UIBezierPath * sourceGlyphPath;
@property (nonatomic) CGSize sourceCanvasSize;
@property (strong, nonatomic) CAShapeLayer * innerBand;
@property (strong, nonatomic) CAShapeLayer * outerBand;

- (void)updateWithGlyphPath:(id)arg1 canvasSize:(CGSize)arg2 fontSize:(double)arg3 singleLayer:(BOOL)arg4;
- (void)updateWithMask:(id)arg1 fontSize:(double)arg2 singleLayer:(BOOL)arg3;
- (id)sourceMask;
- (void)setSourceMask:(id)arg1;
- (id)cachedOutlineStyle;
- (void)setCachedOutlineStyle:(id)arg1;
- (id)sourceGlyphPath;
- (void)setSourceGlyphPath:(id)arg1;
- (CGSize)sourceCanvasSize;
- (void)setSourceCanvasSize:(CGSize)arg1;
- (id)innerBand;
- (void)setInnerBand:(id)arg1;
- (id)outerBand;
- (void)setOuterBand:(id)arg1;
- (void).cxx_destruct;

@end

NS_ASSUME_NONNULL_END
