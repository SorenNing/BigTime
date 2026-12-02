//
//  AxsLiveBackdropView.m
//  BigTime
//

#import "AxsLiveBackdropView.h"
#import "AxsSupport.h"

static const void *kAxsSpecularOverrideKey = &kAxsSpecularOverrideKey;
static NSMutableSet *gBackdropViews = nil;      // 0x32770
static NSMutableSet *gSpecularViews = nil;      // 0x32778

@implementation AxsLiveBackdropView

/// +[AxsLiveBackdropView layerClass] @ 0xadb4
/// Routes the view through CABackdropLayer so the window server can apply the
/// glass material, falling back to CALayer when unavailable.
+ (Class)layerClass {
    Class backdropClass = NSClassFromString(@"CABackdropLayer");
    if (backdropClass) {
        return backdropClass;
    }
    return [CALayer class];
}

/// -[AxsLiveBackdropView initWithFrame:] @ 0xadf4
- (instancetype)initWithFrame:(CGRect)frame {
    return [self initWithFrame:frame groupName:nil filterType:nil];
}

/// -[AxsLiveBackdropView initWithFrame:groupName:] @ 0xae00
- (instancetype)initWithFrame:(CGRect)frame groupName:(NSString *)groupName {
    return [self initWithFrame:frame groupName:groupName filterType:nil];
}

/// -[AxsLiveBackdropView initWithFrame:groupName:filterType:] @ 0xae08
- (instancetype)initWithFrame:(CGRect)frame
                    groupName:(NSString *)groupName
                   filterType:(NSString *)filterType {
    self = [super initWithFrame:frame];
    if (self) {
        _lgGroupName = [groupName copy];
        _lgFilterType = [filterType copy];
        if (_lgGroupName.length > 0) {
            _lgId = 0;
        }
        static dispatch_once_t once;
        dispatch_once(&once, ^{
            gBackdropViews = [NSMutableSet set];
            gSpecularViews = [NSMutableSet set];
        });
        [gBackdropViews addObject:self];
        [gSpecularViews addObject:self];
    }
    return self;
}

/// -[AxsLiveBackdropView dealloc] @ 0xb0f8
- (void)dealloc {
    [gBackdropViews removeObject:self];
    [gSpecularViews removeObject:self];
}

/// -[AxsLiveBackdropView didMoveToWindow] @ 0xb15c
- (void)didMoveToWindow {
    [super didMoveToWindow];
    [self applyFilters];
    [self updateSpecular];
}

/// -[AxsLiveBackdropView traitCollectionDidChange:] @ 0xb400
- (void)traitCollectionDidChange:(UITraitCollection *)previous {
    [super traitCollectionDidChange:previous];
    if (previous.userInterfaceStyle != self.traitCollection.userInterfaceStyle) {
        [self applyFilters];
        [self updateSpecular];
    }
}

/// -[AxsLiveBackdropView lgSpecularEnabledOverride] @ 0xb4b4
- (NSNumber *)lgSpecularEnabledOverride {
    return objc_getAssociatedObject(self, kAxsSpecularOverrideKey);
}

