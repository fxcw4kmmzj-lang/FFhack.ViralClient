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
    self.backgroundColor = [UIColor colorWithWhite:0.07 alpha:0.88];
    self.layer.cornerRadius = 12;
    self.layer.borderWidth = 1;
    self.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.2].CGColor;

    UILabel *t = [[UILabel alloc] initWithFrame:CGRectMake(10, 6, 130, 18)];
    t.text = @"FFHACK 2.0";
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
        if ([n isEqual:@"ESP"]) s.on = gCfg.esp;
        else if ([n isEqual:@"Aim"]) s.on = gCfg.aimbot;
        else if ([n isEqual:@"Box"]) s.on = gCfg.box;
        else if ([n isEqual:@"HP"]) s.on = gCfg.healthBar;
        else if ([n isEqual:@"Name"]) s.on = gCfg.names;
        else if ([n isEqual:@"Dist"]) s.on = gCfg.distance;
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
@end

@interface FFMenuVC : UIViewController
@property (nonatomic, strong) FFMenuPanel *panel;
@property (nonatomic, strong) UIButton *fab;
@end

@implementation FFMenuVC
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor clearColor];

    // Floating round icon — tap to open/close the panel, drag to move it.
    self.fab = [UIButton buttonWithType:UIButtonTypeCustom];
    self.fab.frame = CGRectMake(14, 90, 52, 52);
    self.fab.backgroundColor = [UIColor colorWithRed:0.55 green:0.15 blue:0.85 alpha:0.92];
    self.fab.layer.cornerRadius = 26;
    self.fab.layer.borderWidth = 2;
    self.fab.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.55].CGColor;
    self.fab.clipsToBounds = YES;
    [self.fab setTitle:@"FF" forState:UIControlStateNormal];
    [self.fab setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    self.fab.titleLabel.font = [UIFont boldSystemFontOfSize:18];
    [self.fab addTarget:self action:@selector(tapFab) forControlEvents:UIControlEventTouchUpInside];
    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(dragFab:)];
    [self.fab addGestureRecognizer:pan];
    [self.view addSubview:self.fab];

    self.panel = [[FFMenuPanel alloc] initWithFrame:CGRectMake(0, 0, 150, 200)];
    self.panel.hidden = YES;
    self.panel.center = CGPointMake(self.view.bounds.size.width - 90, 190);
    [self.view addSubview:self.panel];

    UIPanGestureRecognizer *ppan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(dragPanel:)];
    [self.panel addGestureRecognizer:ppan];
}

- (void)tapFab {
    self.panel.hidden = !self.panel.hidden;
}

- (void)dragFab:(UIPanGestureRecognizer *)g {
    CGPoint t = [g translationInView:self.view];
    self.fab.center = CGPointMake(self.fab.center.x + t.x, self.fab.center.y + t.y);
    [g setTranslation:CGPointZero inView:self.view];
}

- (void)dragPanel:(UIPanGestureRecognizer *)g {
    CGPoint t = [g translationInView:self.view];
    self.panel.center = CGPointMake(self.panel.center.x + t.x, self.panel.center.y + t.y);
    [g setTranslation:CGPointZero inView:self.view];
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
    w.userInteractionEnabled = touch;
    *out = w;
}

static void ShowOverlayNow(void) {
    // ESP layer: never intercepts touches, so the game stays fully usable.
    BuildWindow(&gWin, [FFESPVC new], UIWindowLevelAlert + 100, NO);
    // Menu layer: holds the floating icon + panel.
    BuildWindow(&gMenuWin, [FFMenuVC new], UIWindowLevelAlert + 101, YES);
    FFLog(@"overlay up (esp=%d menu=%d)", gWin != nil, gMenuWin != nil);
}

void FFStartOverlay(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        // The scene may not exist yet while the dylib constructor runs early.
        for (int i = 0; i < 100; i++) {
            UIWindowScene *sc = (UIWindowScene *)UIApplication.sharedApplication.connectedScenes.allObjects.firstObject;
            if (sc && sc.activationState != UISceneActivationStateUnattached) { ShowOverlayNow(); return; }
            usleep(200000);
        }
        ShowOverlayNow();
    });
}

void FFRefreshOverlay(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIView *v = [gWin.rootViewController.view viewWithTag:700];
        [v setNeedsDisplay];
    });
}
