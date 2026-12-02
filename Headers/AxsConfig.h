#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>

NS_ASSUME_NONNULL_BEGIN

@interface AxsConfig : NSObject {
}

@property (readonly, nonatomic, getter=isEnabled) BOOL enabled;
@property (readonly, nonatomic) BOOL clockEnabled;

+ (id)shared;
- (BOOL)isEnabled;
- (BOOL)clockEnabled;
- (void)registerDefaults;

@end

NS_ASSUME_NONNULL_END
