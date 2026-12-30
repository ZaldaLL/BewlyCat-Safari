#import <AppKit/AppKit.h>
#import <WebKit/WebKit.h>
#import <Network/Network.h>

// No Safari, tab, page, or persistent website data store. Load the extension only.
static void logMessage(NSString *msg) { fprintf(stderr, "%s\n", msg.UTF8String); }
#define Report(...) logMessage([NSString stringWithFormat:__VA_ARGS__])
static void check(BOOL ok, NSString *label) {
    if (!ok) { Report(@"FAIL %@", label); exit(1); }
    Report(@"OK   %@", label);
}
static void checkErrors(NSArray<NSError *> *errors, NSString *label) {
    for (NSError *error in errors) Report(@"%@: %@", label, error);
    check(!errors.count, [label stringByAppendingString:@" errors = 0"]);
}

@interface BootListener : NSObject <WKScriptMessageHandler>
@property(nonatomic, copy) NSString *state;
@property(nonatomic, assign) BOOL rulesEnabled;
@property(nonatomic, assign) BOOL regexChecked;
@end
@implementation BootListener
- (void)userContentController:(WKUserContentController *)userContentController didReceiveScriptMessage:(WKScriptMessage *)message {
    if ([message.body isKindOfClass:[NSDictionary class]]) {
        NSDictionary *data = message.body;
        if (data[@"state"]) {
            self.state = data[@"state"];
            Report(@"BewlyCat v%@ boot: %@, setup failures: %@", data[@"version"], self.state, data[@"failures"]);
        }
        if (data[@"enabled"]) {
            Report(@"Enabled: %@, session: %@", data[@"enabled"], data[@"session"]);
            NSSet *ids = [NSSet setWithArray:data[@"session"]];
            self.rulesEnabled = [data[@"enabled"] containsObject:@"ruleset_1"] &&
                [[NSSet setWithArray:@[@1002,@1003,@1004,@1006]] isSubsetOfSet:ids];
        }
        if (data[@"rule"]) check([data[@"supported"] boolValue], [NSString stringWithFormat:@"rule %@ supported",data[@"rule"]]);
        if (data[@"done"]) self.regexChecked = YES;
        if (data[@"probeError"]) { Report(@"FAIL probe %@", data[@"probeError"]); exit(1); }
    }
}
@end

