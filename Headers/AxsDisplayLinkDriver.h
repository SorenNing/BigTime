#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>

NS_ASSUME_NONNULL_BEGIN

@interface AxsDisplayLinkDriver : NSObject {
    id /* block */ _tickBlock;
}

@property (copy, nonatomic) id /* block */ tickBlock;

- (id)initWithTickBlock:(id /* block */)arg1;
- (void)tick:(id)arg1;
- (id /* block */)tickBlock;
- (void)setTickBlock:(id /* block */)arg1;
- (void).cxx_destruct;

@end

NS_ASSUME_NONNULL_END
