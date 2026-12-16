#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN
// Calls are serialized on the device worker. Bluetooth events arrive on the main run loop.
@interface XMDevice : NSObject
@property (copy, nullable) void (^onInput)(void);
- (NSDictionary<NSString *, id> *)execute:(NSString *)command values:(NSArray<NSNumber *> *)values;
@end
NS_ASSUME_NONNULL_END