/// -[AxsLiveBackdropView setLgSpecularEnabledOverride:] @ 0xb4c0
- (void)setLgSpecularEnabledOverride:(NSNumber *)value {
    NSNumber *current = [self lgSpecularEnabledOverride];
    if (current == value || [current isEqualToNumber:value]) {
        return;
    }
    objc_setAssociatedObject(self, kAxsSpecularOverrideKey, [value copy],
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [self updateSpecular];
}

/// -[AxsLiveBackdropView layoutSubviews] @ 0xb57c
- (void)layoutSubviews {
    [super layoutSubviews];
    [self applyFilters];
    [self updateSpecular];
}

/// -[AxsLiveBackdropView lgEffectiveFilterType] @ 0xab2c
/// Builds a stable filter identity string from group name, geometry and corner
/// radius so the window server can share one material between identical views.
- (NSString *)lgEffectiveFilterType {
    NSString *base = self.lgFilterType;
    if (base.length == 0) {
        return nil;
    }
    if ([base isEqualToString:@"system"]) {
        return nil;
    }
    CGRect bounds = [self bounds];
    if (CGRectIsEmpty(bounds)) {
        return base;
    }
    CGFloat width = CGRectGetWidth(bounds);
    CGFloat height = CGRectGetHeight(bounds);
    CGFloat radius = [[self layer] cornerRadius];
    return [base stringByAppendingFormat:@".%.0fx%.0f.r%ld",
            width, height, (long)lround(radius)];
}

/// -[AxsLiveBackdropView updateNativeBlurOverlayWithRadius:filterClass:] @ 0xb5d4
- (void)updateNativeBlurOverlayWithRadius:(double)radius filterClass:(Class)filterClass {
    CALayer *overlay = _nativeBlurLayer;
    if (radius <= 0.0) {
        [overlay removeFromSuperlayer];
        _nativeBlurLayer = nil;
        _nativeBlurRadius = 0.0;
        return;
    }
    if (!overlay) {
        overlay = [CALayer layer];
        overlay.frame = self.bounds;
        [self.layer addSublayer:overlay];
        _nativeBlurLayer = overlay;
    }
    _nativeBlurRadius = radius;
    if (filterClass) {
        id filter = [filterClass performSelector:NSSelectorFromString(@"filterWithName:")
                                       withObject:@"gaussianBlur"];
        if ([filter respondsToSelector:NSSelectorFromString(@"setValue:forKey:")]) {
            [filter setValue:@(radius) forKey:@"inputRadius"];
        }
        overlay.filters = filter ? @[filter] : @[];
    }
}

/// -[AxsLiveBackdropView updateSpecular] @ 0xba0c
/// Recomputes the specular gradient geometry from the current bounds.
- (void)updateSpecular {
    CGRect bounds = [self bounds];
    if (CGRectIsEmpty(bounds)) {
        return;
    }
    NSNumber *override = [self lgSpecularEnabledOverride];
    BOOL enabled = YES;
    if (override) {
        enabled = [override boolValue];
    }
    if (!enabled) {
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        [_specular setHidden:YES];
        [_specularBoost setHidden:YES];
        [CATransaction commit];
        return;
    }
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    [_specular setFrame:bounds];
    [_specularBoost setFrame:bounds];
    [_specular setHidden:NO];
    [_specularBoost setHidden:NO];
    [CATransaction commit];
    [self applySpecularAngle:M_PI * 0.25];
}

/// -[AxsLiveBackdropView applySpecularAngle:] @ 0xc1dc
/// Places the gradient endpoints on the unit circle at the given angle.
- (void)applySpecularAngle:(double)angle {
    if (!_specular) {
        return;
    }
    double s = sin(angle);
    double c = cos(angle);
    CGPoint start = CGPointMake(0.5 - c * 0.5, 0.5 - s * 0.5);
    CGPoint end = CGPointMake(0.5 + c * 0.5, 0.5 + s * 0.5);
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    [_specular setStartPoint:start];
    [_specular setEndPoint:end];
    [_specularBoost setStartPoint:start];
    [_specularBoost setEndPoint:end];
    [CATransaction commit];
}

/// -[AxsLiveBackdropView applyFilters] @ 0xc2c0
/// Configures the backdrop layer for the shared glass group.
- (void)applyFilters {
    CALayer *layer = [self layer];
    Class backdropClass = NSClassFromString(@"CABackdropLayer");
    if (!backdropClass) {
        return;
    }
    if (![layer isKindOfClass:backdropClass]) {
        return;
    }
    if (!_backdropConfigured) {
        [layer setValue:@YES forKey:@"layerUsesCoreImageFilters"];
        [layer setValue:@YES forKey:@"windowServerAware"];
        [layer setValue:self.lgGroupName forKey:@"groupName"];
        [layer setValue:@"com.axs.bigtime.glass" forKey:@"groupNamespace"];
        [layer setValue:@YES forKey:@"ignoresScreenClip"];
        if (self.lgGroupName.length > 0) {
            [layer setValue:self.lgGroupName forKey:@"groupName"];
        }
        _backdropConfigured = YES;
    }

    NSString *filterType = [self lgEffectiveFilterType];
    if (filterType) {
        [layer setValue:filterType forKey:@"lgFilterType"];
        _filterAttached = YES;
    }
    double blur = AxsGetDouble(@"BigTime.Clock.Blur", 5.0);
    [self updateNativeBlurOverlayWithRadius:blur filterClass:NSClassFromString(@"CAFilter")];
}

/// -[AxsLiveBackdropView reapplyFilterForParameterReload] @ 0xc850
- (void)reapplyFilterForParameterReload {
    [self applyFilters];
    [[self layer] setNeedsDisplay];
}

/// -[AxsLiveBackdropView .cxx_destruct] @ 0xc8ec
- (void).cxx_destruct {
    _lgGroupName = nil;
    _specular = nil;
    _specularBoost = nil;
    _specularMask = nil;
    _specularBoostMask = nil;
    _nativeBlurLayer = nil;
    _lgFilterType = nil;
}

@end
