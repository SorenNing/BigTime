//
//  AxsOutlineExclusionMask.m
//  BigTime
//

#import "AxsOutlineExclusionMask.h"

@implementation AxsOutlineExclusionMask

/// -[AxsOutlineExclusionMask drawInContext:] @ 0xe16c
/// Fills the layer bounds with black, switches to clear blend mode and punches
/// the excluded path out of the fill.
- (void)drawInContext:(CGContextRef)ctx {
    UIColor *black = [UIColor blackColor];
    CGContextSetFillColorWithColor(ctx, black.CGColor);
    CGContextFillRect(ctx, self.bounds);
    CGContextSetBlendMode(ctx, kCGBlendModeClear);
    UIBezierPath *path = self.excludedPath;
    CGContextAddPath(ctx, path.CGPath);
    CGContextFillPath(ctx);
}

/// -[AxsOutlineExclusionMask .cxx_destruct] @ 0xe250
- (void).cxx_destruct {
    _excludedPath = nil;
}

@end
