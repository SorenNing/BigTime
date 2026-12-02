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
    I _lgId;
    double _appliedScale;
    BOOL _parameterRefreshVariant;
    NSString * _lgFilterType;
}

@property (copy, nonatomic) NSString * lgFilterType;
@property (copy, nonatomic) NSNumber * lgSpecularEnabledOverride;

+ (Class)layerClass;
- (id)lgEffectiveFilterType;
- (id)initWithFrame:(CGRect)arg1;
- (id)initWithFrame:(CGRect)arg1 groupName:(id)arg2;
- (id)initWithFrame:(CGRect)arg1 groupName:(id)arg2 filterType:(id)arg3;
- (void)dealloc;
- (void)didMoveToWindow;
- (void)traitCollectionDidChange:(id)arg1;
- (id)lgSpecularEnabledOverride;
- (void)setLgSpecularEnabledOverride:(id)arg1;
- (void)layoutSubviews;
- (void)updateNativeBlurOverlayWithRadius:(double)arg1 filterClass:(Class)arg2;
- (void)updateSpecular;
- (void)applySpecularAngle:(double)arg1;
- (void)applyFilters;
- (void)reapplyFilterForParameterReload;
- (id)lgFilterType;
- (void)setLgFilterType:(id)arg1;
- (void).cxx_destruct;

@end

NS_ASSUME_NONNULL_END
