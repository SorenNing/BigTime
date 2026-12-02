//
//  AxsClockBackdropView.m
//  BigTime
//

#import "AxsClockBackdropView.h"
#import "AxsLiveBackdropView.h"

@implementation AxsClockBackdropView

/// -[AxsClockBackdropView initWithFrame:] @ 0xcf80
/// Builds a backdrop that lives in the "Clock" backdrop group and starts hidden
/// until a mask image is installed.
- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame groupName:@"Clock" filterType:nil];
    if (self) {
        [self setHidden:YES];
    }
    return self;
}

/// -[AxsClockBackdropView setCornerRadius:] @ 0xd034
- (void)setCornerRadius:(double)radius {
    _cornerRadius = radius;
    [[self layer] setCornerRadius:radius];
}

/// -[AxsClockBackdropView setShapeMaskImage:] @ 0xd094
/// Lazily builds the mask UIImageView, disables implicit CALayer animations
/// while resizing, then reveals the backdrop.
- (void)setShapeMaskImage:(UIImage *)image {
    _shapeMaskImage = image;
    if (!image) {
        [self setHidden:YES];
        return;
    }
    UIImageView *maskView = [self shapeMaskView];
    if (!maskView) {
        maskView = [[UIImageView alloc] initWithFrame:[self bounds]];
        [maskView setAutoresizingMask:UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight];
        [maskView setContentMode:UIViewContentModeScaleToFill];
        [[maskView layer] setMinificationFilter:kCAFilterLinear];
        [[maskView layer] setMagnificationFilter:kCAFilterLinear];
        [[maskView layer] setActions:@{
            @"bounds": [NSNull null],
            @"position": [NSNull null],
            @"contents": [NSNull null],
        }];
        [self setShapeMaskView:maskView];
        [self setMaskView:maskView];
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        [maskView setFrame:[self bounds]];
        [maskView setImage:image];
        [[maskView layer] setNeedsDisplay];
        [[self layer] setNeedsDisplay];
        [self setHidden:NO];
        [CATransaction commit];
    } else {
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        [maskView setFrame:[self bounds]];
        [maskView setImage:image];
        [[maskView layer] setNeedsDisplay];
        [[self layer] setNeedsDisplay];
        [self setHidden:NO];
        [CATransaction commit];
    }
}

/// -[AxsClockBackdropView .cxx_destruct] @ 0xd3b0
- (void).cxx_destruct {
    _shapeMaskImage = nil;
    _shapeMaskView = nil;
}

@end
