#import <Foundation/Foundation.h>

// BewlyCat uses only WebExtension APIs. It does not need native messaging.
@interface SafariWebExtensionHandler : NSObject <NSExtensionRequestHandling>
@end
@implementation SafariWebExtensionHandler
- (void)beginRequestWithExtensionContext:(NSExtensionContext *)context {
    [context completeRequestReturningItems:@[] completionHandler:nil];
}
@end
