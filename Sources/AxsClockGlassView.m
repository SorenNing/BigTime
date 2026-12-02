//
//  AxsClockGlassView.m
//  BigTime
//
//  The lock-screen clock surface: a backdrop glass view, a tint overlay and a
//  glyph mask that is rebuilt whenever text / font / bounds change.
//

#import "AxsClockGlassView.h"
#import "AxsClockBackdropView.h"
#import "AxsTextOutline.h"
#import "AxsConfig.h"
#import "AxsSupport.h"
#import <CoreText/CoreText.h>

#pragma mark - Local helpers

/// 0xd980 - YES when the clock surface should currently draw.
static BOOL AxsClockActive(AxsClockGlassView *view) {
    id config = AxsSharedConfig();
    if (!config) return NO;
    if (![config respondsToSelector:@selector(isEnabled)]) return NO;
    return [(AxsConfig *)config isEnabled];
}

/// 0x143c8 - default tint colour for the overlay.
static UIColor *AxsTintColor(void) {
    return [UIColor colorWithWhite:0.0 alpha:0.0];
}

/// 0x10374 - monotonically increasing font generation counter.
static unsigned long long AxsFontGeneration(void) {
    static unsigned long long generation = 0;
    return ++generation;
}

/// 0x14a5c - YES when a usable CTFont exists for the given font object.
static BOOL AxsHasCTFont(id fontObject) {
    if (!fontObject) return NO;
    CFTypeRef ref = (__bridge CFTypeRef)fontObject;
    if (CFGetTypeID(ref) == CTFontGetTypeID()) return YES;
    if ([fontObject isKindOfClass:[UIFont class]]) return YES;
    return NO;
}

/// 0x187d4 - critically damped interpolation used by the height animation.
static double AxsLerp(double from, double to, double t) {
    return from + (to - from) * t;
}

@interface AxsClockGlassView ()
- (UIBezierPath *)axs_scalePath:(UIBezierPath *)path toBounds:(CGRect)bounds;
- (void)axs_updateMask;
- (void)axs_updateFillMask;
@end

@implementation AxsClockGlassView

#pragma mark - Lifecycle

/// -[AxsClockGlassView initWithFrame:] @ 0x13fec
- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) {
        return nil;
    }
    [self setUserInteractionEnabled:NO];
    [self setBackgroundColor:[UIColor clearColor]];

    // Glass backdrop
    AxsClockBackdropView *glass = [[AxsClockBackdropView alloc] initWithFrame:[self bounds]];
    [glass setAutoresizingMask:UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight];
    [glass setCornerRadius:0.0];
    [self addSubview:glass];
    _glassView = glass;

    // Tint overlay
    UIView *tint = [[UIView alloc] initWithFrame:[self bounds]];
    [tint setAutoresizingMask:UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight];
    [tint setUserInteractionEnabled:NO];
    [tint setBackgroundColor:AxsTintColor()];
    [self addSubview:tint];
    _tintView = tint;

    _gradientLayer = [CAGradientLayer layer];
    [[tint layer] addSublayer:_gradientLayer];

    _tintOverlayLayer = [CALayer layer];
    [[tint layer] addSublayer:_tintOverlayLayer];

    _tintGlyphMask = [CAShapeLayer layer];
    [_tintGlyphMask setFillColor:[[UIColor whiteColor] CGColor]];
    [_tintGlyphMask setContentsGravity:kCAGravityResize];
    [_tintGlyphMask setActions:@{
        @"bounds": [NSNull null],
        @"position": [NSNull null],
        @"path": [NSNull null],
        @"contents": [NSNull null],
    }];
    [[tint layer] setMask:_tintGlyphMask];

    return self;
}

#pragma mark - Layout

/// -[AxsClockGlassView layoutSubviews] @ 0x15fb8
- (void)layoutSubviews {
    [super layoutSubviews];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    [_glassView setFrame:[self bounds]];
    [_tintView setFrame:[self bounds]];
    [self axs_updateMask];
    [CATransaction commit];
}

