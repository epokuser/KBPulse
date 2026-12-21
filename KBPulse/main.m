#import <Cocoa/Cocoa.h>
#import "KBPPulseManager.h"
#import "KBPAnimator.h"

@interface KBPJSONTextView : NSTextView
@end
@implementation KBPJSONTextView
- (void)keyDown:(NSEvent *)event {
    NSString *key=event.charactersIgnoringModifiers.lowercaseString;
    NSEventModifierFlags flags=event.modifierFlags & NSEventModifierFlagDeviceIndependentFlagsMask;
    if ((flags & (NSEventModifierFlagControl|NSEventModifierFlagCommand)) && [key isEqualToString:@"a"]) { [self selectAll:nil]; return; }
    if ((flags & (NSEventModifierFlagControl|NSEventModifierFlagCommand)) && [key isEqualToString:@"c"]) { [self copy:nil]; return; }
    if ((flags & (NSEventModifierFlagControl|NSEventModifierFlagCommand)) && [key isEqualToString:@"v"]) { [self paste:nil]; return; }
    if ((flags & (NSEventModifierFlagControl|NSEventModifierFlagCommand)) && [key isEqualToString:@"x"]) { [self cut:nil]; return; }
    if ((flags & (NSEventModifierFlagControl|NSEventModifierFlagCommand)) && [key isEqualToString:@"z"]) { if (self.undoManager.canUndo) [self.undoManager undo]; return; }
    [super keyDown:event];
}
@end

@interface KBPGreenScroller : NSScroller
@end
@implementation KBPGreenScroller
- (void)drawKnob {
    NSRect knob=[self rectForPart:NSScrollerKnob];
    if (NSIsEmptyRect(knob)) return;
    CGFloat inset=1.0;
    knob=NSInsetRect(knob,inset,inset);
    NSBezierPath *shape=[NSBezierPath bezierPathWithRoundedRect:knob xRadius:MAX(2,MIN(knob.size.width,knob.size.height)/2) yRadius:MAX(2,MIN(knob.size.width,knob.size.height)/2)];
    [[NSColor colorWithSRGBRed:116.0/255.0 green:178.0/255.0 blue:2.0/255.0 alpha:0.95] setFill]; [shape fill];
}
- (void)drawKnobSlotInRect:(NSRect)slotRect highlight:(BOOL)flag {
    if (NSIsEmptyRect(slotRect)) return;
    NSBezierPath *track=[NSBezierPath bezierPathWithRoundedRect:NSInsetRect(slotRect,1,1) xRadius:3 yRadius:3];
    [[NSColor colorWithSRGBRed:116.0/255.0 green:178.0/255.0 blue:2.0/255.0 alpha:0.16] setFill]; [track fill];
}
@end

@interface KBPTabChrome : NSView
@property NSInteger activeTab;
@property NSColor *accent;
@end
@implementation KBPTabChrome
- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    NSBezierPath *base=[NSBezierPath bezierPath]; [base moveToPoint:NSMakePoint(0,3)]; [base lineToPoint:NSMakePoint(self.bounds.size.width,3)];
    base.lineWidth=3; [self.accent setStroke]; [base stroke];
    for (CGFloat x=207; x<self.bounds.size.width; x+=185) { NSBezierPath *slash=[NSBezierPath bezierPath]; [slash moveToPoint:NSMakePoint(x,8)]; [slash curveToPoint:NSMakePoint(x+27,84) controlPoint1:NSMakePoint(x+7,33) controlPoint2:NSMakePoint(x+20,62)]; slash.lineWidth=4; [slash stroke]; }
    CGFloat left=self.activeTab==0?70:238; CGFloat right=self.activeTab==0?178:318;
    NSBezierPath *wave=[NSBezierPath bezierPath]; [wave moveToPoint:NSMakePoint(left,11)]; [wave curveToPoint:NSMakePoint(right,11) controlPoint1:NSMakePoint(left+30,27) controlPoint2:NSMakePoint(right-24,-3)]; wave.lineWidth=3; [wave stroke];
}
@end

@interface KBPulseApp : NSObject <NSApplicationDelegate>
@property NSWindow *window;
@property NSImage *appIcon;
@property NSView *root;
@property NSTextView *editor;
@property NSTextField *status;
@property NSTextView *preview;
@property NSScrollView *previewScroll;
@property NSButton *runButton;
@property NSButton *saveButton;
@property NSStatusItem *statusItem;
@property BOOL explicitQuit;
@property NSView *configureView;
@property NSView *statsView;
@property NSScrollView *profileScroll;
@property NSMutableArray<NSString *> *profiles;
@property NSString *selectedProfile;
@property NSString *animationProfile;
@property BOOL running;
@property BOOL configureSelected;
@property NSUInteger generation;
@property NSDate *startedAt;
@property KBPTabChrome *tabChrome;
@property BOOL lastSaveSucceeded;
@property BOOL profileDirty;
@property BOOL loadingProfile;
@property NSMutableDictionary<NSString *, NSView *> *profileIndicators;
@property NSTimeInterval trackedSeconds;
@property NSTextField *runtimeLabel;
@property NSTimer *statsTimer;
@end

