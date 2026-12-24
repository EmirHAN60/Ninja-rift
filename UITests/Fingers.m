#import "Fingers.h"

@interface NSObject (XCTestOwnParts)
- (id)initForTouchAtPoint:(CGPoint)point offset:(double)offset;
- (void)moveToPoint:(CGPoint)point atOffset:(double)offset;
- (void)liftUpAtOffset:(double)offset;
- (id)initWithName:(NSString *)name interfaceOrientation:(long long)orientation;
- (void)addPointerEventPath:(id)path;
- (id)eventSynthesizer;
- (id)synthesizeEvent:(id)event completion:(void (^)(BOOL, NSError *_Nullable))completion;
@end

@interface Finger ()
@property (nonatomic, strong, nullable) id path;
@end

@implementation Finger

- (instancetype)initAt:(CGPoint)place time:(NSTimeInterval)time {
    self = [super init];
    if (self) {
        _path = [[NSClassFromString(@"XCPointerEventPath") alloc] initForTouchAtPoint:place offset:time];
    }
    return self;
}

- (void)moveTo:(CGPoint)place time:(NSTimeInterval)time { [self.path moveToPoint:place atOffset:time]; }
- (void)liftAt:(NSTimeInterval)time { [self.path liftUpAtOffset:time]; }

@end

NSString *PlayFingers(NSArray<Finger *> *fingers, UIInterfaceOrientation orientation) {
    id record = [[NSClassFromString(@"XCSynthesizedEventRecord") alloc] initWithName:@"Fingers" interfaceOrientation:orientation];
    for (Finger *finger in fingers) {
        if (finger.path) { [record addPointerEventPath:finger.path]; }
    }
    id device = XCUIDevice.sharedDevice;
    if (!record || ![device respondsToSelector:@selector(eventSynthesizer)]) { return @"This Xcode has no way to use several fingers"; }

    __block NSString *problem = @"The gesture did not end";
    XCTestExpectation *isDone = [[XCTestExpectation alloc] initWithDescription:@"All fingers lifted"];
    [[device eventSynthesizer] synthesizeEvent:record completion:^(BOOL worked, NSError *error) {
        problem = worked ? nil : (error.localizedDescription ?: @"iOS refused the gesture");
        [isDone fulfill];
    }];
    [XCTWaiter waitForExpectations:@[isDone] timeout:120];
    return problem;
}
