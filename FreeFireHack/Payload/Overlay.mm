#import <Metal/Metal.h>
#import "Hook.h"

static UIWindow *gWin = nullptr, *gMenuWin = nullptr, *gMetalWin = nullptr;
static id<MTLDevice> gDev;
static id<MTLCommandQueue> gQ;
static CAMetalLayer *gLayer;

@interface FFESPView : UIView @end
@implementation FFESPView
- (BOOL)pointInside:(CGPoint)p withEvent:(UIEvent *)e { return NO; }
- (void)drawRect:(CGRect)rect {
    CGContextRef c = UIGraphicsGetCurrentContext();
    CGContextSetLineWidth(c, 1.2);
    CGFloat w = self.bounds.size.width, h = self.bounds.size.height;
    CGPoint ctr = {w/2, h/2};
    CGContextSetStrokeColorWithColor(c, [UIColor colorWithWhite:1 alpha:0.25].CGColor);
    CGContextStrokeEllipseInRect(c, CGRectMake(ctr.x - gCfg.fov/2, ctr.y - gCfg.fov/2, gCfg.fov, gCfg.fov));
    
    std::vector<FFEntity> snap;
    { std::lock_guard<std::mutex> lk(gEntMutex); snap = gEntities; }
    if (!gCfg.esp) return;
    
    for (auto &e : snap) {
        if (!e.visible) continue;
        UIColor *col = [UIColor colorWithRed:0.2 green:1 blue:0.35 alpha:1];
        if (gCfg.box) {
            CGContextSetStrokeColorWithColor(c, col.CGColor);
            CGContextStrokeRect(c, e.box);
        }
    }
}
@end

void FFStartOverlay(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIWindowScene *sc = (UIWindowScene *)UIApplication.sharedApplication.connectedScenes.allObjects.firstObject;
        if (!sc) return;
        gWin = [[UIWindow alloc] initWithWindowScene:sc];
        gWin.frame = sc.coordinateSpace.bounds;
        gWin.windowLevel = UIWindowLevelAlert + 100;
        gWin.rootViewController = ({ UIViewController *vc = [UIViewController new]; vc.view = [[FFESPView alloc] initWithFrame:gWin.bounds]; vc; });
        gWin.backgroundColor = [UIColor clearColor];
        gWin.hidden = NO;
        gWin.userInteractionEnabled = NO;
        FFLog(@"overlay up");
    });
}

void FFStartMetalOverlay(void) {
    FFLog(@"Metal overlay requested, falling back to standard overlay");
    FFStartOverlay();
}

void FFRefreshOverlay(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (gWin && gWin.rootViewController) [gWin.rootViewController.view setNeedsDisplay];
    });
}
