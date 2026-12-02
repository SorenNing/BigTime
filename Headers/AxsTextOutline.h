#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>

NS_ASSUME_NONNULL_BEGIN

@interface AxsTextOutline : CALayer {
    UIImage * _sourceMask;
    NSArray * _Nullable _cachedOutlineStyle;
    UIBezierPath * _Nullable _sourceGlyphPath;
    CAShapeLayer * _Nullable _innerBand;
    CAShapeLayer * _Nullable _outerBand;
    CGSize _sourceCanvasSize;
}

@property (strong, nonatomic) UIImage * sourceMask;
@property (copy, nonatomic) NSArray * _Nullable cachedOutlineStyle;
@property (strong, nonatomic) UIBezierPath * _Nullable sourceGlyphPath;
@property (nonatomic) CGSize sourceCanvasSize;
@property (strong, nonatomic) CAShapeLayer * _Nullable innerBand;
@property (strong, nonatomic) CAShapeLayer * _Nullable outerBand;

- (void)updateWithGlyphPath:(id)arg1 canvasSize:(CGSize)arg2 fontSize:(double)arg3 singleLayer:(BOOL)arg4;
- (void)updateWithMask:(id)arg1 fontSize:(double)arg2 singleLayer:(BOOL)arg3;
- (UIImage *)sourceMask;
- (void)setSourceMask:(UIImage *)arg1;
- (NSArray * _Nullable)cachedOutlineStyle;
- (void)setCachedOutlineStyle:(NSArray * _Nullable)arg1;
- (UIBezierPath * _Nullable)sourceGlyphPath;
- (void)setSourceGlyphPath:(UIBezierPath * _Nullable)arg1;
- (CGSize)sourceCanvasSize;
- (void)setSourceCanvasSize:(CGSize)arg1;
- (CAShapeLayer * _Nullable)innerBand;
- (void)setInnerBand:(CAShapeLayer * _Nullable)arg1;
- (CAShapeLayer * _Nullable)outerBand;
- (void)setOuterBand:(CAShapeLayer * _Nullable)arg1;

@end

NS_ASSUME_NONNULL_END
