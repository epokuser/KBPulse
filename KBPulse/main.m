#import <Foundation/Foundation.h>
#import <Cocoa/Cocoa.h>
#import "KBPPulseManager.h"
#import "KBPAnimator.h"
#import "KBPProfile.h"

int main(int argc, const char * argv[]) {
    @autoreleasepool {

        printf("KBPulse\n");

        [KBPPulseManager configure];

        printf("Animating keyboard, Press Ctrl-C or close terminal to stop.\n");

        
        
        //[KBPProfile createYawnJSON];
        //this thing replacing the file alway
        
        NSArray<NSURL *> *urls = [[NSFileManager defaultManager]
                                  URLsForDirectory:NSDocumentDirectory
                                  inDomains:NSUserDomainMask];

        if (urls.count == 0) {
            NSLog(@"ERROR: Could not locate the Documents directory.");
            return 1;
        }

        NSURL *documentsURL = urls.firstObject;

        NSString *configFile = [KBPPulseManager configurationFile];
        NSURL *profileURL = [documentsURL URLByAppendingPathComponent:configFile];

        NSLog(@"Documents: %@", documentsURL.path);
        NSLog(@"Profile: %@", profileURL.path);

        if (![[NSFileManager defaultManager] fileExistsAtPath:profileURL.path]) {
            NSLog(@"ERROR: Profile file does not exist.");
            return 1;
        }

        KBPProfile *myProfile = [[KBPProfile alloc] initWithFileURL:profileURL];

        if (!myProfile) {
            NSLog(@"ERROR: Failed to load profile.");
            return 1;
        }

        [NSTimer scheduledTimerWithTimeInterval:[myProfile totalDuration].doubleValue
                                        repeats:YES
                                          block:^(NSTimer * _Nonnull timer) {

            for (KBPAnimation *animation in myProfile.animations) {

                [KBPAnimator setBrightness:animation.brightness.floatValue
                              withDuration:animation.fadeDuration.intValue];

                [NSThread sleepForTimeInterval:
                    animation.totalDuration.doubleValue / 1000.0];
            }

        }];
    }

    [[NSRunLoop currentRunLoop] run];

    return 0;
}
