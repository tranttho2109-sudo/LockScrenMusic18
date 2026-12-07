ARCHS = armv7
TARGET = iphone:clang:10.3:6.0

include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = LockMusic18Prefs
LockMusic18Prefs_FILES = LM18RootListController.m
LockMusic18Prefs_INSTALL_PATH = /Library/PreferenceBundles
LockMusic18Prefs_FRAMEWORKS = UIKit Foundation CoreGraphics QuartzCore
LockMusic18Prefs_PRIVATE_FRAMEWORKS = Preferences
LockMusic18Prefs_CFLAGS = -fobjc-arc -Wno-deprecated-declarations

include $(THEOS_MAKE_PATH)/bundle.mk
