#import <Metal/Metal.h>\n#import "Hook.h"
#include <vector>
#include <mutex>
static UIWindow*gWin=nullptr,*gMenuWin=nullptr,*gMetalWin=nullptr;
static id<MTLDevice>gDev; static id<MTLCommandQueue>gQ; static CAMetalLayer*gLayer;
@interface FFESPView:UIView@end
@implementation FFESPView
-(BOOL)pointInside:(CGPoint)p withEvent:(UIEvent*)e{return NO;}
-(void)drawRect:(CGRect)r{
    CGContextRef c=UIGraphicsGetCurrentContext(); CGContextSetLineWidth(c,1.2);
    CGFloat w=self.bounds.size.width,h=self.bounds.size.height; CGPoint ctr={w/2,h/2};
    CGContextSetStrokeColorWithColor(c,[UIColor colorWithWhite:1 alpha:.25].CGColor);
    CGContextStrokeEllipseInRect(c,CGRectMake(ctr.x-gCfg.fov/2,ctr.y-gCfg.fov/2,gCfg.fov,gCfg.fov));
    std::vector<FFEntity>snap;{std::lock_guard<std::mutex>lk(gEntMutex);snap=gEntities;}
    if(!gCfg.esp)return;
    for(auto&e:snap){if(!e.visible)continue; UIColor*col=[UIColor colorWithRed:.2 green:1 blue:.35 alpha:1];
        if(gCfg.box){CGContextSetStrokeColorWithColor(c,col.CGColor);CGContextStrokeRect(c,e.box);}
        if(gCfg.skeleton){CGContextMoveToPoint(c,e.box.origin.x,CGRectGetMaxY(e.box));CGContextAddLineToPoint(c,CGRectGetMaxX(e.box),e.box.origin.y);CGContextStrokePath(c);}
        if(gCfg.healthBar){CGFloat p=MAX(0,MIN(1,e.health/100.f));CGRect bar={e.box.origin.x-5,e.box.origin.y,3,e.box.size.height};
            CGContextSetFillColorWithColor(c,[UIColor colorWithWhite:0 alpha:.6].CGColor);CGContextFillRect(c,bar);
            CGRect f=bar;f.size.height*=p;f.origin.y+=bar.size.height-f.size.height;
            CGContextSetFillColorWithColor(c,[UIColor colorWithHue:p*.33 saturation:1 brightness:1 alpha:1].CGColor);CGContextFillRect(c,f);}
        if(gCfg.names){NSString*t=[NSString stringWithFormat:@"%.0f HP",e.health];[t drawAtPoint:CGPointMake(e.box.origin.x,e.box.origin.y-14) withAttributes:@{NSFontAttributeName:[UIFont boldSystemFontOfSize:10],NSForegroundColorAttributeName:col}];}
        if(gCfg.distance){NSString*t=[NSString stringWithFormat:@"%.0fm",e.distance];[t drawAtPoint:CGPointMake(e.box.origin.x,CGRectGetMaxY(e.box)+2) withAttributes:@{NSFontAttributeName:[UIFont systemFontOfSize:9],NSForegroundColorAttributeName:col}];}
    }
}
@end
@interface FFMenuPanel:UIView@end
@implementation FFMenuPanel
-(instancetype)initWithFrame:(CGRect)f{ if(!(self=[super initWithFrame:f]))return nil;
    self.backgroundColor=[UIColor colorWithWhite:.07 alpha:.88];self.layer.cornerRadius=12;
    NSArray*names=@[@"ESP",@"Aim",@"Box",@"HP",@"Name",@"Dist",@"NoRec",@"Speed"];__block CGFloat y=30;
    for(NSString*n in names){UILabel*l=[UILabel new];l.text=n;l.font=[UIFont systemFontOfSize:11];l.textColor=UIColor.whiteColor;l.frame={10,y,70,24};
        UISwitch*s=[UISwitch new];s.transform=CGAffineTransformMakeScale(.62,.62);s.frame={86,y-2,51,28};
        if([n isEqual:@"ESP"])s.on=gCfg.esp;else if([n isEqual:@"Aim"])s.on=gCfg.aimbot;else if([n isEqual:@"Box"])s.on=gCfg.box;
        else if([n isEqual:@"HP"])s.on=gCfg.healthBar;else if([n isEqual:@"Name"])s.on=gCfg.names;else if([n isEqual:@"Dist"])s.on=gCfg.distance;
        else if([n isEqual:@"NoRec"])s.on=gCfg.noRecoil;else s.on=gCfg.speedHack;
        [s addTarget:self action:@selector(tog:) forControlEvents:UIControlEventValueChanged]; [self addSubview:l];[self addSubview:s];y+=27;} return self; }
-(void)tog:(UISwitch*)s{CGFloat y=s.frame.origin.y+2;
    if(y<35)gCfg.esp=s.on;else if(y<62)gCfg.aimbot=s.on;else if(y<89)gCfg.box=s.on;
    else if(y<116)gCfg.healthBar=s.on;else if(y<143)gCfg.names=s.on;else if(y<170)gCfg.distance=s.on;
    else if(y<197)gCfg.noRecoil=s.on;else gCfg.speedHack=s.on; FFSaveConfig();}
