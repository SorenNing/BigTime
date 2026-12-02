#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>

NS_ASSUME_NONNULL_BEGIN

@interface AxsDisplayLinkDriver : NSObject {
    void (^_tickBlock)(void);
}

@property (copy, nonatomic) void (^tickBlock)(void);

- (instancetype)initWithTickBlock:(void (^)(void))arg1;
- (void)tick:(id)arg1;
- (void (^)(void))tickBlock;
- (void)setTickBlock:(void (^)(void))arg1;

@end

NS_ASSUME_NONNULL_END