@implementation KBPulseApp
- (NSURL *)profilesURL {
    NSURL *url = [[[NSBundle mainBundle] bundleURL] URLByAppendingPathComponent:@"Contents/Resources/Profiles" isDirectory:YES];
    [[NSFileManager defaultManager] createDirectoryAtURL:url withIntermediateDirectories:YES attributes:nil error:nil];
    return url;
}
- (NSURL *)activeProfileURL { return [[[NSBundle mainBundle] bundleURL] URLByAppendingPathComponent:@"Contents/Resources/ActiveProfile.txt"]; }
- (NSURL *)statsURL { return [[[NSBundle mainBundle] bundleURL] URLByAppendingPathComponent:@"Contents/Resources/StatsSeconds.txt"]; }
- (void)loadAnimationProfile { NSString *stored=[NSString stringWithContentsOfURL:[self activeProfileURL] encoding:NSUTF8StringEncoding error:nil]; stored=[stored stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]; if ([self.profiles containsObject:stored]) self.animationProfile=stored; else if ([self.profiles containsObject:@"Yawn.json"]) self.animationProfile=@"Yawn.json"; else self.animationProfile=self.profiles.firstObject; }
- (NSColor *)green { return [NSColor colorWithCalibratedRed:0.35 green:1 blue:0.06 alpha:1]; }
- (NSScroller *)greenScroller { KBPGreenScroller *scroller=[KBPGreenScroller new]; scroller.knobStyle=NSScrollerKnobStyleLight; return scroller; }
- (NSTextField *)label:(NSString *)text size:(CGFloat)size color:(NSColor *)color {
    NSTextField *field = [NSTextField labelWithString:text]; field.font = [NSFont systemFontOfSize:size]; field.textColor = color; return field;
}
- (void)applicationDidFinishLaunching:(NSNotification *)note {
    self.profiles = [NSMutableArray array]; self.configureSelected = YES;
    self.window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0,0,900,620) styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable|NSWindowStyleMaskMiniaturizable|NSWindowStyleMaskResizable backing:NSBackingStoreBuffered defer:NO];
    self.window.title = @"KBPulse"; self.window.minSize = NSMakeSize(680,480); [self.window center];
    NSImage *logo=[[NSImage alloc] initWithContentsOfFile:[[NSBundle mainBundle] pathForResource:@"LOGO" ofType:@"png"]]; if (logo) { self.appIcon=logo; NSApp.applicationIconImage=logo; }
    self.root = [[NSView alloc] initWithFrame:self.window.contentView.bounds]; self.root.autoresizingMask = NSViewWidthSizable|NSViewHeightSizable; self.root.wantsLayer=YES; self.root.layer.backgroundColor=[NSColor colorWithCalibratedWhite:0.08 alpha:1].CGColor; self.window.contentView=self.root;
    self.tabChrome=[[KBPTabChrome alloc] initWithFrame:NSMakeRect(20,545,860,92)]; self.tabChrome.accent=self.green; self.tabChrome.activeTab=0; [self.root addSubview:self.tabChrome];
    NSButton *configure=[self tab:@"configure" action:@selector(showConfigure:)]; configure.frame=NSMakeRect(42,568,165,48); [self.root addSubview:configure];
    NSButton *stats=[self tab:@"stats" action:@selector(showStats:)]; stats.frame=NSMakeRect(258,568,110,48); [self.root addSubview:stats];
    self.configureView=[[NSView alloc] initWithFrame:NSMakeRect(25,100,850,435)]; self.configureView.autoresizingMask=NSViewWidthSizable|NSViewHeightSizable; [self.root addSubview:self.configureView];
    self.statsView=[[NSView alloc] initWithFrame:self.configureView.frame]; self.statsView.autoresizingMask=self.configureView.autoresizingMask; [self.root addSubview:self.statsView];
    [self buildConfigure]; [self buildStats];
    self.status=[self label:@"Ready" size:13 color:self.green]; self.status.frame=NSMakeRect(30,94,840,24); [self.root addSubview:self.status];
    NSView *bottomDivider=[[NSView alloc] initWithFrame:NSMakeRect(0,88,900,3)]; bottomDivider.wantsLayer=YES; bottomDivider.layer.backgroundColor=self.green.CGColor; [self.root addSubview:bottomDivider];
    NSButton *openProfiles=[NSButton buttonWithTitle:@"save files" target:self action:@selector(openProfilesFolder:)]; openProfiles.frame=NSMakeRect(25,30,145,48); openProfiles.bezelStyle=NSBezelStyleRounded; openProfiles.font=[NSFont systemFontOfSize:15 weight:NSFontWeightMedium]; openProfiles.contentTintColor=self.green; [self.root addSubview:openProfiles];
    NSButton *refresh=[NSButton buttonWithTitle:@"refresh" target:self action:@selector(refreshFromDisk:)]; refresh.frame=NSMakeRect(190,30,125,48); refresh.bezelStyle=NSBezelStyleRounded; refresh.font=[NSFont systemFontOfSize:15 weight:NSFontWeightMedium]; refresh.contentTintColor=self.green; [self.root addSubview:refresh];
    self.saveButton=[NSButton buttonWithTitle:@"save profile" target:self action:@selector(saveProfile:)]; self.saveButton.frame=NSMakeRect(335,30,145,48); self.saveButton.bezelStyle=NSBezelStyleRounded; self.saveButton.font=[NSFont systemFontOfSize:15 weight:NSFontWeightMedium]; self.saveButton.contentTintColor=self.green; [self.root addSubview:self.saveButton];
    NSButton *useButton=[NSButton buttonWithTitle:@"use this" target:self action:@selector(useCurrentProfile:)]; useButton.frame=NSMakeRect(500,30,145,48); useButton.bezelStyle=NSBezelStyleRounded; useButton.font=[NSFont systemFontOfSize:15 weight:NSFontWeightMedium]; useButton.contentTintColor=self.green; [self.root addSubview:useButton];
    self.runButton=[NSButton buttonWithTitle:@"start" target:self action:@selector(toggleRun:)]; self.runButton.frame=NSMakeRect(700,25,170,56); self.runButton.bezelStyle=NSBezelStyleRounded; self.runButton.font=[NSFont systemFontOfSize:22 weight:NSFontWeightMedium]; self.runButton.contentTintColor=self.green; [self.root addSubview:self.runButton];
    [self installStatusItem];
    [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskKeyDown handler:^NSEvent *(NSEvent *event) { if ((event.modifierFlags & NSEventModifierFlagControl) && [event.charactersIgnoringModifiers.lowercaseString isEqualToString:@"q"]) { [self hideConfigurator:nil]; return nil; } return event; }];
    [self refreshProfiles]; [self loadAnimationProfile]; [self loadTrackedSeconds]; [self showConfigure:nil]; [self updateRuntimeDisplay]; self.statsTimer=[NSTimer scheduledTimerWithTimeInterval:1.0 target:self selector:@selector(statsTimerFired:) userInfo:nil repeats:YES]; [self toggleRun:nil];
}
- (NSButton *)tab:(NSString *)title action:(SEL)action { NSButton *b=[NSButton buttonWithTitle:title target:self action:action]; b.bezelStyle=NSBezelStyleRegularSquare; b.font=[NSFont systemFontOfSize:26 weight:NSFontWeightMedium]; b.contentTintColor=self.green; return b; }
- (void)line:(NSRect)frame { NSView *v=[[NSView alloc] initWithFrame:frame]; v.wantsLayer=YES; v.layer.backgroundColor=self.green.CGColor; [self.root addSubview:v]; }
- (void)buildConfigure {
    NSScrollView *scroll=[[NSScrollView alloc] initWithFrame:NSMakeRect(0,360,805,75)]; scroll.hasHorizontalScroller=YES; scroll.hasVerticalScroller=NO; scroll.autohidesScrollers=YES; scroll.scrollerStyle=NSScrollerStyleOverlay; scroll.horizontalScroller=[self greenScroller]; self.profileScroll=scroll; [self.configureView addSubview:scroll];
    NSView *holder=[[NSView alloc] initWithFrame:NSMakeRect(0,0,805,70)]; scroll.documentView=holder;
    NSButton *add=[NSButton buttonWithTitle:@"＋" target:self action:@selector(addProfile:)]; add.frame=NSMakeRect(812,370,38,50); add.contentTintColor=self.green; [self.configureView addSubview:add];
    NSScrollView *editScroll=[[NSScrollView alloc] initWithFrame:NSMakeRect(0,25,520,320)]; editScroll.hasVerticalScroller=YES; editScroll.scrollerStyle=NSScrollerStyleOverlay; editScroll.verticalScroller=[self greenScroller]; editScroll.borderType=NSBezelBorder; [self.configureView addSubview:editScroll];
    self.editor=[[KBPJSONTextView alloc] initWithFrame:NSMakeRect(0,0,500,320)]; self.editor.minSize=NSMakeSize(0,320); self.editor.maxSize=NSMakeSize(CGFLOAT_MAX,CGFLOAT_MAX); self.editor.verticallyResizable=YES; self.editor.font=[NSFont monospacedSystemFontOfSize:13 weight:NSFontWeightRegular]; self.editor.textColor=[NSColor whiteColor]; self.editor.backgroundColor=[NSColor colorWithCalibratedWhite:.13 alpha:1]; editScroll.documentView=self.editor;
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(editorDidChange:) name:NSTextDidChangeNotification object:self.editor];
    NSTextField *hint=[self label:@"Paste a KBPulse profile JSON here. Save stores it inside this app." size:13 color:self.green]; hint.frame=NSMakeRect(0,345,520,22); [self.configureView addSubview:hint];
    NSTextField *previewTitle=[self label:@"Animation steps" size:18 color:self.green]; previewTitle.frame=NSMakeRect(555,320,260,28); [self.configureView addSubview:previewTitle];
    self.previewScroll=[[NSScrollView alloc] initWithFrame:NSMakeRect(555,60,270,245)]; self.previewScroll.hasVerticalScroller=YES; self.previewScroll.hasHorizontalScroller=NO; self.previewScroll.autohidesScrollers=YES; self.previewScroll.scrollerStyle=NSScrollerStyleOverlay; self.previewScroll.verticalScroller=[self greenScroller]; self.previewScroll.borderType=NSNoBorder; [self.configureView addSubview:self.previewScroll];
    self.preview=[[NSTextView alloc] initWithFrame:NSMakeRect(0,0,270,245)]; self.preview.editable=NO; self.preview.selectable=YES; self.preview.drawsBackground=NO; self.preview.font=[NSFont systemFontOfSize:15]; self.preview.textColor=[NSColor whiteColor]; self.preview.textContainerInset=NSMakeSize(4,8); self.preview.textContainer.widthTracksTextView=YES; self.preview.verticallyResizable=NO; self.preview.horizontallyResizable=NO; self.previewScroll.documentView=self.preview;
}
- (void)buildStats {
    NSTextField *title=[self label:@"KBPulse stats" size:28 color:self.green]; title.frame=NSMakeRect(15,365,360,40); [self.statsView addSubview:title];
    NSTextField *caption=[self label:@"Total animation runtime" size:17 color:[NSColor whiteColor]]; caption.frame=NSMakeRect(15,300,400,28); [self.statsView addSubview:caption];
    self.runtimeLabel=[self label:@"00:00:00" size:40 color:self.green]; self.runtimeLabel.frame=NSMakeRect(15,235,400,55); [self.statsView addSubview:self.runtimeLabel];
    NSButton *reset=[NSButton buttonWithTitle:@"reset time" target:self action:@selector(resetTrackedTime:)]; reset.frame=NSMakeRect(15,175,140,42); reset.bezelStyle=NSBezelStyleRounded; reset.font=[NSFont systemFontOfSize:16 weight:NSFontWeightMedium]; reset.contentTintColor=self.green; [self.statsView addSubview:reset];
    NSTextField *body=[self label:@"Time is counted while a keyboard animation is running and is saved with this app." size:15 color:[NSColor whiteColor]]; body.frame=NSMakeRect(15,115,700,32); [self.statsView addSubview:body];
}
- (void)refreshProfiles {
    NSURL *dir=[self profilesURL]; NSArray *files=[[NSFileManager defaultManager] contentsOfDirectoryAtURL:dir includingPropertiesForKeys:nil options:NSDirectoryEnumerationSkipsHiddenFiles error:nil];
    [self.profiles removeAllObjects]; for (NSURL *u in files) if ([[u.pathExtension lowercaseString] isEqualToString:@"json"]) [self.profiles addObject:u.lastPathComponent];
    if (!self.profiles.count) { NSDictionary *defaultProfile=@{@"Name":@"Yawn (default)",@"Version":@"1.0.0",@"Description":@"A calm breathing animation",@"Animations":@[@{@"Name":@"Fade in",@"Brightness":@1,@"Fade Duration":@1200,@"Delay":@250},@{@"Name":@"Fade out",@"Brightness":@0,@"Fade Duration":@1200,@"Delay":@250}]}; NSData *data=[NSJSONSerialization dataWithJSONObject:defaultProfile options:NSJSONWritingPrettyPrinted error:nil]; [data writeToURL:[dir URLByAppendingPathComponent:@"Yawn.json"] atomically:YES]; [self.profiles addObject:@"Yawn.json"]; }
    if (!self.selectedProfile || ![self.profiles containsObject:self.selectedProfile]) self.selectedProfile=self.profiles.firstObject;
    NSView *holder=self.profileScroll.documentView; [holder.subviews makeObjectsPerformSelector:@selector(removeFromSuperview)]; self.profileIndicators=[NSMutableDictionary dictionary];
    CGFloat x=8; for (NSString *name in self.profiles) { NSString *title=[name stringByDeletingPathExtension]; NSButton *b=[self tab:title action:@selector(selectProfile:)]; CGFloat width=MAX(95,title.length*15+30); b.frame=NSMakeRect(x,8,width,52); b.identifier=name; [holder addSubview:b]; NSView *indicator=[[NSView alloc] initWithFrame:NSMakeRect(x+8,3,width-16,3)]; indicator.wantsLayer=YES; [holder addSubview:indicator]; self.profileIndicators[name]=indicator; x+=width+10; } holder.frame=NSMakeRect(0,0,MAX(805,x),70);
    [self updateProfileIndicators]; [self loadSelected];
}
- (void)loadSelected { if (!self.selectedProfile) return; self.loadingProfile=YES; NSURL *url=[[self profilesURL] URLByAppendingPathComponent:self.selectedProfile]; NSString *json=[NSString stringWithContentsOfURL:url encoding:NSUTF8StringEncoding error:nil]; self.editor.string=json ?: @""; self.loadingProfile=NO; self.profileDirty=NO; [self updateProfileIndicators]; id data=[NSJSONSerialization JSONObjectWithData:[json dataUsingEncoding:NSUTF8StringEncoding] options:0 error:nil]; NSArray *animations=[data isKindOfClass:NSDictionary.class]?data[@"Animations"]:nil; NSMutableString *text=[NSMutableString string]; for (NSUInteger i=0;i<animations.count;i++) { NSDictionary *a=animations[i]; id brightness=a[@"Brightness"]?:@"?"; id fade=a[@"Fade Duration"]?:@"?"; id delay=a[@"Delay"]?:@"?"; [text appendFormat:@"Step %lu\nFade to brightness %@ over %@ ms\nSet brightness to %@\nDelay %@ ms\n\n",(unsigned long)i+1,brightness,fade,brightness,delay]; } if (!text.length) [text appendString:@"No animation steps found."]; self.preview.string=text; CGFloat contentHeight=MAX(245,animations.count*95.0+18); self.preview.frame=NSMakeRect(0,0,270,contentHeight); }
- (void)editorDidChange:(NSNotification *)notification { if (self.loadingProfile) return; self.profileDirty=YES; [self updateProfileIndicators]; }
- (void)updateProfileIndicators { for (NSString *name in self.profileIndicators) { NSView *indicator=self.profileIndicators[name]; BOOL active=[name isEqualToString:self.selectedProfile]; indicator.layer.backgroundColor=(active?(self.profileDirty?[NSColor systemYellowColor]:self.green):[NSColor clearColor]).CGColor; } }
- (void)selectProfile:(NSButton *)sender { if (NSApp.currentEvent.clickCount>1) { [self renameProfile:sender]; return; } self.selectedProfile=sender.identifier; [self updateProfileIndicators]; [self loadSelected]; }
- (void)addProfile:(id)sender { NSUInteger number=1; NSSet *existing=[NSSet setWithArray:self.profiles]; while ([existing containsObject:[NSString stringWithFormat:@"Custom%lu.json",(unsigned long)number]]) number++; NSString *name=[NSString stringWithFormat:@"Custom%lu",(unsigned long)number]; self.selectedProfile=[name stringByAppendingPathExtension:@"json"]; self.profileDirty=YES; self.loadingProfile=YES; self.editor.string=[NSString stringWithFormat:@"{\n  \"Name\": \"%@\",\n  \"Version\": \"1.0.0\",\n  \"Animations\": [\n    { \"Name\": \"On\", \"Brightness\": 1, \"Fade Duration\": 500, \"Delay\": 250 },\n    { \"Name\": \"Off\", \"Brightness\": 0, \"Fade Duration\": 500, \"Delay\": 250 }\n  ]\n}",name]; self.loadingProfile=NO; [self updateProfileIndicators]; self.status.stringValue=[NSString stringWithFormat:@"Editing %@. Save profile to add it to the tabs.",name]; }
- (void)renameProfile:(NSButton *)sender { NSAlert *alert=[NSAlert new]; alert.messageText=@"Rename profile"; alert.informativeText=@"Enter a name for this profile."; NSTextField *field=[[NSTextField alloc] initWithFrame:NSMakeRect(0,0,260,24)]; field.stringValue=[sender.identifier stringByDeletingPathExtension]; alert.accessoryView=field; [alert addButtonWithTitle:@"Rename"]; [alert addButtonWithTitle:@"Cancel"]; if ([alert runModal]!=NSAlertFirstButtonReturn) return; NSString *name=[field.stringValue stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]; if (!name.length) return; NSString *safe=[[name componentsSeparatedByCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"/:"]] componentsJoinedByString:@"-"]; NSData *data=[self.editor.string dataUsingEncoding:NSUTF8StringEncoding]; id json=[NSJSONSerialization JSONObjectWithData:data options:NSJSONReadingMutableContainers error:nil]; if (![json isKindOfClass:NSDictionary.class]) { self.status.stringValue=@"Fix the profile JSON before renaming."; return; } json[@"Name"]=name; NSData *updated=[NSJSONSerialization dataWithJSONObject:json options:NSJSONWritingPrettyPrinted error:nil]; NSString *newFile=[safe stringByAppendingPathExtension:@"json"]; NSError *error=nil; if (![updated writeToURL:[[self profilesURL] URLByAppendingPathComponent:newFile] options:NSDataWritingAtomic error:&error]) { self.status.stringValue=error.localizedDescription; return; } if (![newFile isEqualToString:sender.identifier]) [[NSFileManager defaultManager] removeItemAtURL:[[self profilesURL] URLByAppendingPathComponent:sender.identifier] error:nil]; self.selectedProfile=newFile; [self refreshProfiles]; }
- (void)saveProfile:(id)sender {
    self.lastSaveSucceeded=NO;
    NSData *data=[self.editor.string dataUsingEncoding:NSUTF8StringEncoding]; NSError *error=nil; id obj=[NSJSONSerialization JSONObjectWithData:data options:NSJSONReadingMutableContainers error:&error];
    if (![obj isKindOfClass:NSDictionary.class] || ![obj[@"Animations"] isKindOfClass:NSArray.class] || ![obj[@"Animations"] count]) { self.status.stringValue=[NSString stringWithFormat:@"Invalid profile JSON: %@",error.localizedDescription?:@"Animations must be a nonempty array."]; return; }
    for (id item in obj[@"Animations"]) { if (![item isKindOfClass:NSDictionary.class]) { self.status.stringValue=@"Each animation step must be a JSON object."; return; } NSDictionary *a=item; NSNumber *brightness=a[@"Brightness"], *fade=a[@"Fade Duration"], *delay=a[@"Delay"]; if (![brightness isKindOfClass:NSNumber.class] || brightness.doubleValue<0 || brightness.doubleValue>1 || ![fade isKindOfClass:NSNumber.class] || ![delay isKindOfClass:NSNumber.class] || fade.doubleValue<0 || delay.doubleValue<0) { self.status.stringValue=@"Each step needs Brightness (0–1), Fade Duration and Delay (milliseconds)."; return; } }
    NSString *name=[obj[@"Name"] isKindOfClass:NSString.class]?obj[@"Name"]:@"Profile"; NSString *targetProfile=self.selectedProfile; if (!targetProfile.length) { NSString *safe=[[name componentsSeparatedByCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"/:"]] componentsJoinedByString:@"-"]; if (!safe.length) safe=@"Profile"; targetProfile=[safe stringByAppendingPathExtension:@"json"]; } self.selectedProfile=targetProfile; if (![obj[@"Name"] isKindOfClass:NSString.class]) obj[@"Name"]=[targetProfile stringByDeletingPathExtension]; data=[NSJSONSerialization dataWithJSONObject:obj options:NSJSONWritingPrettyPrinted error:&error]; if (!data) { self.status.stringValue=error.localizedDescription; return; }
    if (![data writeToURL:[[self profilesURL] URLByAppendingPathComponent:self.selectedProfile] options:NSDataWritingAtomic error:&error]) { self.status.stringValue=[NSString stringWithFormat:@"Could not save inside app: %@",error.localizedDescription]; return; }
    self.lastSaveSucceeded=YES; self.status.stringValue=[NSString stringWithFormat:@"Saved %@ inside the app bundle.",self.selectedProfile]; [self refreshProfiles];
}
- (void)showConfigure:(id)sender { self.configureSelected=YES; self.tabChrome.activeTab=0; [self.tabChrome setNeedsDisplay:YES]; self.configureView.hidden=NO; self.statsView.hidden=YES; }
- (void)showStats:(id)sender { self.configureSelected=NO; self.tabChrome.activeTab=1; [self.tabChrome setNeedsDisplay:YES]; self.configureView.hidden=YES; self.statsView.hidden=NO; }
- (void)useCurrentProfile:(id)sender { [self saveProfile:nil]; if (!self.lastSaveSucceeded) return; NSString *profile=self.selectedProfile; NSError *error=nil; if (![profile writeToURL:[self activeProfileURL] atomically:YES encoding:NSUTF8StringEncoding error:&error]) { self.status.stringValue=[NSString stringWithFormat:@"Profile saved, but could not set it for animation: %@",error.localizedDescription]; return; } self.animationProfile=profile; self.status.stringValue=[NSString stringWithFormat:@"%@ will be used for animation.",profile]; }
- (void)openProfilesFolder:(id)sender { [[NSWorkspace sharedWorkspace] openURL:[self profilesURL]]; }
- (void)refreshFromDisk:(id)sender { NSString *previous=self.selectedProfile; NSString *editedText=self.editor.string ?: @""; BOOL hadUnsavedChanges=self.profileDirty; [self refreshProfiles]; if (hadUnsavedChanges) { self.selectedProfile=previous; self.loadingProfile=YES; self.editor.string=editedText; self.loadingProfile=NO; self.profileDirty=YES; [self updateProfileIndicators]; self.status.stringValue=@"Profile files refreshed. Your unsaved editor changes were kept."; } else { if (![self.profiles containsObject:self.animationProfile]) [self loadAnimationProfile]; self.status.stringValue=[NSString stringWithFormat:@"Refreshed %lu JSON profile%@ from disk.",(unsigned long)self.profiles.count,self.profiles.count==1?@"":@"s"]; } }
- (void)loadTrackedSeconds { NSString *value=[NSString stringWithContentsOfURL:[self statsURL] encoding:NSUTF8StringEncoding error:nil]; NSScanner *scanner=[NSScanner scannerWithString:value ?: @""]; double seconds=0; if ([scanner scanDouble:&seconds] && isfinite(seconds) && seconds>=0) self.trackedSeconds=seconds; }
- (NSTimeInterval)currentTrackedSeconds { NSTimeInterval total=self.trackedSeconds; if (self.running && self.startedAt) total+=[[NSDate date] timeIntervalSinceDate:self.startedAt]; return MAX(0,total); }
- (void)persistTrackedSeconds { NSString *value=[NSString stringWithFormat:@"%.3f\n",[self currentTrackedSeconds]]; [value writeToURL:[self statsURL] atomically:YES encoding:NSUTF8StringEncoding error:nil]; }
- (void)updateRuntimeDisplay { if (!self.runtimeLabel) return; NSUInteger seconds=(NSUInteger)floor([self currentTrackedSeconds]); NSUInteger hours=seconds/3600, minutes=(seconds/60)%60, remainder=seconds%60; self.runtimeLabel.stringValue=[NSString stringWithFormat:@"%02lu:%02lu:%02lu",(unsigned long)hours,(unsigned long)minutes,(unsigned long)remainder]; }
- (void)statsTimerFired:(NSTimer *)timer { [self updateRuntimeDisplay]; [self persistTrackedSeconds]; }
- (void)resetTrackedTime:(id)sender { self.trackedSeconds=0; if (self.running) self.startedAt=[NSDate date]; [self updateRuntimeDisplay]; [self persistTrackedSeconds]; }
- (void)hideConfigurator:(id)sender { [self.window orderOut:nil]; [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory]; }
- (void)showConfigurator:(id)sender { [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular]; if (self.appIcon) NSApp.applicationIconImage=self.appIcon; [NSApp unhide:nil]; dispatch_async(dispatch_get_main_queue(), ^{ [self.window makeKeyAndOrderFront:nil]; [NSApp activateIgnoringOtherApps:YES]; }); }
- (NSImage *)keyboardStatusImage {
    NSImage *image=[[NSImage alloc] initWithSize:NSMakeSize(18,18)]; [image lockFocus]; [[NSColor whiteColor] setStroke];
    NSBezierPath *rays=[NSBezierPath bezierPath]; rays.lineWidth=2.1; rays.lineCapStyle=NSLineCapStyleRound; [rays moveToPoint:NSMakePoint(4,12)]; [rays lineToPoint:NSMakePoint(4,16)]; [rays moveToPoint:NSMakePoint(9,13)]; [rays lineToPoint:NSMakePoint(9,17)]; [rays moveToPoint:NSMakePoint(14,12)]; [rays lineToPoint:NSMakePoint(16,15)]; [rays stroke];
    NSBezierPath *keyboard=[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(2,2,14,6) xRadius:1.5 yRadius:1.5]; keyboard.lineWidth=2; [keyboard stroke];
    NSBezierPath *keys=[NSBezierPath bezierPath]; keys.lineWidth=1.2; [keys moveToPoint:NSMakePoint(5,6)]; [keys lineToPoint:NSMakePoint(5,7)]; [keys moveToPoint:NSMakePoint(9,6)]; [keys lineToPoint:NSMakePoint(9,7)]; [keys moveToPoint:NSMakePoint(13,6)]; [keys lineToPoint:NSMakePoint(13,7)]; [keys stroke];
    [image unlockFocus]; image.template=YES; return image;
}
- (void)installStatusItem { self.statusItem=[NSStatusBar.systemStatusBar statusItemWithLength:NSVariableStatusItemLength]; self.statusItem.button.image=[self keyboardStatusImage]; self.statusItem.button.title=@""; self.statusItem.button.toolTip=@"KBPulse"; NSMenu *menu=[NSMenu new]; NSMenuItem *show=[[NSMenuItem alloc] initWithTitle:@"Show KBPulse" action:@selector(showConfigurator:) keyEquivalent:@""]; show.target=self; [menu addItem:show]; NSMenuItem *hide=[[NSMenuItem alloc] initWithTitle:@"Hide KBPulse" action:@selector(hideConfigurator:) keyEquivalent:@""]; hide.target=self; [menu addItem:hide]; [menu addItem:[NSMenuItem separatorItem]]; NSMenuItem *quit=[[NSMenuItem alloc] initWithTitle:@"Quit KBPulse" action:@selector(quitFromMenu:) keyEquivalent:@""]; quit.target=self; [menu addItem:quit]; self.statusItem.menu=menu; }
- (void)quitFromMenu:(id)sender { self.explicitQuit=YES; [NSApp terminate:nil]; }
- (NSApplicationTerminateReply)applicationShouldTerminate:(NSApplication *)sender { [self persistTrackedSeconds]; if (self.explicitQuit) return NSTerminateNow; [self hideConfigurator:nil]; return NSTerminateCancel; }
- (void)toggleRun:(id)sender { if (self.running) { self.trackedSeconds=[self currentTrackedSeconds]; self.running=NO; self.startedAt=nil; self.generation++; [self persistTrackedSeconds]; [self updateRuntimeDisplay]; self.runButton.title=@"start"; self.runButton.contentTintColor=self.green; self.status.stringValue=@"Animation stopped."; return; }
    if (![self.animationProfile length]) [self loadAnimationProfile]; if (![self.animationProfile length]) { self.status.stringValue=@"Choose a profile and press use this first."; return; } NSURL *url=[[self profilesURL] URLByAppendingPathComponent:self.animationProfile]; NSData *data=[NSData dataWithContentsOfURL:url]; NSError *error=nil; NSDictionary *profile=[NSJSONSerialization JSONObjectWithData:data options:0 error:&error]; NSArray *steps=profile[@"Animations"]; if (!steps.count) { self.status.stringValue=[NSString stringWithFormat:@"Could not load %@. Select a profile and press use this.",self.animationProfile]; return; }
    [KBPPulseManager configure]; self.running=YES; self.generation++; self.startedAt=[NSDate date]; self.runButton.title=@"stop"; self.runButton.contentTintColor=[NSColor systemRedColor]; self.status.stringValue=[NSString stringWithFormat:@"Animating with %@",profile[@"Name"]?:self.animationProfile]; [self updateRuntimeDisplay]; [self runSteps:steps index:0 generation:self.generation];
}
- (void)runSteps:(NSArray *)steps index:(NSUInteger)index generation:(NSUInteger)generation { if (!self.running || generation!=self.generation) return; NSDictionary *step=steps[index%steps.count]; double brightness=[step[@"Brightness"] doubleValue]; NSTimeInterval fade=[step[@"Fade Duration"] doubleValue]/1000.0, delay=[step[@"Delay"] doubleValue]/1000.0; [KBPAnimator setBrightness:brightness withDuration:[step[@"Fade Duration"] intValue]]; dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)((fade+delay)*NSEC_PER_SEC)),dispatch_get_main_queue(),^{ [self runSteps:steps index:index+1 generation:generation]; }); }
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)sender { [self hideConfigurator:nil]; return NO; }
@end

int main(int argc, const char * argv[]) { @autoreleasepool { NSApplication *app=[NSApplication sharedApplication]; KBPulseApp *delegate=[KBPulseApp new]; app.delegate=delegate; app.activationPolicy=NSApplicationActivationPolicyAccessory; [app run]; } return 0; }