@end
@interface FFMenuVC:UIViewController@property(strong)FFMenuPanel*panel;@property(strong)UIButton*fab;@end
@implementation FFMenuVC
-(void)viewDidLoad{[super viewDidLoad];self.view.backgroundColor=UIColor.clearColor;
    self.fab=[UIButton buttonWithType:UIButtonTypeCustom];self.fab.frame={14,90,52,52};
    self.fab.backgroundColor=[UIColor colorWithRed:.55 green:.15 blue:.85 alpha:.92];self.fab.layer.cornerRadius=26;
    [self.fab setTitle:@"FF" forState:UIControlStateNormal];[self.fab setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    self.fab.titleLabel.font=[UIFont boldSystemFontOfSize:18];
    [self.fab addTarget:self action:@selector(tap) forControlEvents:UIControlEventTouchUpInside]; [self.view addSubview:self.fab];
    self.panel=[FFMenuPanel new];self.panel.frame={0,0,150,240};self.panel.hidden=YES;
    self.panel.center={self.view.bounds.size.width-90,190};[self.view addSubview:self.panel];}
-(void)tap{self.panel.hidden=!self.panel.hidden;}
@end
@interface FFESPVC:UIViewController@end
@implementation FFESPVC
-(void)viewDidLoad{[super viewDidLoad];FFESPView*v=[FFESPView new];v.frame=self.view.bounds;
    v.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;v.tag=700;[self.view addSubview:v];}
@end
static void Build(UIWindow*__strong*out,UIViewController*vc,CGFloat lvl,BOOL touch){
    UIWindowScene*sc=(UIWindowScene*)UIApplication.sharedApplication.connectedScenes.allObjects.firstObject;if(!sc)return;
    UIWindow*w=[[UIWindow alloc] initWithWindowScene:sc];w.frame=sc.coordinateSpace.bounds;w.windowLevel=lvl;
    w.rootViewController=vc;w.backgroundColor=UIColor.clearColor;w.hidden=NO;w.userInteractionEnabled=touch;*out=w;}
void FFStartOverlay(void){ dispatch_async(dispatch_get_main_queue(),^{
    for(int i=0;i<100;i++){UIWindowScene*sc=(UIWindowScene*)UIApplication.sharedApplication.connectedScenes.allObjects.firstObject;
        if(sc&&sc.activationState!=UISceneActivationStateUnattached)break; usleep(200000);}
    Build(&gWin,[FFESPVC new],UIWindowLevelAlert+100,NO); Build(&gMenuWin,[FFMenuVC new],UIWindowLevelAlert+101,YES); FFLog(@"overlay up");}); }
void FFRefreshOverlay(void){ dispatch_async(dispatch_get_main_queue(),^{ UIView*v=[gWin.rootViewController.view viewWithTag:700];[v setNeedsDisplay];}); }
@interface FFMetalView : UIView + (Class)layerClass; @end
@implementation FFMetalView + (Class)layerClass { return [CAMetalLayer class]; } @end
void FFStartMetalOverlay(void){
    gDev=MTLCreateSystemDefaultDevice(); if(!gDev)return; gQ=[gDev newCommandQueue];
    dispatch_async(dispatch_get_main_queue(),^{
        UIWindowScene*sc=(UIWindowScene*)UIApplication.sharedApplication.connectedScenes.allObjects.firstObject;if(!sc)return;
        gMetalWin=[[UIWindow alloc] initWithWindowScene:sc];gMetalWin.frame=sc.coordinateSpace.bounds;
        gMetalWin.windowLevel=UIWindowLevelAlert+100;gMetalWin.backgroundColor=UIColor.clearColor;gMetalWin.hidden=NO;gMetalWin.userInteractionEnabled=NO;
        FFMetalView*root=[[FFMetalView alloc] initWithFrame:sc.coordinateSpace.bounds];
        gLayer=(CAMetalLayer*)root.layer; gLayer.device=gDev; gLayer.pixelFormat=MTLPixelFormatBGRA8Unorm;
        gLayer.drawableSize=sc.coordinateSpace.bounds.size; [gMetalWin addSubview:root];
        NSTimer*t=[NSTimer scheduledTimerWithTimeInterval:1.0/60.0 repeats:YES block:^(NSTimer*){
            id<CAMetalDrawable>d=[gLayer nextDrawable];if(!d)return;
            id<MTLCommandBuffer>cb=[gQ commandBuffer]; MTLRenderPassDescriptor *rp=[MTLRenderPassDescriptor renderPassDescriptor];
            rp.colorAttachments[0].texture=d.texture; rp.colorAttachments[0].loadAction=MTLLoadActionClear;
            rp.colorAttachments[0].clearColor=MTLClearColorMake(0,0,0,0); rp.colorAttachments[0].storeAction=MTLStoreActionStore;
            id<MTLRenderCommandEncoder>enc=[cb renderCommandEncoderWithDescriptor:rp]; [enc endEncoding];
            [cb presentDrawable:d]; [cb commit]; }]; (void)t; FFLog(@"metal overlay up");});
}