/// -[AxsClockGlassView axs_updateMask] @ 0x158b8
/// Toggles the gradient layer with the clock switch and refreshes the glyph mask.
- (void)axs_updateMask {
    BOOL active = AxsClockActive(self);
    BOOL clockEnabled = AxsGetBool(@"BigTime.Clock.Enabled", YES);
    BOOL visible = active && clockEnabled;

    [_gradientLayer setHidden:!visible];
    if (!visible) {
        [_tintOverlayLayer setBackgroundColor:[[UIColor clearColor] CGColor]];
        [_tintGlyphMask setPath:nil];
        return;
    }
    [self axs_updateFillMask];
    [self axs_updateOutline];
}

/// -[AxsClockGlassView axs_updateFillMask] @ 0x155f0
- (void)axs_updateFillMask {
    [_tintGlyphMask setFrame:[[self tintView] bounds]];

    UIBezierPath *path = [self cachedMaskGlyphPath];
    if (!path) {
        [_tintGlyphMask setPath:nil];
        return;
    }
    UIBezierPath *scaled = [self axs_scalePath:path
                                       toBounds:[[self tintView] bounds]];
    [_tintGlyphMask setPath:scaled.CGPath];
}

/// Maps a glyph path drawn in mask space into the tint view's coordinate space.
- (UIBezierPath *)axs_scalePath:(UIBezierPath *)path toBounds:(CGRect)bounds {
    CGRect maskBounds = [self cachedMaskBounds];
    if (CGRectIsEmpty(maskBounds) || CGRectIsEmpty(bounds)) {
        return path;
    }
    CGFloat sx = bounds.size.width / maskBounds.size.width;
    CGFloat sy = bounds.size.height / maskBounds.size.height;
    CGAffineTransform transform = CGAffineTransformMakeScale(sx, sy);
    UIBezierPath *copy = [UIBezierPath bezierPathWithCGPath:path.CGPath];
    [copy applyTransform:transform];
    return copy;
}

#pragma mark - Mask rebuild

/// -[AxsClockGlassView axs_maskNeedsRebuildForBounds:] @ 0x13c88
- (BOOL)axs_maskNeedsRebuildForBounds:(CGRect)bounds {
    if ([self cachedMaskFontGeneration] != AxsFontGeneration()) {
        return YES;
    }
    if (![self cachedMaskImage]) {
        return YES;
    }
    if (!CGRectEqualToRect([self cachedMaskBounds], bounds)) {
        return YES;
    }
    NSString *cachedText = [self cachedMaskText];
    NSString *text = [self displayText];
    if (![(cachedText ?: @"") isEqualToString:(text ?: @"")]) {
        return YES;
    }
    if (![self axs_attributedString:[self cachedMaskAttributedText]
                            equalTo:[self displayAttributedText]]) {
        return YES;
    }
    if (![self axs_fontObject:[self cachedMaskFont]
                 equivalentTo:[self displayFont]]) {
        return YES;
    }
    if (![self axs_fontObject:[self cachedMaskCTFont]
                 equivalentTo:[self displayCTFont]]) {
        return YES;
    }
    if ([self cachedMaskAlignment] != [self displayAlignment]) {
        return YES;
    }
    if ([self cachedMaskTopInset] != [self displayTopInset]) {
        return YES;
    }
    return NO;
}

/// -[AxsClockGlassView axs_fontObject:equivalentTo:] @ 0x13b28
- (BOOL)axs_fontObject:(id)lhs equivalentTo:(id)rhs {
    if (lhs == rhs) {
        return YES;
    }
    if (!lhs || !rhs) {
        return NO;
    }
    CFTypeRef a = (__bridge CFTypeRef)lhs;
    CFTypeRef b = (__bridge CFTypeRef)rhs;
    CFTypeID fontType = CTFontGetTypeID();
    if (CFGetTypeID(a) == fontType && CFGetTypeID(b) == fontType) {
        return CFEqual(a, b);
    }
    return [lhs isEqual:rhs];
}

