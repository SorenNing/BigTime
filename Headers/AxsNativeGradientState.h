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
    UIView * _parent;
    UIView * _owner;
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
- (id)gradient;
- (void)setGradient:(id)arg1;
- (id)mask;
- (void)setMask:(id)arg1;
- (id)maskImage;
- (void)setMaskImage:(id)arg1;
- (id)glyphPath;
- (void)setGlyphPath:(id)arg1;
- (id)outline;
- (void)setOutline:(id)arg1;
- (id)parent;
- (void)setParent:(id)arg1;
- (id)owner;
- (void)setOwner:(id)arg1;
- (id)text;
- (void)setText:(id)arg1;
- (id)geometry;
- (void)setGeometry:(id)arg1;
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
