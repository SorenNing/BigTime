//
//  AxsRootListController.m
//  BigTime
//

#import "AxsRootListController.h"
#import "AxsSliderCell.h"
#import "AxsConfig.h"
#import "AxsSupport.h"
#import <objc/message.h>
#import <Preferences/PSSpecifier.h>
#import <Preferences/PSTableCell.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

@interface AxsRootListController () <UIDocumentPickerDelegate, UIColorPickerViewControllerDelegate>
@end

@implementation AxsRootListController

#pragma mark - Lifecycle

/// -[AxsRootListController viewDidLoad] @ 0x8000
- (void)viewDidLoad {
    [super viewDidLoad];
    [self setTitle:@"BigTime"];

    self.pending = [NSMutableDictionary dictionary];

    UIBarButtonItem *reset = [[UIBarButtonItem alloc] initWithTitle:@"重置"
                                                              style:UIBarButtonItemStylePlain
                                                             target:self
                                                             action:@selector(axs_reset)];
    [[self navigationItem] setRightBarButtonItem:reset];

    [[AxsConfig shared] registerDefaults];

    __weak typeof(self) weakSelf = self;
    id observer = [[NSNotificationCenter defaultCenter]
        addObserverForName:@"com.axs.bigtime.InProcessReload"
                    object:nil
                     queue:[NSOperationQueue mainQueue]
                usingBlock:^(NSNotification *note) {
                    [weakSelf axs_refreshControls];
                }];
    self.preferenceObserver = observer;
}

/// -[AxsRootListController viewWillAppear:] @ 0x84fc
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self axs_reloadDisplayedValues];
}

/// -[AxsRootListController dealloc] @ 0x8614
- (void)dealloc {
    if (self.preferenceObserver) {
        [[NSNotificationCenter defaultCenter] removeObserver:self.preferenceObserver];
    }
}

#pragma mark - Value plumbing

/// -[AxsRootListController axs_valueForKey:] @ 0x86c0
/// Pending (not yet written) values win over the stored preference.
- (id)axs_valueForKey:(NSString *)key {
    id pending = [self.pending objectForKey:key];
    if (pending) {
        return pending;
    }
    return [self readPreferenceValueForKey:key];
}

/// Reads from the tweak's own domain.
- (id)readPreferenceValueForKey:(NSString *)key {
    NSDictionary *defaults = AxsDefaultValues();
    id fallback = defaults[key];
    CFStringRef domain = CFSTR("com.axs.bigtime");
    CFPropertyListRef value = CFPreferencesCopyAppValue((__bridge CFStringRef)key, domain);
    if (value) {
        id result = (__bridge_transfer id)value;
        return result;
    }
    return fallback;
}

/// Writes into the tweak's own domain and pokes the running tweak.
- (void)writePreferenceValue:(id)value forKey:(NSString *)key {
    CFPreferencesSetAppValue((__bridge CFStringRef)key,
                             (__bridge CFPropertyListRef)value,
                             CFSTR("com.axs.bigtime"));
    CFPreferencesAppSynchronize(CFSTR("com.axs.bigtime"));
    CFNotificationCenterPostNotification(
        CFNotificationCenterGetDarwinNotifyCenter(),
        CFSTR("com.axs.bigtime/Reload"), NULL, NULL, true);
}

/// -[AxsRootListController axs_showItem:] @ 0x87c8
/// Outline sub-options stay hidden until the parent switch is on.
- (BOOL)axs_showItem:(PSSpecifier *)specifier {
    NSString *key = [specifier propertyForKey:@"key"];
    if ([key hasPrefix:@"BigTime.Clock.Gradient.Outline."]) {
        id parent = [self axs_valueForKey:@"BigTime.Clock.Gradient.Outline"];
        return [parent boolValue];
    }
    NSString *variablePrefix = @"BigTime.Clock.VariableFont.";
    if ([key hasPrefix:variablePrefix]) {
        id parent = [self axs_valueForKey:@"BigTime.Clock.VariableFont.Enabled"];
        return [parent boolValue];
    }
    return YES;
}

/// Reloads the cached snapshot the specifiers were built from.
- (void)axs_reloadDisplayedValues {
    NSMutableDictionary *values = [NSMutableDictionary dictionary];
    for (NSDictionary *entry in AxsDefaultEntries()) {
        NSString *key = entry[@"key"];
        values[key] = [self readPreferenceValueForKey:key] ?: entry[@"default"];
    }
    self.displayedValues = values;
    [self axs_refreshControls];
}

