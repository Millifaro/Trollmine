TARGET := iphone:clang:16.5:16.0
ARCHS := arm64e
INSTALL_TARGET_PROCESSES := Trollmine

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME := Trollmine

Trollmine_FILES := \
	Sources/ObjC/main.m \
	Sources/ObjC/TMAppDelegate.m \
	Sources/ObjC/TMEngine.m \
	Sources/ObjC/TMMainViewController.m \
	Sources/KRW/ed25519_bridge.c \
	Sources/KRW/ed25519/fe.c \
	Sources/KRW/ed25519/ge.c \
	Sources/KRW/ed25519/sc.c \
	Sources/KRW/ed25519/sha512.c \
	Sources/KRW/ed25519/verify.c \
	Sources/KRW/offsets_storage.m \
	Sources/KRW/offsets_profile.m \
	Sources/KRW/terminus_backend.m \
	Sources/KRW/libkrw.m \
	Sources/KRW/krw_bridge.m \
	Sources/KRW/utils.m \
	Sources/KRW/TrollmineKRWBackend.m \
	Sources/PostExploit/TrollminePostExploit.m \
	Sources/PostExploit/pe/vnode.m \
	Sources/PostExploit/pe/sbx.m \
	Sources/PostExploit/pe/vfs.m \
	Sources/PostExploit/pe/rc.m \
	Sources/PostExploit/TaskRop/exc.m \
	Sources/PostExploit/TaskRop/findcachedataoff.m \
	Sources/PostExploit/TaskRop/pac.m \
	Sources/PostExploit/TaskRop/thread.m \
	Sources/PostExploit/TaskRop/vm.m \
	Sources/PostExploit/TaskRop/RemoteCall.m

Trollmine_FRAMEWORKS := UIKit Foundation CoreFoundation Security IOKit
Trollmine_LIBRARIES := compression
Trollmine_CFLAGS := -fobjc-arc -ISources/Core -ISources/KRW -ISources/PostExploit -ISources/PostExploit/pe -ISources/PostExploit/TaskRop -Wno-deprecated-declarations -Wno-unused-function -Wno-unused-variable -Wno-unused-but-set-variable -Wno-format -Wno-error
Trollmine_RESOURCE_DIRS := TheosResources

include $(THEOS_MAKE_PATH)/application.mk
