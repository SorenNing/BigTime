//
//  AxsNativeGradientState.m
//  BigTime
//

#import "AxsNativeGradientState.h"

@implementation AxsNativeGradientState

/// -[AxsNativeGradientState dealloc] @ 0x1bc6c
/// Tears the gradient + outline layers out of whatever they were attached to.
- (void)dealloc {
    [_gradient removeFromSuperlayer];
    [_outline removeFromSuperlayer];
}

/// -[AxsNativeGradientState .cxx_destruct] @ 0x1bdf4
- (void).cxx_destruct {
    _gradient = nil;
    _mask = nil;
    _maskImage = nil;
    _glyphPath = nil;
    _outline = nil;
    _text = nil;
    _geometry = nil;
}

@end
