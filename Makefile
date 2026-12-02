TARGET := iphone:clang:latest:15.0
ARCHS = arm64 arm64e
INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = BigTime

BigTime_FILES = Tweak.xm $(wildcard Sources/*.m)
BigTime_CFLAGS = -fobjc-arc -IHeaders -ISources -Wno-unused-function
BigTime_FRAMEWORKS = UIKit Foundation QuartzCore CoreText CoreGraphics
BigTime_PRIVATE_FRAMEWORKS = BackBoardServices SpringBoardUI
BigTime_LIBRARIES = substrate
BigTime_LDFLAGS = -undefined dynamic_lookup

include $(THEOS_MAKE_PATH)/tweak.mk

SUBPROJECTS += prefs backboardd
include $(THEOS_MAKE_PATH)/aggregate.mk