#pragma mark - Specifiers

/// -[AxsRootListController specifiers] @ 0x8a70
- (NSArray *)specifiers {
    // Use KVC for the framework cache; directly referencing the private ivar
    // would introduce an unavailable OBJC_IVAR symbol at link time.
    NSArray *specifiers = [self valueForKey:@"_specifiers"];
    if (!specifiers) {
        specifiers = [self axs_buildSpecifiers];
        [self setValue:specifiers forKey:@"_specifiers"];
    }
    return specifiers;
}

- (PSSpecifier *)axs_switchForKey:(NSString *)key title:(NSString *)title {
    PSSpecifier *spec = [PSSpecifier preferenceSpecifierNamed:title
                                                       target:self
                                                          set:@selector(setPreferenceValue:specifier:)
                                                          get:@selector(readPreferenceValue:)
                                                       detail:nil
                                                         cell:PSSwitchCell
                                                         edit:nil];
    [spec setProperty:key forKey:@"key"];
    [spec setProperty:key forKey:@"id"];
    [spec setProperty:@YES forKey:@"defaults"];
    [spec setProperty:@"com.axs.bigtime" forKey:@"defaults"];
    [spec setProperty:@"com.axs.bigtime/Reload" forKey:@"PostNotification"];
    return spec;
}

- (PSSpecifier *)axs_sliderForKey:(NSString *)key
                            title:(NSString *)title
                              min:(CGFloat)min
                              max:(CGFloat)max
                         decimals:(NSInteger)decimals {
    PSSpecifier *spec = [PSSpecifier preferenceSpecifierNamed:title
                                                       target:self
                                                          set:@selector(setPreferenceValue:specifier:)
                                                          get:@selector(readPreferenceValue:)
                                                       detail:nil
                                                         cell:PSSliderCell
                                                         edit:nil];
    [spec setProperty:key forKey:@"key"];
    [spec setProperty:key forKey:@"id"];
    [spec setProperty:@(min) forKey:@"axSliderMin"];
    [spec setProperty:@(max) forKey:@"axSliderMax"];
    [spec setProperty:@(decimals) forKey:@"decimals"];
    [spec setProperty:NSStringFromClass([AxsSliderCell class]) forKey:@"cellClass"];
    [spec setProperty:@"com.axs.bigtime" forKey:@"defaults"];
    [spec setProperty:@"com.axs.bigtime/Reload" forKey:@"PostNotification"];
    return spec;
}