/// -[AxsClockGlassView axs_attributedString:equalTo:] @ 0x13bf0
- (BOOL)axs_attributedString:(NSAttributedString *)lhs
                     equalTo:(NSAttributedString *)rhs {
    if (lhs == rhs) {
        return YES;
    }
    NSUInteger a = [lhs length];
    NSUInteger b = [rhs length];
    if (a == 0 && b == 0) {
        return YES;
    }
    if (!lhs || !rhs) {
        return NO;
    }
    return [lhs isEqualToAttributedString:rhs];
}

/// -[AxsClockGlassView axs_maskAttributedString] @ 0x14518
- (NSAttributedString *)axs_maskAttributedString {
    BOOL variableEnabled = AxsGetBool(@"BigTime.Clock.VariableFont.Enabled", YES);
    if (!variableEnabled && !AxsHasCTFont([self displayFont])) {
        return nil;
    }
    NSString *text = [self displayText];
    if (text.length == 0) {
        return nil;
    }
    id ctFont = [self displayCTFont];
    if (!ctFont) {
        return [[NSAttributedString alloc] initWithString:text
                                               attributes:@{NSFontAttributeName: [self displayFont]}];
    }
    NSMutableAttributedString *result =
        [[NSMutableAttributedString alloc] initWithString:text];
    [result addAttribute:@"NSFont"
                   value:ctFont
                   range:NSMakeRange(0, text.length)];
    return result;
}

/// -[AxsClockGlassView axs_maskImageForBounds:] @ 0x14c00
/// Renders the glyph mask at screen scale and caches the resulting image/path.
- (UIImage *)axs_maskImageForBounds:(CGRect)bounds {
    [self setCachedMaskGlyphPath:nil];
    if (CGRectIsEmpty(bounds)) {
        return nil;
    }
    NSString *text = [self displayText];
    if (text.length == 0) {
        return nil;
    }
    UIFont *font = [self displayFont];
    if (!font) {
        return nil;
    }
    CGFloat scale = [[UIScreen mainScreen] scale];
    UIGraphicsBeginImageContextWithOptions(bounds.size, NO, scale);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    if (!ctx) {
        UIGraphicsEndImageContext();
        return nil;
    }
    // The renderer draws in the clock host's coordinate space.
    UIView *host = [self clockHost];
    if (host) {
        CGContextTranslateCTM(ctx, 0, bounds.size.height);
        CGContextScaleCTM(ctx, 1.0, -1.0);
    }
    NSAttributedString *attributed = [self axs_maskAttributedString];
    [attributed drawInRect:bounds];
    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();

    [self setCachedMaskImage:image];
    [self setCachedMaskBounds:bounds];
    [self setCachedMaskText:text];
    [self setCachedMaskAttributedText:[self displayAttributedText]];
    [self setCachedMaskFont:font];
    [self setCachedMaskCTFont:[self displayCTFont]];
    [self setCachedMaskAlignment:[self displayAlignment]];
    [self setCachedMaskTopInset:[self displayTopInset]];
    [self setCachedMaskFontGeneration:AxsFontGeneration()];
    return image;
}

/// -[AxsClockGlassView axs_updateOutline] @ 0x15328
- (void)axs_updateOutline {
    if (!AxsClockActive(self)) {
        return;
    }
    if (!AxsGetBool(@"BigTime.Clock.Gradient.Outline", NO)) {
        return;
    }
    if (![self cachedMaskImage]) {
        return;
    }
    AxsTextOutline *outline = [self outlineLayer];
    if (!outline) {
        outline = [AxsTextOutline layer];
        [self setOutlineLayer:outline];
        [[self layer] insertSublayer:outline below:[[self glassView] layer]];
    }
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    UIBezierPath *path = [self cachedMaskGlyphPath];
    if (path) {
        [outline updateWithGlyphPath:path
                          canvasSize:[self bounds].size
                            fontSize:[[self displayFont] pointSize]
                         singleLayer:NO];
    }
    [CATransaction commit];
}

#pragma mark - Source label sync

/// -[AxsClockGlassView axs_updateWallpaperSourceIfNeeded] @ 0x13b20
- (void)axs_updateWallpaperSourceIfNeeded {
    // The original only refreshes the wallpaper source on demand; there is no
    // cached source to invalidate here, so the method is a no-op in this build.
}

