#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <Preferences/PSListController.h>
#import <Preferences/PSTableCell.h>
#import <Preferences/PSSpecifier.h>

NS_ASSUME_NONNULL_BEGIN

/// Row handler contract used by AxsRootListController.
@protocol AxsSliderCellHandler <NSObject>
- (id)readPreferenceValue:(PSSpecifier *)specifier;
- (void)setPreferenceValue:(id)value specifier:(PSSpecifier *)specifier;
- (void)axs_editSlider:(id)cell;
@end

@interface AxsSliderCell : PSTableCell {
    __weak id <AxsSliderCellHandler> _handler;
    UISlider * _slider;
    UIButton * _valueButton;
}

@property (strong, nonatomic) UISlider * slider;
@property (strong, nonatomic) UIButton * valueButton;
@property (weak, nonatomic) id <AxsSliderCellHandler> handler;

- (nullable instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(nullable NSString *)reuseIdentifier specifier:(PSSpecifier *)specifier;
- (void)refreshCellContentsWithSpecifier:(id)arg1;
- (void)layoutSubviews;
- (void)axs_reloadState;
- (void)axs_moved:(id)arg1;
- (void)axs_committed:(id)arg1;
- (void)axs_edit;

@end

NS_ASSUME_NONNULL_END
