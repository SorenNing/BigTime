#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>

NS_ASSUME_NONNULL_BEGIN

@interface AxsLiveBackdropView : UIView {
    NSString * _lgGroupName;
    CAGradientLayer * _specular;
    CAGradientLayer * _specularBoost;
    CALayer * _specularMask;
    CALayer * _specularBoostMask;
    CALayer * _nativeBlurLayer;
    double _nativeBlurRadius;
    BOOL _backdropConfigured;
    BOOL _filterAttached;
    unsigned int _lgId;
    double _appliedScale;
    BOOL _parameterRefreshVariant;
    NSString * _lgFilterType;
}

@property (copy, nonatomic) NSString * lgFilterType;
@property (copy, nonatomic) NSNumber * lgSpecularEnabledOverride;

+ (Class)layerClass;
- (id)lgEffectiveFilterType;
- (id)initWithFrame:(CGRect)arg1;
- (instancetype)initWithFrame:(CGRect)arg1 groupName:(NSString * _Nullable)arg2;
- (instancetype)initWithFrame:(CGRect)arg1 groupName:(NSString * _Nullable)arg2 filterType:(NSString * _Nullable)arg3;
- (void)dealloc;
- (void)didMoveToWindow;
- (void)traitCollectionDidChange:(UITraitCollection * _Nullable)arg1;
- (NSNumber *)lgSpecularEnabledOverride;
- (void)setLgSpecularEnabledOverride:(NSNumber *)arg1;
- (void)layoutSubviews;
- (void)updateNativeBlurOverlayWithRadius:(double)arg1 filterClass:(Class)arg2;
- (void)updateSpecular;
- (void)applySpecularAngle:(double)arg1;
- (void)applyFilters;
- (void)reapplyFilterForParameterReload;
- (NSString *)lgFilterType;
- (void)setLgFilterType:(NSString *)arg1;

@end

NS_ASSUME_NONNULL_END