static void test(WKWebExtension *ext, NSError *error) {
    if (!ext) { Report(@"Cannot read extension: %@", error); exit(1); }
    Report(@"%@ v%@ manifest %.0f",ext.displayName,ext.version,ext.manifestVersion);
    check(ext.manifestVersion == 3, @"Manifest V3");
    check(ext.hasBackgroundContent && !ext.hasPersistentBackgroundContent, @"nonpersistent background");
    check(ext.hasInjectedContent, @"content scripts");
    check(ext.hasOptionsPage, @"options page registration");
    check(ext.hasContentModificationRules, @"declarativeNetRequest rules");
    check([ext iconForSize:CGSizeMake(128,128)] != nil, @"extension icon");
    check([ext actionIconForSize:CGSizeMake(32,32)] != nil, @"action icon");
    Report(@"permissions: %@", [ext.requestedPermissions.allObjects componentsJoinedByString:@", "]);
    checkErrors(ext.errors, @"parse");

    WKWebsiteDataStore *store = [WKWebsiteDataStore nonPersistentDataStore];
    // Fail closed if the extension tries to fetch Bilibili APIs at startup.
    nw_proxy_config_t proxy = nw_proxy_config_create_http_connect(nw_endpoint_create_host("127.0.0.1","1"), nil);
    nw_proxy_config_set_failover_allowed(proxy, false);
    store.proxyConfigurations = @[proxy];
    WKWebViewConfiguration *view = [WKWebViewConfiguration new];
    view.websiteDataStore = store;
    BootListener *listener = [BootListener new];
    [view.userContentController addScriptMessageHandler:listener name:@"bootObserver"];
    // Read only this in-memory BewlyCat instance's own boot status (if WebKit permits).
    NSString *probe = @"(() => {"
        "    const report = obj => webkit.messageHandlers.bootObserver.postMessage(obj);"
        "    (async () => {"
        "        for(let i=0; i<25; i++) {"
        "            await new Promise(r => setTimeout(r, 75));"
        "            const s = (await browser.storage.session.get('backgroundBootState')).backgroundBootState;"
        "            if (s?.state !== 'ready' && s?.state !== 'failed') continue;"
        "            report({ state:s.state, version:s.version, failures:s.failedSetups || [] });"
        "            const dnr = browser.declarativeNetRequest;"
        "            const rules = await (await fetch(browser.runtime.getURL('assets/rules.json'))).json();"
        "            await new Promise(r => setTimeout(r, 250));"
        "            const session = await dnr.getSessionRules();"
        "            const enabled = await dnr.getEnabledRulesets();"
        "            report({ enabled, session: session.map(rule => rule.id) });"
        "            for (const rule of [...rules,...session]) {"
        "                const regex = rule.condition.regexFilter;"
        "                if (!regex) continue;"
        "                const status = await dnr.isRegexSupported({ regex });"
        "                report({ rule: rule.id, regex, supported:status.isSupported });"
        "            }"
        "            report({ done:true });"
        "            return;"
        "        }"
        "    })().catch(e => report({ probeError:String(e) }));"
        "})();";
    [view.userContentController addUserScript:[[WKUserScript alloc] initWithSource:probe injectionTime:WKUserScriptInjectionTimeAtDocumentStart forMainFrameOnly:YES]];
    WKWebExtensionControllerConfiguration *config = [WKWebExtensionControllerConfiguration nonPersistentConfiguration];
    config.webViewConfiguration = view;
    config.defaultWebsiteDataStore = store;
    check(!config.persistent && !store.persistent, @"isolated ephemeral WebKit");
    WKWebExtensionController *ctl = [[WKWebExtensionController alloc] initWithConfiguration:config];
    WKWebExtensionContext *context = [WKWebExtensionContext contextForExtension:ext];
    for (WKWebExtensionPermission p in ext.requestedPermissions)
        [context setPermissionStatus:WKWebExtensionContextPermissionStatusGrantedExplicitly forPermission:p];
    for (WKWebExtensionMatchPattern *p in ext.requestedPermissionMatchPatterns)
        [context setPermissionStatus:WKWebExtensionContextPermissionStatusGrantedExplicitly forMatchPattern:p];
    NSError *err = nil;
    if (![ctl loadExtensionContext:context error:&err]) { Report(@"Load failed: %@", err);exit(1); }
    check(context.loaded, @"context loaded");
    for (NSString *host in @[@"www.bilibili.com", @"space.bilibili.com", @"www.hdslb.com", @"example.invalid"]) {
        NSURL *url = [NSURL URLWithString:[NSString stringWithFormat:@"https://%@/",host]];
        BOOL expected = ![host isEqual:@"example.invalid"];
        BOOL eligible = [context hasInjectedContentForURL:url];
        check(eligible == expected, [NSString stringWithFormat:@"static match %@ = %@", host, @(eligible)]);
    }
    [context loadBackgroundContentWithCompletionHandler:^(NSError *loadErr) {
        if (loadErr) { Report(@"Background failed: %@",loadErr);exit(1); }
        Report(@"OK   background content loaded");
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,2*NSEC_PER_SEC), dispatch_get_main_queue(), ^{
            checkErrors(ext.errors, @"extension");
            NSMutableArray<NSError *> *unexpected = [NSMutableArray array];
            for (NSError *e in context.errors) {
                if ([e.localizedDescription hasPrefix:@"[WBI] Failed to initialize WBI keys:"]) {
                    Report(@"SKIP WBI startup fetch blocked by offline test proxy: %@", e.localizedDescription);
                } else [unexpected addObject:e];
            }
            checkErrors(unexpected, @"unexpected context");
            check([listener.state isEqual:@"ready"], @"BewlyCat backgroundBootState ready");
            check(listener.rulesEnabled, @"static + APP session rules active");
            check(listener.regexChecked, @"all declared regular expressions checked");
            NSError *unloadErr = nil;
            if (![ctl unloadExtensionContext:context error:&unloadErr]) {
                Report(@"Cannot unload: %@",unloadErr);exit(1);
            }
            Report(@"OK   unloaded");
            exit(0);
        });
    }];
}

int main(int argc, const char **argv) {
    @autoreleasepool {
        if (argc!=2) { fprintf(stderr,"Usage: %s <extension directory | .zip | .appex>\n",argv[0]);return 2; }
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyProhibited];
        NSURL *target = [[NSURL fileURLWithPath:[NSString stringWithUTF8String:argv[1]]] URLByStandardizingPath];
        if ([target.pathExtension isEqual:@"appex"]) {
            NSBundle *bundle = [NSBundle bundleWithURL:target];
            check(bundle != nil, @"app extension bundle");
            [WKWebExtension extensionWithAppExtensionBundle:bundle completionHandler:^(WKWebExtension *ext, NSError *e){test(ext,e);}];
        } else {
            [WKWebExtension extensionWithResourceBaseURL:target completionHandler:^(WKWebExtension *ext, NSError *e){test(ext,e);}];
        }
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,30*NSEC_PER_SEC), dispatch_get_main_queue(), ^{Report(@"FAIL timeout");exit(3);});
        [NSApp run];
    }
}
