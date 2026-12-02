//
//  AxsTextOutline.m
//  BigTime
//

#import "AxsTextOutline.h"
#import "AxsSupport.h"

@implementation AxsTextOutline

/// -[AxsTextOutline updateWithGlyphPath:canvasSize:fontSize:singleLayer:] @ 0xe264
/// Rebuilds the inner/outer stroke bands from a glyph path.
- (void)updateWithGlyphPath:(UIBezierPath *)glyphPath
                 canvasSize:(CGSize)canvasSize
                   fontSize:(double)fontSize
                singleLayer:(BOOL)singleLayer {
    if (!glyphPath || CGPathIsEmpty(glyphPath.CGPath)) {
        [self setHidden:YES];
        return;
    }

    if (self.innerBand) {
        [[self innerBand] removeFromSuperlayer];
        [[self outerBand] removeFromSuperlayer];
        [self setInnerBand:nil];
        [self setOuterBand:nil];
    }
    [self setSourceGlyphPath:glyphPath];
    [self setSourceCanvasSize:canvasSize];
    [self setHidden:NO];

    // Font size drives the stroke scale; clamped into [0.35, 1.0].
    double scale = 1.0;
    if (fontSize > 0.0) {
        scale = fontSize / 84.0;
        scale = fmax(scale, 0.35);
        scale = fmin(scale, 1.0);
    }

    double innerWidth = AxsGetDouble(@"BigTime.Clock.Gradient.Outline.InnerWidth", 1.0) * scale;
    double outerWidth = 0.0;
    if (!singleLayer) {
        outerWidth = AxsGetDouble(@"BigTime.Clock.Gradient.Outline.OuterWidth", 1.5) * scale;
    }

    UIColor *innerColor = AxsColorFromHexString(
        AxsHexColorForKey(@"BigTime.Clock.Gradient.Outline.InnerColor", @"#FFFFFF"));
    UIColor *outerColor = singleLayer ? nil : AxsColorFromHexString(
        AxsHexColorForKey(@"BigTime.Clock.Gradient.Outline.OuterColor", @"#00000000"));

    CAShapeLayer *inner = [CAShapeLayer layer];
    [inner setPath:glyphPath.CGPath];
    [inner setFillColor:innerColor.CGColor];
    [inner setFrame:CGRectMake(0, 0, canvasSize.width, canvasSize.height)];
    [self addSublayer:inner];
    [self setInnerBand:inner];

    if (!singleLayer && outerWidth > 0.0) {
        CAShapeLayer *outer = [CAShapeLayer layer];
        [outer setPath:glyphPath.CGPath];
        [outer setFillColor:outerColor.CGColor];
        [outer setFrame:CGRectMake(0, 0, canvasSize.width, canvasSize.height)];
        [self insertSublayer:outer below:inner];
        [self setOuterBand:outer];
    }

    [self setCachedOutlineStyle:@[@(innerWidth), @(outerWidth)]];
}

/// -[AxsTextOutline updateWithMask:fontSize:singleLayer:] @ 0xed64
/// Same band rebuild, but the glyph path is derived from a rendered mask image.
- (void)updateWithMask:(UIImage *)mask fontSize:(double)fontSize singleLayer:(BOOL)singleLayer {
    if (self.innerBand) {
        [[self innerBand] removeFromSuperlayer];
        [[self outerBand] removeFromSuperlayer];
        [self setInnerBand:nil];
        [self setOuterBand:nil];
        [self setSourceGlyphPath:nil];
        [self setCachedOutlineStyle:nil];
    }
    [self setHidden:YES];

    [self setSourceMask:mask];
    CGImageRef image = mask.CGImage;
    if (!image) {
        return;
    }
    // Reject non-positive and non-finite font sizes the same way the original does.
    if (!(fontSize > 0.0) || isnan(fontSize) || isinf(fontSize)) {
        return;
    }

    double base = 84.0;
    double factor = fontSize / base;
    factor = fmax(factor, 0.35);
    factor = fmin(factor, 1.0);

    double innerWidth = AxsGetDouble(@"BigTime.Clock.Gradient.Outline.InnerWidth", 1.0);
    double outerWidth = 0.0;
    if (!singleLayer) {
        outerWidth = AxsGetDouble(@"BigTime.Clock.Gradient.Outline.OuterWidth", 1.5);
    }
    innerWidth *= factor;
    outerWidth *= factor;

    UIColor *bandColor = AxsColorFromHexString(
        AxsHexColorForKey(@"BigTime.Clock.Gradient.Outline.InnerColor", @"#FFFFFF"));
    UIColor *outerColor = singleLayer ? nil : AxsColorFromHexString(
        AxsHexColorForKey(@"BigTime.Clock.Gradient.Outline.OuterColor", @"#00000000"));

    if (!image) {
        return;
    }
    [self buildBandsWithColor:bandColor outerColor:outerColor innerWidth:innerWidth outerWidth:outerWidth];
    [self setHidden:NO];
}

/// Shared band construction used by both entry points.
- (void)buildBandsWithColor:(UIColor *)innerColor
                 outerColor:(UIColor *)outerColor
                 innerWidth:(double)innerWidth
                 outerWidth:(double)outerWidth {
    CGSize canvas = self.sourceCanvasSize;
    UIBezierPath *path = self.sourceGlyphPath;
    if (!path) {
        return;
    }
    CAShapeLayer *inner = [CAShapeLayer layer];
    [inner setPath:path.CGPath];
    [inner setFillColor:innerColor.CGColor];
    [inner setFrame:CGRectMake(0, 0, canvas.width, canvas.height)];
    [self addSublayer:inner];
    [self setInnerBand:inner];

    if (outerWidth > 0.0 && outerColor) {
        CAShapeLayer *outer = [CAShapeLayer layer];
        [outer setPath:path.CGPath];
        [outer setFillColor:outerColor.CGColor];
        [outer setFrame:CGRectMake(0, 0, canvas.width, canvas.height)];
        [self insertSublayer:outer below:inner];
        [self setOuterBand:outer];
    }
    [self setCachedOutlineStyle:@[@(innerWidth), @(outerWidth)]];
}

/// -[AxsTextOutline .cxx_destruct] @ 0xf4dc
- (void).cxx_destruct {
    _sourceMask = nil;
    _cachedOutlineStyle = nil;
    _sourceGlyphPath = nil;
    _innerBand = nil;
    _outerBand = nil;
}

@end
