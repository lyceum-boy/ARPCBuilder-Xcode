#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <CoreHaptics/CoreHaptics.h>

// Native implementation for iPhone. No external Unity or third-party packages.
// UIKit and Core Haptics work is marshalled onto the iOS main queue.
static UIImpactFeedbackGenerator *sImpact = nil;
static CHHapticEngine *sHapticEngine = nil;
static id<CHHapticAdvancedPatternPlayer> sContinuousPlayer = nil;
static BOOL sEngineRunning = NO;

static BOOL ARPCEnsureHapticEngine(void)
{
    if (@available(iOS 13.0, *))
    {
        if (![CHHapticEngine capabilitiesForHardware].supportsHaptics)
            return NO;

        if (sHapticEngine == nil)
        {
            NSError *error = nil;
            sHapticEngine = [[CHHapticEngine alloc] initAndReturnError:&error];
            if (sHapticEngine == nil) return NO;

            sHapticEngine.playsHapticsOnly = YES;
            sHapticEngine.autoShutdownEnabled = YES; // save power when idle

            sHapticEngine.stoppedHandler = ^(CHHapticEngineStoppedReason reason) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    sEngineRunning = NO;
                    sContinuousPlayer = nil;
                });
            };
            sHapticEngine.resetHandler = ^{
                dispatch_async(dispatch_get_main_queue(), ^{
                    sEngineRunning = NO;
                    sContinuousPlayer = nil;
                });
            };
        }

        if (!sEngineRunning)
        {
            NSError *error = nil;
            sEngineRunning = [sHapticEngine startAndReturnError:&error];
        }
        return sEngineRunning;
    }
    return NO;
}

static void ARPCFeedback_ClickHapticOnMain(void)
{
    if (@available(iOS 13.0, *))
    {
        if (sImpact == nil)
            sImpact = [[UIImpactFeedbackGenerator alloc]
                       initWithStyle:UIImpactFeedbackStyleSoft];
    }
    else if (sImpact == nil)
    {
        sImpact = [[UIImpactFeedbackGenerator alloc]
                   initWithStyle:UIImpactFeedbackStyleLight];
    }
    [sImpact impactOccurred];
    [sImpact prepare];
}

extern "C" void ARPCFeedback_ClickHaptic(void)
{
    if ([NSThread isMainThread]) ARPCFeedback_ClickHapticOnMain();
    else dispatch_async(dispatch_get_main_queue(), ^{ ARPCFeedback_ClickHapticOnMain(); });
}

static void ARPCFeedback_StartContinuousHapticOnMain(void)
{
    if (!ARPCEnsureHapticEngine()) return;
    if (sContinuousPlayer != nil) return; // already playing

    if (@available(iOS 13.0, *))
    {
        NSArray<CHHapticEventParameter *> *parameters = @[
            [[CHHapticEventParameter alloc]
             initWithParameterID:CHHapticEventParameterIDHapticIntensity value:0.14f],
            [[CHHapticEventParameter alloc]
             initWithParameterID:CHHapticEventParameterIDHapticSharpness value:0.20f]
        ];
        CHHapticEvent *event = [[CHHapticEvent alloc]
            initWithEventType:CHHapticEventTypeHapticContinuous
            parameters:parameters relativeTime:0.0 duration:1.0];
        NSError *error = nil;
        CHHapticPattern *pattern = [[CHHapticPattern alloc]
            initWithEvents:@[event] parameters:@[] error:&error];
        if (pattern == nil) return;
        id<CHHapticAdvancedPatternPlayer> player =
            [sHapticEngine createAdvancedPlayerWithPattern:pattern error:&error];
        if (player == nil) return;

        player.loopEnabled = YES;
        player.loopEnd = 1.0;
        if ([player startAtTime:0.0 error:&error])
            sContinuousPlayer = player;
    }
}

static void ARPCFeedback_StopContinuousHapticOnMain(void)
{
    if (@available(iOS 13.0, *))
    {
        if (sContinuousPlayer != nil)
        {
            NSError *error = nil;
            [sContinuousPlayer stopAtTime:0.0 error:&error];
            sContinuousPlayer = nil;
        }
    }
}

extern "C" void ARPCFeedback_StartContinuousHaptic(void)
{
    if ([NSThread isMainThread]) ARPCFeedback_StartContinuousHapticOnMain();
    else dispatch_async(dispatch_get_main_queue(), ^{ ARPCFeedback_StartContinuousHapticOnMain(); });
}

extern "C" void ARPCFeedback_StopContinuousHaptic(void)
{
    if ([NSThread isMainThread]) ARPCFeedback_StopContinuousHapticOnMain();
    else dispatch_async(dispatch_get_main_queue(), ^{ ARPCFeedback_StopContinuousHapticOnMain(); });
}
