#import <UIKit/UIKit.h>
#import <XCTest/XCTest.h>

NS_ASSUME_NONNULL_BEGIN

/// The way of one finger over the screen. Times are seconds from the start of the gesture.
@interface Finger : NSObject
- (instancetype)initAt:(CGPoint)place time:(NSTimeInterval)time;
- (void)moveTo:(CGPoint)place time:(NSTimeInterval)time;
- (void)liftAt:(NSTimeInterval)time;
@end

/// Puts several fingers on the screen at once, each with its own way.
/// XCTest itself can move only one finger, so this uses the part of XCTest that it keeps to itself.
/// It belongs to the UI tests and is never part of the app.
/// Returns the reason if iOS did not take the fingers, or nil once all of them are lifted.
NSString *_Nullable PlayFingers(NSArray<Finger *> *fingers, UIInterfaceOrientation orientation);

NS_ASSUME_NONNULL_END
