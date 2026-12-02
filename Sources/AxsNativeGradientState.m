//
//  AxsNativeGradientState.m
//  BigTime
//

#import "AxsNativeGradientState.h"
#import "AxsTextOutline.h"

@implementation AxsNativeGradientState

/// -[AxsNativeGradientState dealloc] @ 0x1bc6c
/// Tears the gradient + outline layers out of whatever they were attached to.
- (void)dealloc {
    [_gradient removeFromSuperlayer];
    [_outline removeFromSuperlayer];
}

@end
