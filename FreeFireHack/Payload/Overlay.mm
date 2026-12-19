#import "Hook.h"

static UIWindow *gWin = nullptr;
static UIWindow *gMenuWin = nullptr;

@interface FFESPView : UIView @end

@implementation FFESPView
- (BOOL)pointInside:(CGPoint)p withEvent:(UIEvent *)e { return NO; }

- (void)drawRect:(CGRect)rect {
    CGContextRef c = UIGraphicsGetCurrentContext();
    CGContextSetLineWidth(c, 1.2);

    CGFloat w = self.bounds.size.width, h = self.bounds.size.height;
    CGPoint center = CGPointMake(w / 2, h / 2);
    CGContextSetStrokeColorWithColor(c, [UIColor colorWithWhite:1 alpha:0.25].CGColor);
    CGContextStrokeEllipseInRect(c, CGRectMake(center.x - gCfg.fov / 2,
                                               center.y - gCfg.fov / 2,
                                               gCfg.fov, gCfg.fov));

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
        if (gCfg.skeleton) {
            CGContextMoveToPoint(c, e.box.origin.x, e.box.origin.y + e.box.size.height);
            CGContextAddLineToPoint(c, e.box.origin.x + e.box.size.width, e.box.origin.y);
            CGContextStrokePath(c);
        }
        if (gCfg.healthBar) {
            CGFloat pct = MAX(0.f, MIN(1.f, e.health / 100.f));
            CGRect bar = CGRectMake(e.box.origin.x - 5, e.box.origin.y, 3, e.box.size.height);
            CGContextSetFillColorWithColor(c, [UIColor colorWithWhite:0 alpha:0.6].CGColor);
            CGContextFillRect(c, bar);
            CGRect fill = bar;
            fill.size.height *= pct;
            fill.origin.y += bar.size.height - fill.size.height;
            CGContextSetFillColorWithColor(c, [UIColor colorWithHue:pct * 0.33
                                                        saturation:1 brightness:1 alpha:1].CGColor);
            CGContextFillRect(c, fill);
        }
        if (gCfg.names) {
            NSString *t = [NSString stringWithFormat:@"%.0f HP", e.health];
            [t drawAtPoint:CGPointMake(e.box.origin.x, e.box.origin.y - 14)
            withAttributes:@{ NSFontAttributeName: [UIFont boldSystemFontOfSize:10],
                              NSForegroundColorAttributeName: col }];
        }
        if (gCfg.distance) {
            NSString *t = [NSString stringWithFormat:@"%.0fm", e.distance];
            [t drawAtPoint:CGPointMake(e.box.origin.x, CGRectGetMaxY(e.box) + 2)
            withAttributes:@{ NSFontAttributeName: [UIFont systemFontOfSize:9],
                              NSForegroundColorAttributeName: col }];
        }
    }
}
@end

static void ApplyConfigFromMenu(void) { FFSaveConfig(); }

@interface FFMenuPanel : UIView
@property (nonatomic, strong) UILabel *head;
@end

@implementation FFMenuPanel
- (instancetype)initWithFrame:(CGRect)f {
    if (!(self = [super initWithFrame:f])) return nil;
    self.backgroundColor = [UIColor colorWithWhite:0.07 alpha:0.85];
    self.layer.cornerRadius = 12;
    self.layer.borderWidth = 1;
    self.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.2].CGColor;

    UILabel *t = [[UILabel alloc] initWithFrame:CGRectMake(10, 6, 150, 18)];
    t.text = @"FFHACK 2.0  ⋮⋮";
    t.font = [UIFont boldSystemFontOfSize:12];
    t.textColor = [UIColor whiteColor];
    [self addSubview:t];
    self.head = t;

    NSArray *names = @[@"ESP", @"Aim", @"Box", @"HP", @"Name", @"Dist"];
    __block CGFloat y = 30;
    for (NSString *n in names) {
        UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(10, y, 70, 24)];
        l.text = n; l.font = [UIFont systemFontOfSize:11]; l.textColor = [UIColor whiteColor];
        UISwitch *s = [[UISwitch alloc] initWithFrame:CGRectMake(86, y - 2, 51, 28)];
        s.transform = CGAffineTransformMakeScale(0.62, 0.62);
        BOOL *slot = nullptr;
        if ([n isEqual:@"ESP"]) slot = &gCfg.esp;
        else if ([n isEqual:@"Aim"]) slot = &gCfg.aimbot;
        else if ([n isEqual:@"Box"]) slot = &gCfg.box;
        else if ([n isEqual:@"HP"]) slot = &gCfg.healthBar;
        else if ([n isEqual:@"Name"]) slot = &gCfg.names;
        else if ([n isEqual:@"Dist"]) slot = &gCfg.distance;
        s.on = slot ? *slot : NO;
        s.tag = (NSInteger)(y * 10);
        [s addTarget:self action:@selector(toggled:) forControlEvents:UIControlEventValueChanged];
        [self addSubview:l]; [self addSubview:s];
        y += 27;
    }
    return self;
}

- (void)toggled:(UISwitch *)s {
    CGFloat y = s.frame.origin.y + 2;
    if (y < 35) gCfg.esp = s.isOn;
    else if (y < 62) gCfg.aimbot = s.isOn;
    else if (y < 89) gCfg.box = s.isOn;
    else if (y < 116) gCfg.healthBar = s.isOn;
    else if (y < 143) gCfg.names = s.isOn;
    else gCfg.distance = s.isOn;
    ApplyConfigFromMenu();
}

- (void)touchesMoved:(NSSet<UITouch *> *)t withEvent:(UIEvent *)e {
    CGPoint p = [[t anyObject] locationInView:self.superview];
    self.center = p;
}
@end

@interface FFMenuVC : UIViewController @end
@implementation FFMenuVC
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor clearColor];
    FFMenuPanel *p = [[FFMenuPanel alloc] initWithFrame:CGRectMake(8, 60, 150, 200)];
    [self.view addSubview:p];
}
@end

@interface FFESPVC : UIViewController @end
@implementation FFESPVC
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor clearColor];
    FFESPView *v = [[FFESPView alloc] initWithFrame:self.view.bounds];
    v.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    v.backgroundColor = [UIColor clearColor];
    v.opaque = NO;
    [self.view addSubview:v];
    v.tag = 700;
}
@end

static void BuildWindow(UIWindow * __strong *out, UIViewController *vc, CGFloat level, BOOL touch) {
    UIWindowScene *sc = (UIWindowScene *)UIApplication.sharedApplication.connectedScenes.allObjects.firstObject;
    if (!sc) return;
    UIWindow *w = [[UIWindow alloc] initWithWindowScene:sc];
    w.frame = sc.coordinateSpace.bounds;
    w.windowLevel = level;
    w.rootViewController = vc;
    w.backgroundColor = [UIColor clearColor];
    w.hidden = NO;
    if (!touch) w.userInteractionEnabled = YES;
    *out = w;
}

void FFStartOverlay(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        BuildWindow(&gWin, [FFESPVC new], UIWindowLevelAlert + 100, NO);
        BuildWindow(&gMenuWin, [FFMenuVC new], UIWindowLevelAlert + 101, YES);
        FFLog(@"overlay up");
    });
}

void FFRefreshOverlay(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIView *v = [gWin.rootViewController.view viewWithTag:700];
        [v setNeedsDisplay];
    });
}
