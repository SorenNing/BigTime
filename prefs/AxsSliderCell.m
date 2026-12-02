//
//  AxsSliderCell.m
//  BigTime
//

#import "AxsSliderCell.h"

@implementation AxsSliderCell

/// -[AxsSliderCell initWithStyle:reuseIdentifier:specifier:] @ 0xd068
- (instancetype)initWithStyle:(UITableViewCellStyle)style
              reuseIdentifier:(NSString *)reuseIdentifier
                    specifier:(PSSpecifier *)specifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier specifier:specifier];
    if (!self) {
        return nil;
    }

    UISlider *slider = [UISlider new];
    [slider addTarget:self
               action:@selector(axs_moved:)
     forControlEvents:UIControlEventValueChanged];
    [slider addTarget:self
               action:@selector(axs_committed:)
     forControlEvents:UIControlEventTouchUpInside |
                      UIControlEventTouchUpOutside |
                      UIControlEventTouchCancel];
    [[self contentView] addSubview:slider];
    _slider = slider;

    UIButton *valueButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [valueButton.titleLabel setFont:[UIFont monospacedDigitSystemFontOfSize:13
                                                                   weight:UIFontWeightRegular]];
    [valueButton.titleLabel setAdjustsFontSizeToFitWidth:YES];
    [valueButton.titleLabel setMinimumScaleFactor:0.6];
    [valueButton setContentHorizontalAlignment:UIControlContentHorizontalAlignmentRight];
    [valueButton addTarget:self
                    action:@selector(axs_edit)
          forControlEvents:UIControlEventTouchUpInside];
    [[self contentView] addSubview:valueButton];
    _valueButton = valueButton;

    [self setSelectionStyle:UITableViewCellSelectionStyleNone];
    [self axs_reloadState];
    return self;
}

/// -[AxsSliderCell refreshCellContentsWithSpecifier:] @ 0xd274
- (void)refreshCellContentsWithSpecifier:(PSSpecifier *)specifier {
    [super refreshCellContentsWithSpecifier:specifier];
    [self axs_reloadState];
}

/// -[AxsSliderCell layoutSubviews] @ 0xd2c0
- (void)layoutSubviews {
    [super layoutSubviews];

    CGRect bounds = [[self contentView] bounds];
    CGFloat width = bounds.size.width;
    CGFloat height = bounds.size.height;
    CGFloat pad = 15.0;

    UILabel *label = [self textLabel];
    [label setFrame:CGRectMake(pad, 4.0, width - 90.0, 20.0)];
    [label setFont:[UIFont systemFontOfSize:13.0]];
    [label setNumberOfLines:2];
    [label setAdjustsFontSizeToFitWidth:YES];
    [label setMinimumScaleFactor:0.6];

    [_valueButton setFrame:CGRectMake(width - 82.0, 0.0, 72.0, 24.0)];
    [_slider setFrame:CGRectMake(pad, height - 26.0, width - pad * 2.0, 24.0)];
}

/// -[AxsSliderCell axs_reloadState] @ 0xd53c
/// Pulls min/max/current values from the specifier and syncs the widgets.
- (void)axs_reloadState {
    PSSpecifier *specifier = [self specifier];
    [[self textLabel] setText:[specifier name]];

    id minValue = [specifier propertyForKey:@"axSliderMin"];
    id maxValue = [specifier propertyForKey:@"axSliderMax"];
    [_slider setMinimumValue:[minValue floatValue]];
    [_slider setMaximumValue:[maxValue floatValue]];

    id<AxsSliderCellHandler> handler = [self handler];
    id current = [handler readPreferenceValue:specifier];
    if (current) {
        [_slider setValue:[current floatValue]];
    }
    [self axs_updateValueLabel];
}

/// Shared label formatting used by reload / drag.
- (void)axs_updateValueLabel {
    PSSpecifier *specifier = [self specifier];
    NSInteger decimals = [[specifier propertyForKey:@"decimals"] integerValue];
    NSString *text = [NSString stringWithFormat:@"%.*f",
                      (int)decimals, [_slider value]];
    [_valueButton setTitle:text forState:UIControlStateNormal];
    [_valueButton setAccessibilityValue:text];
}

/// -[AxsSliderCell axs_moved:] @ 0xd894
- (void)axs_moved:(UISlider *)sender {
    [self axs_updateValueLabel];
}

/// -[AxsSliderCell axs_committed:] @ 0xd9c8
/// Quantises to the configured number of decimals before persisting.
- (void)axs_committed:(UISlider *)sender {
    PSSpecifier *specifier = [self specifier];
    NSInteger decimals = [[specifier propertyForKey:@"decimals"] integerValue];
    double factor = pow(10.0, (double)decimals);
    double raw = (double)[sender value];
    double rounded = round(raw * factor) / factor;

    id<AxsSliderCellHandler> handler = [self handler];
    [handler setPreferenceValue:@(rounded) specifier:specifier];
    [self axs_reloadState];
}

/// -[AxsSliderCell axs_edit] @ 0xdb00
- (void)axs_edit {
    [[self handler] axs_editSlider:self];
}

/// -[AxsSliderCell .cxx_destruct] @ 0xdbdc
- (void).cxx_destruct {
    _handler = nil;
    _slider = nil;
    _valueButton = nil;
}

@end
