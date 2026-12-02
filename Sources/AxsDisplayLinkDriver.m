//
//  AxsDisplayLinkDriver.m
//  BigTime
//

#import "AxsDisplayLinkDriver.h"

@implementation AxsDisplayLinkDriver

/// -[AxsDisplayLinkDriver initWithTickBlock:] @ 0x892c
- (instancetype)initWithTickBlock:(void (^)(void))tickBlock {
    self = [super init];
    if (self) {
        _tickBlock = [tickBlock copy];
    }
    return self;
}

/// -[AxsDisplayLinkDriver tick:] @ 0x89b8
/// Grabs the stored block and invokes it when non-nil.
- (void)tick:(id)sender {
    void (^block)(void) = self.tickBlock;
    if (block) {
        block();
    }
}

/// -[AxsDisplayLinkDriver .cxx_destruct] @ 0x8a40
- (void).cxx_destruct {
    _tickBlock = nil;
}

@end
