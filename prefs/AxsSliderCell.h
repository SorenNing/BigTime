#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <Preferences/PSListController.h>
#import <Preferences/PSTableCell.h>
#import <Preferences/PSSpecifier.h>

/// Row handler contract used by AxsRootListController.
@protocol AxsSliderCellHandler <NSObject>
- (id)readPreferenceValue:(PSSpecifier *)specifier;
- (void)setPreferenceValue:(id)value specifier:(PSSpecifier *)specifier;
- (void)axs_editSlider:(id)cell;
@end

NS_ASSUME_NONNULL_BEGIN

@interface AxsSliderCell : PSTableCell {
    id <AxsSliderCellHandler> _handler;
    UISlider * _slider;
    UIButton * _valueButton;
}

@property (strong, nonatomic) UISlider * slider;
@property (strong, nonatomic) UIButton * valueButton;
@property (weak, nonatomic) id <AxsSliderCellHandler> handler;

- (id)initWithStyle:(long long)arg1 reuseIdentifier:(id)arg2 specifier:(id)arg3;
- (void)refreshCellContentsWithSpecifier:(id)arg1;
- (void)layoutSubviews;
- (void)axs_reloadState;
- (void)axs_moved:(id)arg1;
- (void)axs_committed:(id)arg1;
- (void)axs_edit;
- (id)handler;
- (void)setHandler:(id)arg1;
- (id)slider;
- (void)setSlider:(id)arg1;
- (id)valueButton;
- (void)setValueButton:(id)arg1;
- (void).cxx_destruct;

@end

NS_ASSUME_NONNULL_END
