#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>

@class AxsTextOutline;

NS_ASSUME_NONNULL_BEGIN

@interface AxsNativeGradientState : NSObject {
    BOOL _time;
    BOOL _maskHasInk;
    BOOL _hidDate;
    CAGradientLayer * _gradient;
    CALayer * _mask;
    UIImage * _maskImage;
    UIBezierPath * _glyphPath;
    AxsTextOutline * _outline;
    __weak UIView * _parent;
    __weak UIView * _owner;
    NSAttributedString * _text;
    NSString * _geometry;
    double _originalAlpha;
}

@property (strong, nonatomic) CAGradientLayer * gradient;
@property (strong, nonatomic) CALayer * mask;
@property (strong, nonatomic) UIImage * maskImage;
@property (strong, nonatomic) UIBezierPath * glyphPath;
@property (strong, nonatomic) AxsTextOutline * outline;
@property (weak, nonatomic) UIView * parent;
@property (weak, nonatomic) UIView * owner;
@property (copy, nonatomic) NSAttributedString * text;
@property (copy, nonatomic) NSString * geometry;
@property (nonatomic) BOOL time;
@property (nonatomic) BOOL maskHasInk;
@property (nonatomic) BOOL hidDate;
@property (nonatomic) double originalAlpha;

- (void)dealloc;
- (CAGradientLayer *)gradient;
- (void)setGradient:(CAGradientLayer *)arg1;
- (CALayer *)mask;
- (void)setMask:(CALayer *)arg1;
- (UIImage *)maskImage;
- (void)setMaskImage:(UIImage *)arg1;
- (UIBezierPath *)glyphPath;
- (void)setGlyphPath:(UIBezierPath *)arg1;
- (AxsTextOutline *)outline;
- (void)setOutline:(AxsTextOutline *)arg1;
- (UIView *)parent;
- (void)setParent:(UIView *)arg1;
- (UIView *)owner;
- (void)setOwner:(UIView *)arg1;
- (NSAttributedString *)text;
- (void)setText:(NSAttributedString *)arg1;
- (NSString *)geometry;
- (void)setGeometry:(NSString *)arg1;
- (BOOL)time;
- (void)setTime:(BOOL)arg1;
- (BOOL)maskHasInk;
- (void)setMaskHasInk:(BOOL)arg1;
- (BOOL)hidDate;
- (void)setHidDate:(BOOL)arg1;
- (double)originalAlpha;
- (void)setOriginalAlpha:(double)arg1;

@end

NS_ASSUME_NONNULL_END