- (NSArray *)axs_buildSpecifiers {
    NSMutableArray *specs = [NSMutableArray array];

    // ---- 基础
    [specs addObject:[PSSpecifier groupSpecifierWithName:@"基础"]];
    [specs addObject:[self axs_switchForKey:@"BigTime.Enabled" title:@"启用插件"]];
    [specs addObject:[self axs_switchForKey:@"BigTime.Clock.Enabled" title:@"启用锁屏时钟"]];
    [specs addObject:[self axs_switchForKey:@"BigTime.Clock.HideStockTime" title:@"隐藏系统时间"]];
    [specs addObject:[self axs_sliderForKey:@"BigTime.Clock.FPS" title:@"帧率上限" min:10 max:120 decimals:0]];
    [specs addObject:[self axs_sliderForKey:@"BigTime.Clock.VerticalOffset" title:@"垂直偏移" min:-120 max:120 decimals:1]];
    [specs addObject:[self axs_sliderForKey:@"BigTime.Clock.DateVerticalOffset" title:@"日期垂直偏移" min:-60 max:60 decimals:1]];

    // ---- 玻璃
    [specs addObject:[PSSpecifier groupSpecifierWithName:@"玻璃"]];
    [specs addObject:[self axs_sliderForKey:@"BigTime.Clock.BezelWidth" title:@"玻璃边缘宽度" min:0 max:50 decimals:1]];
    [specs addObject:[self axs_sliderForKey:@"BigTime.Clock.Blur" title:@"模糊强度" min:0 max:50 decimals:1]];
    [specs addObject:[self axs_sliderForKey:@"BigTime.Clock.GlassThickness" title:@"玻璃厚度" min:0 max:200 decimals:1]];
    [specs addObject:[self axs_sliderForKey:@"BigTime.Clock.RefractiveIndex" title:@"折射率" min:1 max:5 decimals:2]];
    [specs addObject:[self axs_sliderForKey:@"BigTime.Clock.RefractionScale" title:@"折射缩放" min:0 max:5 decimals:2]];

    // ---- 染色
    [specs addObject:[PSSpecifier groupSpecifierWithName:@"染色"]];
    [specs addObject:[self axs_sliderForKey:@"BigTime.Clock.LightTintAlpha" title:@"浅色染色强度" min:0 max:1 decimals:2]];
    [specs addObject:[self axs_sliderForKey:@"BigTime.Clock.DarkTintAlpha" title:@"深色染色强度" min:0 max:1 decimals:2]];
    PSSpecifier *mode = [self axs_switchForKey:@"BigTime.Clock.TintOverrideMode" title:@"深浅模式覆盖"];
    [mode setProperty:@[@"跟随系统", @"浅色", @"深色"] forKey:@"values"];
    [mode setProperty:@[@"system", @"light", @"dark"] forKey:@"titles"];
    mode.cellType = PSSegmentCell;
    [specs addObject:mode];

    // ---- 字体
    [specs addObject:[PSSpecifier groupSpecifierWithName:@"字体"]];
    [specs addObject:[self axs_switchForKey:@"BigTime.Clock.VariableFont.Enabled" title:@"启用可变字体"]];
    [specs addObject:[self axs_sliderForKey:@"BigTime.Clock.VariableFont.Weight" title:@"粗细" min:0 max:1 decimals:2]];
    [specs addObject:[self axs_sliderForKey:@"BigTime.Clock.VariableFont.SizeScale" title:@"大小" min:1 max:4 decimals:2]];
    [specs addObject:[self axs_sliderForKey:@"BigTime.Clock.VariableFont.Width" title:@"宽度" min:100 max:200 decimals:0]];
    [specs addObject:[self axs_sliderForKey:@"BigTime.Clock.VariableFont.Height" title:@"高度" min:100 max:240 decimals:0]];
    [specs addObject:[self axs_sliderForKey:@"BigTime.Clock.VariableFont.Softness" title:@"柔和度" min:0 max:30 decimals:1]];

    // ---- 传统字体
    [specs addObject:[PSSpecifier groupSpecifierWithName:@"字体（传统）"]];
    [specs addObject:[self axs_sliderForKey:@"BigTime.Clock.LegacyFontWeight" title:@"字重" min:0 max:1 decimals:2]];
    [specs addObject:[self axs_sliderForKey:@"BigTime.Clock.LegacySizeBoost" title:@"字号增益" min:0 max:1 decimals:2]];
    [specs addObject:[self axs_sliderForKey:@"BigTime.Clock.LegacyEmbolden" title:@"加粗" min:0 max:1 decimals:2]];

    // ---- 渐变
    [specs addObject:[PSSpecifier groupSpecifierWithName:@"渐变"]];
    [specs addObject:[self axs_switchForKey:@"BigTime.Clock.Gradient.Enabled" title:@"启用渐变"]];
    [specs addObject:[self axs_switchForKey:@"BigTime.Clock.Gradient.DateEnabled" title:@"日期使用渐变"]];
    [specs addObject:[self axs_switchForKey:@"BigTime.Clock.Gradient.Random" title:@"随机配色"]];
    [specs addObject:[self axs_switchForKey:@"BigTime.Clock.Gradient.Outline" title:@"文字描边"]];
    [specs addObject:[self axs_sliderForKey:@"BigTime.Clock.Gradient.Outline.InnerWidth" title:@"内描边宽度" min:0 max:6 decimals:2]];
    [specs addObject:[self axs_sliderForKey:@"BigTime.Clock.Gradient.Outline.OuterWidth" title:@"外描边宽度" min:0 max:6 decimals:2]];

    // ---- 字体素材
    [specs addObject:[PSSpecifier groupSpecifierWithName:@"字体素材"]];
    PSSpecifier *choose = [PSSpecifier preferenceSpecifierNamed:@"选择字体素材"
                                                         target:self
                                                            set:nil
                                                            get:nil
                                                         detail:nil
                                                           cell:PSButtonCell
                                                           edit:nil];
    [choose setButtonAction:@selector(axs_chooseFont:)];
    [specs addObject:choose];

    PSSpecifier *import = [PSSpecifier preferenceSpecifierNamed:@"导入字体文件"
                                                         target:self
                                                            set:nil
                                                            get:nil
                                                         detail:nil
                                                           cell:PSButtonCell
                                                           edit:nil];
    [import setButtonAction:@selector(axs_importFont:)];
    [specs addObject:import];

    // ---- 关于
    [specs addObject:[PSSpecifier groupSpecifierWithName:@"关于"]];
    PSSpecifier *repo = [PSSpecifier preferenceSpecifierNamed:@"作者源"
                                                       target:self
                                                          set:nil
                                                          get:nil
                                                       detail:nil
                                                         cell:PSButtonCell
                                                         edit:nil];
    [repo setButtonAction:@selector(openSileoRepo:)];
    [specs addObject:repo];

    PSSpecifier *tg = [PSSpecifier preferenceSpecifierNamed:@"Telegram 频道"
                                                     target:self
                                                        set:nil
                                                        get:nil
                                                     detail:nil
                                                       cell:PSButtonCell
                                                       edit:nil];
    [tg setButtonAction:@selector(openTelegramChannel:)];
    [specs addObject:tg];

    return specs;
}

