#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>
#import "AxsSliderCell.h"

NS_ASSUME_NONNULL_BEGIN

@interface AxsRootListController : PSListController <AxsSliderCellHandler> {
    NSMutableDictionary * _pending;
    PSSpecifier * _colorSpecifier;
    __weak UIColorPickerViewController * _colorPicker;
    unsigned long long _colorSaveToken;
    id _preferenceObserver;
    NSDictionary * _displayedValues;
}

@property (strong, nonatomic) NSMutableDictionary * pending;
@property (strong, nonatomic, nullable) PSSpecifier * colorSpecifier;
@property (weak, nonatomic, nullable) UIColorPickerViewController * colorPicker;
@property (nonatomic) unsigned long long colorSaveToken;
@property (strong, nonatomic) id preferenceObserver;
@property (copy, nonatomic) NSDictionary * displayedValues;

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
- (BOOL)axs_saveFontData:(NSData *)data filename:(NSString *)filename replace:(BOOL)replace;
- (void)documentPicker:(id)arg1 didPickDocumentsAtURLs:(id)arg2;
- (UIBarButtonItem *)btn:(NSString *)title act:(SEL)action to:(id)target;
- (void)openURL:(id)arg1 fallback:(id)arg2;
- (void)openSileoRepo:(id)arg1;
- (void)openTelegramChannel:(id)arg1;
- (void)openQQGroup:(id)arg1;

@end

NS_ASSUME_NONNULL_END