/// -[AxsClockGlassView axs_placeFrame:fromLabel:] @ 0x160cc
- (void)axs_placeFrame:(CGRect)frame fromLabel:(UILabel *)label {
    UIView *superview = [self superview];
    if (!superview || !label) {
        return;
    }
    CGPoint center = [label convertPoint:CGPointMake(CGRectGetMidX(label.bounds),
                                                    CGRectGetMidY(label.bounds))
                                  toView:superview];
    CGRect target = frame;
    target.origin.x = center.x - target.size.width * 0.5;
    target.origin.y = center.y - target.size.height * 0.5;
    [self setCachedRenderFrame:target];
    [UIView performWithoutAnimation:^{
        [self setFrame:target];
    }];
    [self setNeedsLayout];
}

/// -[AxsClockGlassView syncFromSourceLabel:] @ 0x163c0
/// Pulls text / font / alignment out of the system clock label.
- (void)syncFromSourceLabel:(UILabel *)label {
    if (!label) {
        return;
    }
    NSString *text = [label text];
    if (text) {
        [self setDisplayText:text];
    }
    UIFont *font = [label font];
    if (font) {
        [self setDisplayFont:font];
        [self setDisplaySourceFont:font];
    }
    [self setDisplayAlignment:(long long)[label textAlignment]];
    [self setCachedSourceBounds:[label bounds]];
    [self setSourceFontGeneration:AxsFontGeneration()];
    [self setNeedsLayout];
    [self axs_updateMask];
}

#pragma mark - Dynamic height

/// -[AxsClockGlassView applyDynamicHeightAxis:] @ 0x17b94
- (void)applyDynamicHeightAxis:(double)axis {
    UIFont *font = [self displaySourceFont];
    if (!font) {
        return;
    }
    [self setTargetDynamicHeightAxis:axis];
    [self setAnimatedDynamicHeightAxis:axis];
    [self setNeedsLayout];
}

/// -[AxsClockGlassView refreshForDisplayLink] @ 0x17db4
/// Per-frame maintenance driven by the shared display link.
- (void)refreshForDisplayLink {
    UILabel *source = [self sourceLabel];
    if (!source) {
        return;
    }
    if (![self superview]) {
        return;
    }
    if (![[self clockHost] window]) {
        return;
    }
    if (!CGRectEqualToRect([self cachedSourceBounds], [source bounds])) {
        [self setCachedSourceBounds:[source bounds]];
        [self setNeedsLayout];
    }
    if ([self sourceConfigurationGeneration] != 0) {
        // Source configuration changed; re-sync everything.
        [self syncFromSourceLabel:source];
        return;
    }

    double target = [self targetDynamicHeightAxis];
    double animated = [self animatedDynamicHeightAxis];
    if (fabs(target - animated) > 0.0005) {
        double now = CACurrentMediaTime();
        double last = [self lastHeightAnimationTimestamp];
        double dt = (last > 0.0) ? (now - last) : (1.0 / 60.0);
        [self setLastHeightAnimationTimestamp:now];
        double t = fmin(dt / 0.18, 1.0);
        double next = AxsLerp(animated, target, t);
        [self setAnimatedDynamicHeightAxis:next];
        [self applyDynamicHeightAxis:next];
    }
}

#pragma mark - Teardown

/// -[AxsClockGlassView .cxx_destruct] @ 0x1a0xx
- (void).cxx_destruct {
    _outlineLayer = nil;
    _glassView = nil;
    _tintView = nil;
    _gradientLayer = nil;
    _tintOverlayLayer = nil;
    _tintGlyphMask = nil;
    _displayText = nil;
    _displayAttributedText = nil;
    _displayFont = nil;
    _displaySourceFont = nil;
    _displayCTFont = nil;
    _clockHost = nil;
    _sourceLabel = nil;
    _cachedMaskText = nil;
    _cachedMaskAttributedText = nil;
    _cachedMaskFont = nil;
    _cachedMaskCTFont = nil;
    _cachedMaskImage = nil;
    _cachedMaskGlyphPath = nil;
}

@end