#pragma mark - PSListController overrides

/// -[AxsRootListController readPreferenceValue:] @ 0x8cxx
- (id)readPreferenceValue:(PSSpecifier *)specifier {
    NSString *key = [specifier propertyForKey:@"key"];
    return [self axs_valueForKey:key];
}

/// -[AxsRootListController setPreferenceValue:specifier:] @ 0x8dxx
- (void)setPreferenceValue:(id)value specifier:(PSSpecifier *)specifier {
    NSString *key = [specifier propertyForKey:@"key"];
    if (!key) {
        return;
    }
    [self.pending setObject:value forKey:key];
    [self writePreferenceValue:value forKey:key];

    NSMutableDictionary *values = [self.displayedValues mutableCopy] ?: [NSMutableDictionary dictionary];
    values[key] = value;
    self.displayedValues = values;

    [self axs_refreshControls];
}

/// -[AxsRootListController tableView:willDisplayCell:forRowAtIndexPath:] @ 0x8fxx
- (void)tableView:(UITableView *)tableView
    willDisplayCell:(UITableViewCell *)cell
  forRowAtIndexPath:(NSIndexPath *)indexPath {
    PSSpecifier *specifier = [self specifierAtIndexPath:indexPath];
    [self axs_updateCell:cell specifier:specifier];
}

/// -[AxsRootListController axs_updateCell:specifier:] @ 0x92xx
- (void)axs_updateCell:(UITableViewCell *)cell specifier:(PSSpecifier *)specifier {
    if (![cell isKindOfClass:[AxsSliderCell class]]) {
        return;
    }
    [(AxsSliderCell *)cell axs_reloadState];
}

/// -[AxsRootListController axs_refreshControls] @ 0x9434
/// Rebuilds specifier visibility and pushed values without a full reload.
- (void)axs_refreshControls {
    for (PSSpecifier *specifier in [self specifiers]) {
        NSString *key = [specifier propertyForKey:@"key"];
        if (!key) continue;
        id value = [self axs_valueForKey:key];
        if (value) {
            [specifier setProperty:value forKey:@"value"];
        }
    }
    [self reloadSpecifiers];
}

#pragma mark - Actions

/// -[AxsRootListController axs_reset] @ 0x9axx
- (void)axs_reset {
    NSDictionary *defaults = AxsDefaultValues();
    for (NSString *key in defaults) {
        [self writePreferenceValue:defaults[key] forKey:key];
    }
    [self.pending removeAllObjects];
    [self axs_reloadDisplayedValues];
}

/// -[AxsRootListController tableView:didSelectRowAtIndexPath:] @ 0x9cxx
- (void)tableView:(UITableView *)tableView
    didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    PSSpecifier *specifier = [self specifierAtIndexPath:indexPath];
    if (specifier.cellType == PSButtonCell) {
        SEL action = [specifier buttonAction];
        if (action && [self respondsToSelector:action]) {
            ((void (*)(id, SEL, PSSpecifier *))objc_msgSend)(self, action, specifier);
        }
        [tableView deselectRowAtIndexPath:indexPath animated:YES];
        return;
    }
    [super tableView:tableView didSelectRowAtIndexPath:indexPath];
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
}

