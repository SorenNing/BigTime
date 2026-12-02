TWEAK_NAME = AxsBigTimeBackboardd
AxsBigTimeBackboardd_FILES = Backboardd.xm AxsBackboarddBridge.mm
AxsBigTimeBackboardd_CFLAGS = -fobjc-arc -I../Headers -I../Sources
AxsBigTimeBackboardd_CCFLAGS = -std=c++17
AxsBigTimeBackboardd_FRAMEWORKS = Foundation UIKit QuartzCore CoreGraphics Metal MetalKit
AxsBigTimeBackboardd_PRIVATE_FRAMEWORKS = BackBoardServices
AxsBigTimeBackboardd_LIBRARIES = substrate
AxsBigTimeBackboardd_LDFLAGS = -undefined dynamic_lookup

include $(THEOS)/makefiles/common.mk
include $(THEOS_MAKE_PATH)/tweak.mk
