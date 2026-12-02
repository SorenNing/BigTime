#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>

NS_ASSUME_NONNULL_BEGIN

@interface AxsRootListController : PSListController {
    NSMutableDictionary * _pending;
    PSSpecifier * _colorSpecifier;
    UIColorPickerViewController * _colorPicker;
    unsigned long long _colorSaveToken;
    id _preferenceObserver;
    NSDictionary * _displayedValues;
}

@property (strong, nonatomic) NSMutableDictionary * pending;
@property (strong, nonatomic) PSSpecifier * colorSpecifier;
@property (weak, nonatomic) UIColorPickerViewController * colorPicker;
@property (nonatomic) unsigned long long colorSaveToken;
@property (strong, nonatomic) id preferenceObserver;
@property (copy, nonatomic) NSDictionary * displayedValues;
@property (readonly) unsigned long long hash;
@property (readonly) Class superclass;
@property (copy, readonly) NSString * description;
@property (copy, readonly) NSString * debugDescription;

- (void)viewDidLoad;
- (void)viewWillAppear:(BOOL)arg1;
- (void)dealloc;
- (id)axs_valueForKey:(id)arg1;
- (BOOL)axs_showItem:(id)arg1;
- (id)specifiers;
- (void)axs_refreshControls;
- (void)axs_updateCell:(id)arg1 specifier:(id)arg2;
- (id)readPreferenceValue:(id)arg1;
- (void)setPreferenceValue:(id)arg1 specifier:(id)arg2;
- (void)tableView:(id)arg1 willDisplayCell:(id)arg2 forRowAtIndexPath:(id)arg3;
- (void)axs_editSlider:(id)arg1;
- (void)axs_reset;
- (void)tableView:(id)arg1 didSelectRowAtIndexPath:(id)arg2;
- (void)axs_saveColor:(id)arg1;
- (void)colorPickerViewController:(id)arg1 didSelectColor:(id)arg2 continuously:(BOOL)arg3;
- (void)colorPickerViewControllerDidSelectColor:(id)arg1;
- (void)axs_finishColorPicker:(id)arg1;
- (void)colorPickerViewControllerDidFinish:(id)arg1;
- (void)presentationControllerDidDismiss:(id)arg1;
- (void)axs_fontMessage:(id)arg1;
- (void)axs_activateFont:(id)arg1;
- (void)axs_chooseFont:(id)arg1;
- (void)axs_importFont:(id)arg1;
- (void)axs_saveFontData:(id)arg1 filename:(id)arg2 replace:(BOOL)arg3;
- (void)documentPicker:(id)arg1 didPickDocumentsAtURLs:(id)arg2;
- (void)btn:(id)arg1 act:(SEL)arg2 to:(id)arg3;
- (void)openURL:(id)arg1 fallback:(id)arg2;
- (void)openSileoRepo:(id)arg1;
- (void)openTelegramChannel:(id)arg1;
- (void)openQQGroup:(id)arg1;
- (id)pending;
- (void)setPending:(id)arg1;
- (id)colorSpecifier;
- (void)setColorSpecifier:(id)arg1;
- (id)colorPicker;
- (void)setColorPicker:(id)arg1;
- (unsigned long long)colorSaveToken;
- (void)setColorSaveToken:(unsigned long long)arg1;
- (id)preferenceObserver;
- (void)setPreferenceObserver:(id)arg1;
- (id)displayedValues;
- (void)setDisplayedValues:(id)arg1;
- (void).cxx_destruct;

@end

NS_ASSUME_NONNULL_END