/// -[AxsRootListController axs_editSlider:] @ 0xa734
/// Presents an alert for precise numeric entry.
- (void)axs_editSlider:(AxsSliderCell *)cell {
    PSSpecifier *specifier = [cell specifier];
    NSString *title = [specifier name];
    NSInteger decimals = [[specifier propertyForKey:@"decimals"] integerValue];

    UIAlertController *alert =
        [UIAlertController alertControllerWithTitle:title
                                            message:nil
                                     preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.keyboardType = UIKeyboardTypeDecimalPad;
        field.text = [NSString stringWithFormat:@"%.*f", (int)decimals, [[cell slider] value]];
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消"
                                              style:UIAlertActionStyleCancel
                                            handler:nil]];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"确定"
                                              style:UIAlertActionStyleDefault
                                            handler:^(UIAlertAction *action) {
        double value = [alert.textFields.firstObject.text doubleValue];
        [[cell slider] setValue:value animated:YES];
        [cell axs_committed:[cell slider]];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

/// -[AxsRootListController axs_saveColor:] @ 0xa9xx
- (void)axs_saveColor:(UIColor *)color {
    PSSpecifier *specifier = self.colorSpecifier;
    if (!specifier || !color) {
        return;
    }
    CGFloat r = 0, g = 0, b = 0, a = 1;
    [color getRed:&r green:&g blue:&b alpha:&a];
    NSString *hex = [NSString stringWithFormat:@"#%02X%02X%02X%02X",
                     (int)(r * 255), (int)(g * 255), (int)(b * 255), (int)(a * 255)];
    NSString *key = [specifier propertyForKey:@"key"];
    [self setPreferenceValue:hex specifier:specifier];
}

#pragma mark - Colour picker

- (void)colorPickerViewController:(UIColorPickerViewController *)picker
                    didSelectColor:(UIColor *)color
                      continuously:(BOOL)continuously {
    [self axs_saveColor:color];
}

- (void)colorPickerViewControllerDidSelectColor:(UIColorPickerViewController *)picker {
    [self axs_saveColor:picker.selectedColor];
}

- (void)axs_finishColorPicker:(UIColorPickerViewController *)picker {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)colorPickerViewControllerDidFinish:(UIColorPickerViewController *)picker {
    [self axs_finishColorPicker:picker];
}

- (void)presentationControllerDidDismiss:(UIPresentationController *)controller {
    self.colorPicker = nil;
    self.colorSpecifier = nil;
}

#pragma mark - Fonts

/// -[AxsRootListController axs_fontMessage:] @ 0xbcxx
- (void)axs_fontMessage:(NSString *)message {
    UIAlertController *alert =
        [UIAlertController alertControllerWithTitle:@"字体素材"
                                            message:message
                                     preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"好"
                                              style:UIAlertActionStyleDefault
                                            handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

/// -[AxsRootListController axs_activateFont:] @ 0xbexx
/// Fonts live in /var/mobile/Axs/字体素材.
- (void)axs_activateFont:(NSString *)filename {
    NSString *directory = @"/var/mobile/Axs/字体素材";
    NSString *path = [directory stringByAppendingPathComponent:filename];
    if (![[NSFileManager defaultManager] fileExistsAtPath:path]) {
        [self axs_fontMessage:@"字体文件不存在"];
        return;
    }
    [self writePreferenceValue:filename forKey:@"BigTime.Clock.FontFile"];
    [self axs_fontMessage:[NSString stringWithFormat:@"已启用 %@", filename]];
}

/// -[AxsRootListController axs_chooseFont:] @ 0xbc38
- (void)axs_chooseFont:(PSSpecifier *)specifier {
    NSString *directory = @"/var/mobile/Axs/字体素材";
    NSArray *files = [[NSFileManager defaultManager] contentsOfDirectoryAtPath:directory error:nil];
    NSMutableArray *fonts = [NSMutableArray array];
    for (NSString *file in files) {
        NSString *lower = [file lowercaseString];
        if ([lower hasSuffix:@".ttf"] || [lower hasSuffix:@".otf"]) {
            [fonts addObject:file];
        }
    }
    if (fonts.count == 0) {
        [self axs_fontMessage:@"没有找到字体文件，先导入一个吧"];
        return;
    }
    UIAlertController *alert =
        [UIAlertController alertControllerWithTitle:@"选择字体"
                                            message:nil
                                     preferredStyle:UIAlertControllerStyleActionSheet];
    for (NSString *font in fonts) {
        [alert addAction:[UIAlertAction actionWithTitle:font
                                                  style:UIAlertActionStyleDefault
                                                handler:^(UIAlertAction *action) {
            [self axs_activateFont:font];
        }]];
    }
    [alert addAction:[UIAlertAction actionWithTitle:@"取消"
                                              style:UIAlertActionStyleCancel
                                            handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

/// -[AxsRootListController axs_importFont:] @ 0xbexx
- (void)axs_importFont:(PSSpecifier *)specifier {
    UIDocumentPickerViewController *picker =
        [[UIDocumentPickerViewController alloc]
            initForOpeningContentTypes:@[UTTypeFont,
                                         [UTType typeWithIdentifier:@"public.truetype-font"],
                                         [UTType typeWithIdentifier:@"public.opentype-font"]]
                                asCopy:YES];
    [picker setDelegate:self];
    [self presentViewController:picker animated:YES completion:nil];
}

/// -[AxsRootListController axs_saveFontData:filename:replace:] @ 0xc2a0
- (BOOL)axs_saveFontData:(NSData *)data
                filename:(NSString *)filename
                 replace:(BOOL)replace {
    NSString *directory = @"/var/mobile/Axs/字体素材";
    [[NSFileManager defaultManager] createDirectoryAtPath:directory
                              withIntermediateDirectories:YES
                                               attributes:nil
                                                    error:nil];
    NSString *path = [directory stringByAppendingPathComponent:filename];
    if ([[NSFileManager defaultManager] fileExistsAtPath:path] && !replace) {
        return NO;
    }
    return [data writeToFile:path atomically:YES];
}

/// -[AxsRootListController documentPicker:didPickDocumentsAtURLs:] @ 0xc6xx
- (void)documentPicker:(UIDocumentPickerViewController *)controller
    didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    NSURL *url = urls.firstObject;
    if (!url) {
        return;
    }
    BOOL access = [url startAccessingSecurityScopedResource];
    NSData *data = [NSData dataWithContentsOfURL:url];
    if (access) {
        [url stopAccessingSecurityScopedResource];
    }
    if (!data) {
        [self axs_fontMessage:@"读取文件失败"];
        return;
    }
    NSString *filename = [url lastPathComponent];
    BOOL ok = [self axs_saveFontData:data filename:filename replace:YES];
    [self axs_fontMessage:ok ? [NSString stringWithFormat:@"已导入 %@", filename]
                             : @"导入失败"];
}

#pragma mark - About / links

/// -[AxsRootListController btn:act:to:] @ 0xc8xx
- (UIBarButtonItem *)btn:(NSString *)title act:(SEL)action to:(id)target {
    return [[UIBarButtonItem alloc] initWithTitle:title
                                            style:UIBarButtonItemStylePlain
                                           target:target
                                           action:action];
}

/// -[AxsRootListController openURL:fallback:] @ 0xcaxx
- (void)openURL:(NSURL *)url fallback:(NSURL *)fallback {
    UIApplication *app = [UIApplication sharedApplication];
    if ([app canOpenURL:url]) {
        [app openURL:url options:@{} completionHandler:nil];
    } else if (fallback) {
        [app openURL:fallback options:@{} completionHandler:nil];
    }
}

/// -[AxsRootListController openSileoRepo:] @ 0xccxx
- (void)openSileoRepo:(PSSpecifier *)specifier {
    [self openURL:[NSURL URLWithString:@"sileo://source/https://axs66.github.io/pro"]
         fallback:[NSURL URLWithString:@"https://axs66.github.io/pro"]];
}

/// -[AxsRootListController openTelegramChannel:] @ 0xcdxx
- (void)openTelegramChannel:(PSSpecifier *)specifier {
    [self openURL:[NSURL URLWithString:@"https://t.me/wxfx8"]
         fallback:[NSURL URLWithString:@"https://t.me/wxfx8"]];
}

/// -[AxsRootListController openQQGroup:] @ 0xcexx
- (void)openQQGroup:(PSSpecifier *)specifier {
    [self openURL:[NSURL URLWithString:@"mqqapi://card/show_pslcard?src_type=internal&card_type=group"]
         fallback:[NSURL URLWithString:@"https://t.me/wxfx8"]];
}

@end
