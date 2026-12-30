#import <Foundation/Foundation.h>
#import <JavaScriptCore/JavaScriptCore.h>

// Parse, without executing, all manifest-declared classic scripts using Apple's JavaScriptCore.
int main(int argc, const char **argv) {
    @autoreleasepool {
        if (argc != 2) {fprintf(stderr, "Usage: %s <extension resource directory>\n", argv[0]); return 2;}
        NSURL *root = [NSURL fileURLWithPath:[NSString stringWithUTF8String:argv[1]] isDirectory:YES];
        NSData *data = [NSData dataWithContentsOfURL:[root URLByAppendingPathComponent:@"manifest.json"]];
        if (!data) return 2;
        NSDictionary *manifest = [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
        NSMutableOrderedSet *files = [NSMutableOrderedSet orderedSetWithArray:manifest[@"background"][@"scripts"]];
        for (NSDictionary *item in manifest[@"content_scripts"]) [files addObjectsFromArray:item[@"js"]];
        if (!files.count) return 2;
        JSGlobalContextRef ctx = JSGlobalContextCreate(NULL);
        for (NSString *path in files) {
            NSURL *url = [root URLByAppendingPathComponent:path];
            NSError *error = nil;
            NSString *source = [NSString stringWithContentsOfURL:url encoding:NSUTF8StringEncoding error:&error];
            if (!source.length) {NSLog(@"Cannot read %@ (%@)",path,error); return 1;}
            if ([manifest[@"background"][@"scripts"] containsObject:path] && ![source canBeConvertedToEncoding:NSASCIIStringEncoding]) {
                NSLog(@"FAIL %@ is not strictly ASCII", path); return 1;
            }
            JSStringRef script = JSStringCreateWithCFString((__bridge CFStringRef)source);
            JSStringRef name = JSStringCreateWithCFString((__bridge CFStringRef)path);
            JSValueRef errorJS = NULL;
            BOOL valid = JSCheckScriptSyntax(ctx,script,name,1,&errorJS);
            if (!valid) {
                JSStringRef message = JSValueToStringCopy(ctx,errorJS,NULL);
                NSLog(@"FAIL %@ (%@)",path,CFBridgingRelease(JSStringCopyCFString(kCFAllocatorDefault,message)));
                JSStringRelease(message);
                return 1;
            }
            JSStringRelease(script);
            JSStringRelease(name);
            fprintf(stderr,"OK   JavaScriptCore syntax %s\n",path.UTF8String);
        }
        JSGlobalContextRelease(ctx);
    }
    return 0;
}
