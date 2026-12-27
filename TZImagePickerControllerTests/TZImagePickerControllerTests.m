//
//  TZImagePickerControllerTests.m
//  TZImagePickerControllerTests
//
//  Created by 谭真 on 15/12/24.
//  Copyright © 2015年 谭真. All rights reserved.
//

#import <XCTest/XCTest.h>
#import "../TZImagePickerController/Private/TZAssetCell+Private.h"
#import "../TZImagePickerController/Private/TZPhotoPreview+Private.h"
#import "../TZImagePickerController/TZImagePickerController/TZImagePickerController.h"
#import "../TZImagePickerController/TZImagePickerController/TZPhotoPickerController.h"
#import "../TZImagePickerController/TZImagePickerController/TZImageRequestOperation.h"
#import "../TZImagePickerController/TZImagePickerController/TZVideoCropController.h"

@interface TZImagePickerConfig (LanguageTests)
@property (nonatomic, strong) NSSet *supportedLanguages;
@end

@interface TZPhotoPickerController (PhotoRequestTests)
@property (nonatomic, strong) NSOperationQueue *operationQueue;
@property (nonatomic, assign) BOOL isFetchingMedia;
- (void)doneButtonClick;
- (void)finishSelectionWithAutomaticModel:(TZAssetModel *)model;
- (void)addPHAsset:(PHAsset *)asset;
- (void)pushPhotoPrevireViewController:(TZPhotoPreviewController *)preview;
@end

@interface TZPhotoPreviewController (PhotoRequestTests)
- (void)doneButtonClick;
- (void)select:(UIButton *)button;
@end

@interface TZTestPhotoKit : NSObject
@property (nonatomic, copy) void (^sendResult)(UIImage *, NSDictionary *);
@property (nonatomic, assign) BOOL requestedData;
@property (nonatomic, copy) PHAssetImageProgressHandler sendProgress;
@property (nonatomic, copy) void (^sendData)(NSData *, NSString *, UIImageOrientation, NSDictionary *);
@property (nonatomic, strong) NSMutableSet<NSNumber *> *cancelledIDs;
@end

@implementation TZTestPhotoKit
- (PHImageRequestID)requestImageForAsset:(PHAsset *)asset targetSize:(CGSize)size contentMode:(PHImageContentMode)mode options:(PHImageRequestOptions *)options resultHandler:(void (^)(UIImage *, NSDictionary *))handler {
    self.sendResult = handler;
    return 11;
}

- (PHImageRequestID)requestImageDataForAsset:(PHAsset *)asset options:(PHImageRequestOptions *)options resultHandler:(void (^)(NSData *, NSString *, UIImageOrientation, NSDictionary *))handler {
    self.requestedData = YES;
    if (self.cancelledIDs) {
        self.sendProgress = options.progressHandler;
        self.sendData = handler;
        return 22;
    }
    handler(nil, nil, UIImageOrientationUp, @{PHImageErrorKey: [NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorNotConnectedToInternet userInfo:nil]});
    return PHInvalidImageRequestID;
}
- (void)cancelImageRequest:(PHImageRequestID)requestID {
    [self.cancelledIDs addObject:@(requestID)];
}
@end

@interface TZPhotoRequestTestManager : TZImageManager
@property (nonatomic, assign) NSUInteger originalRequests;
@property (nonatomic, strong) TZTestPhotoKit *stub;
@end

@implementation TZPhotoRequestTestManager
- (PHImageRequestID)getOriginalPhotoDataWithAsset:(PHAsset *)asset progressHandler:(PHAssetImageProgressHandler)progress completion:(void (^)(NSData *, NSDictionary *, BOOL))completion {
    self.originalRequests++;
    return PHInvalidImageRequestID;
}
- (PHImageManager *)photoKitManager {
    return (id)self.stub;
}
@end

// Keep each cell's thumbnail request under test control without replacing the shared manager.
@interface TZThumbnailTestCell : TZAssetCell
@property (nonatomic, strong) TZTestPhotoKit *pending;
@end

@implementation TZThumbnailTestCell
- (TZImageManager *)imageManager {
    TZPhotoRequestTestManager *manager = [TZPhotoRequestTestManager new];
    self.pending = [TZTestPhotoKit new];
    manager.stub = self.pending;
    return manager;
}
- (void)finishThumbnail:(UIImage *)image {
    self.pending.sendResult(image, @{});
    self.pending = nil;
}
@end

@interface TZTestImageRequestOperation : TZImageRequestOperation
@property (nonatomic, strong) TZPhotoRequestTestManager *imageManager;
@end

@implementation TZTestImageRequestOperation
@end

@interface TZTestPhotoAsset : NSObject
@property (nonatomic, copy) NSString *localIdentifier;
@end

@implementation TZTestPhotoAsset
- (PHAssetMediaType)mediaType { return PHAssetMediaTypeImage; }
- (NSString *)filename { return @"photo.jpg"; }
- (NSUInteger)pixelWidth { return 800; }
- (NSUInteger)pixelHeight { return 600; }
- (instancetype)init {
    if ((self = [super init])) _localIdentifier = NSUUID.UUID.UUIDString;
    return self;
}
@end

@interface TZTestVideoAsset : TZTestPhotoAsset
@end
@implementation TZTestVideoAsset
- (PHAssetMediaType)mediaType { return PHAssetMediaTypeVideo; }
- (NSTimeInterval)duration { return 8; }
@end

@interface TZTestVideoManager : TZImageManager
@property (nonatomic, copy) void (^sendCover)(UIImage *, NSDictionary *, BOOL);
@property (nonatomic, copy) void (^sendPlayer)(AVPlayerItem *, NSDictionary *);
@end

@implementation TZTestVideoManager
- (PHImageRequestID)getPhotoWithAsset:(PHAsset *)asset completion:(void (^)(UIImage *, NSDictionary *, BOOL))completion {
    self.sendCover = completion;
    return PHInvalidImageRequestID;
}
- (void)getVideoWithAsset:(PHAsset *)asset completion:(void (^)(AVPlayerItem *, NSDictionary *))completion {
    self.sendPlayer = completion;
}
@end

@interface TZTestPlayerItem : AVPlayerItem
@property (nonatomic, assign) BOOL failed;
@end

@implementation TZTestPlayerItem
- (AVPlayerItemStatus)status {
    return self.failed ? AVPlayerItemStatusFailed : AVPlayerItemStatusUnknown;
}
- (void)simulateFailure {
    [self willChangeValueForKey:@"status"];
    self.failed = YES;
    [self didChangeValueForKey:@"status"];
}
@end

@interface TZTestVideoPlayer : TZVideoPlayerController
@property (nonatomic, strong) TZTestVideoManager *imageManager;
@property (nonatomic, copy) void (^sendFrame)(UIImage *);
@property (nonatomic, assign) NSUInteger frameRequests;
@property (nonatomic, assign) BOOL dismissed;
@end

@implementation TZTestVideoPlayer
- (void)dismissViewControllerAnimated:(BOOL)animated completion:(void (^)(void))completion {
    self.dismissed = YES;
}
- (void)generateCoverForItem:(AVPlayerItem *)item completion:(void (^)(UIImage *))completion {
    self.frameRequests++;
    self.sendFrame = completion;
}
@end

@interface TZTestVideoEditor : TZVideoCropController
@property (nonatomic, strong) TZTestVideoManager *imageManager;
@end
@implementation TZTestVideoEditor
@end

@interface TZVideoCoverTests : XCTestCase
@property (nonatomic, strong) TZImagePickerController *picker;
@property (nonatomic, strong) TZTestVideoPlayer *preview;
@property (nonatomic, strong) TZTestPlayerItem *item;
@property (nonatomic, strong) TZTestVideoManager *manager;
@end

@implementation TZVideoCoverTests
- (void)setUp {
    [super setUp];
    self.manager = [TZTestVideoManager new];
    self.item = [[TZTestPlayerItem alloc] initWithAsset:[AVMutableComposition composition]];
    self.preview = [TZTestVideoPlayer new];
    self.preview.imageManager = self.manager;
    self.preview.model = [TZAssetModel modelWithAsset:(id)[TZTestVideoAsset new] type:TZAssetModelMediaTypeVideo];
    self.picker = [[TZImagePickerController alloc] initWithRootViewController:self.preview];
    self.picker.allowEditVideo = YES;
    [self.preview loadViewIfNeeded];
}

- (void)waitForVideoCallbacks {
    XCTestExpectation *processed = [self expectationWithDescription:@"Video callbacks processed"];
    dispatch_async(dispatch_get_main_queue(), ^{ [processed fulfill]; });
    [self waitForExpectationsWithTimeout:2 handler:nil];
}

- (void)assertActionsEnabled:(BOOL)enabled {
    for (NSString *key in @[@"doneButton", @"editButton"]) {
        UIButton *button = [self.preview valueForKey:key];
        XCTAssertNotNil(button);
        XCTAssertEqual(button.enabled, enabled, @"%@", key);
    }
}

- (void)testFinalCoverBeforePlayerSkipsFrameExtraction {
    UIImage *final = [UIImage new];
    self.manager.sendCover([UIImage new], @{}, YES);
    self.manager.sendCover(final, @{}, NO);
    self.manager.sendPlayer(self.item, @{});
    [self waitForVideoCallbacks];
    [self assertActionsEnabled:YES];
    XCTAssertEqual([self.preview valueForKey:@"cover"], final);
    XCTAssertEqual(self.preview.frameRequests, 0u);
}

- (void)testPlayableVideoWaitsForFinalResultAndPrefersFrameOverThumbnail {
    self.manager.sendPlayer(self.item, @{});
    self.manager.sendCover([UIImage new], @{}, YES);
    [self waitForVideoCallbacks];
    [self assertActionsEnabled:NO];
    XCTAssertEqual(self.preview.frameRequests, 0u);
    self.manager.sendCover(nil, @{}, NO);
    self.manager.sendCover(nil, @{}, NO);
    [self waitForVideoCallbacks];
    [self assertActionsEnabled:NO];
    XCTAssertEqual(self.preview.frameRequests, 1u);
    UIImage *frame = [UIImage new];
    if (self.preview.sendFrame) self.preview.sendFrame(frame);
    [self assertActionsEnabled:YES];
    XCTAssertEqual([self.preview valueForKey:@"cover"], frame);
}

- (void)testCoverFailureBeforePlayerUsesThumbnailOnlyIfFrameFails {
    UIImage *thumbnail = [UIImage new];
    self.manager.sendCover(thumbnail, @{}, YES);
    self.manager.sendCover(nil, @{}, NO);
    [self waitForVideoCallbacks];
    XCTAssertEqual(self.preview.frameRequests, 0u);
    self.manager.sendPlayer(self.item, @{});
    [self waitForVideoCallbacks];
    XCTAssertEqual(self.preview.frameRequests, 1u);
    if (self.preview.sendFrame) self.preview.sendFrame(nil);
    [self assertActionsEnabled:YES];
    XCTAssertEqual([self.preview valueForKey:@"cover"], thumbnail);
}

- (void)testNoCoverSourceShowsErrorWithoutEnablingActions {
    self.manager.sendPlayer(self.item, @{});
    self.manager.sendCover(nil, @{}, NO);
    [self waitForVideoCallbacks];
    XCTAssertEqual(self.preview.frameRequests, 1u);
    if (self.preview.sendFrame) self.preview.sendFrame(nil);
    [self assertActionsEnabled:NO];
    XCTAssertNil([self.preview valueForKey:@"cover"]);
    XCTAssertNotNil([self.preview valueForKey:@"loadErrorLabel"]);
}

- (void)testMissingPlayerCannotFinishWithCoverAlone {
    self.manager.sendCover([UIImage new], @{}, NO);
    self.manager.sendPlayer(nil, @{});
    [self waitForVideoCallbacks];
    XCTAssertNil([self.preview valueForKey:@"doneButton"]);
    XCTAssertNotNil([self.preview valueForKey:@"loadErrorLabel"]);
    XCTAssertEqual(self.preview.frameRequests, 0u);
}

- (void)testLateFinalCoverWinsOverInFlightFrame {
    self.manager.sendPlayer(self.item, @{});
    self.manager.sendCover(nil, @{}, NO);
    UIImage *final = [UIImage new];
    self.manager.sendCover(final, @{}, NO);
    [self waitForVideoCallbacks];
    XCTAssertEqual(self.preview.frameRequests, 1u);
    if (self.preview.sendFrame) self.preview.sendFrame([UIImage new]);
    XCTAssertEqual([self.preview valueForKey:@"cover"], final);
    [self assertActionsEnabled:YES];
}

- (void)testLateFinalCoverRecoversAfterAllFallbacksFail {
    self.manager.sendCover(nil, @{}, NO);
    self.manager.sendPlayer(self.item, @{});
    [self waitForVideoCallbacks];
    if (self.preview.sendFrame) self.preview.sendFrame(nil);
    XCTAssertNotNil([self.preview valueForKey:@"loadErrorLabel"]);
    self.manager.sendCover(nil, @{}, NO);
    self.manager.sendCover([UIImage new], @{}, NO);
    [self waitForVideoCallbacks];
    XCTAssertEqual(self.preview.frameRequests, 1u);
    XCTAssertNil([self.preview valueForKey:@"loadErrorLabel"]);
    [self assertActionsEnabled:YES];
}

- (void)testPlayerFailureDisablesActionsEvenIfCoverArrivesLater {
    self.manager.sendPlayer(self.item, @{});
    self.manager.sendCover([UIImage new], @{}, NO);
    [self waitForVideoCallbacks];
    [self assertActionsEnabled:YES];
    [self.item simulateFailure];
    self.manager.sendCover([UIImage new], @{}, NO);
    [self waitForVideoCallbacks];
    [self assertActionsEnabled:NO];
    XCTAssertFalse([[self.preview valueForKey:@"playButton"] isEnabled]);
    XCTAssertNotNil([self.preview valueForKey:@"loadErrorLabel"]);
}

- (void)testLateThumbnailCanRecoverAfterFrameFailure {
    self.manager.sendPlayer(self.item, @{});
    self.manager.sendCover(nil, @{}, NO);
    [self waitForVideoCallbacks];
    XCTAssertNotNil(self.preview.sendFrame);
    if (self.preview.sendFrame) self.preview.sendFrame(nil);
    [self assertActionsEnabled:NO];
    UIImage *thumbnail = [UIImage new];
    self.manager.sendCover(thumbnail, @{}, YES);
    [self waitForVideoCallbacks];
    [self assertActionsEnabled:YES];
    XCTAssertEqual([self.preview valueForKey:@"cover"], thumbnail);
    XCTAssertNil([self.preview valueForKey:@"loadErrorLabel"]);
}

- (void)testEditorFailureSuppliesControlsToBothCustomizationHooks {
    TZTestVideoEditor *editor = [TZTestVideoEditor new];
    editor.model = self.preview.model;
    editor.imagePickerVc = self.picker;
    editor.imageManager = [TZTestVideoManager new];
    __block UIButton *configuredPlay;
    __block BOOL laidOut = NO;
    self.picker.videoEditViewPageUIConfigBlock = ^(UIButton *play, UILabel *duration, UIButton *cancel, UIButton *done) {
        XCTAssertNotNil(play);
        XCTAssertNotNil(duration);
        XCTAssertNotNil(cancel);
        XCTAssertNotNil(done);
        configuredPlay = play;
    };
    self.picker.videoEditViewPageDidLayoutSubviewsBlock = ^(UIButton *play, UILabel *duration, UIButton *cancel, UIButton *done) {
        XCTAssertNotNil(play);
        XCTAssertEqual(play, configuredPlay);
        XCTAssertNotNil(duration);
        XCTAssertTrue(cancel.enabled);
        XCTAssertNotNil(done);
        XCTAssertFalse(play.enabled);
        XCTAssertFalse(done.enabled);
        laidOut = YES;
    };
    [editor loadViewIfNeeded];
    [editor.view layoutIfNeeded];
    XCTAssertFalse(laidOut);
    editor.imageManager.sendPlayer(nil, @{});
    [self waitForVideoCallbacks];
    [editor.view layoutIfNeeded];
    XCTAssertNotNil(configuredPlay);
    XCTAssertTrue(laidOut);
}

- (void)testStandaloneFailureAllowsDismissalWithoutSelection {
    TZTestVideoPlayer *standalone = [TZTestVideoPlayer new];
    standalone.imageManager = [TZTestVideoManager new];
    standalone.model = self.preview.model;
    [standalone loadViewIfNeeded];
    standalone.imageManager.sendPlayer(nil, @{});
    [self waitForVideoCallbacks];
    XCTAssertNil([standalone valueForKey:@"doneButton"]);
    UIButton *close = [standalone valueForKey:@"closeButton"];
    [close sendActionsForControlEvents:UIControlEventTouchUpInside];
    XCTAssertTrue(standalone.dismissed);
}
@end

@interface TZTestPreviewView : TZPhotoPreviewView
@property (nonatomic, strong) TZPhotoRequestTestManager *imageManager;
@end
@implementation TZTestPreviewView
@end

@interface TZTestPreviewCollection : UICollectionView
@property (nonatomic, strong) TZPhotoPreviewCell *cell;
@property (nonatomic, assign) NSUInteger reloads;
@end
@implementation TZTestPreviewCollection
- (UICollectionViewCell *)cellForItemAtIndexPath:(NSIndexPath *)path { return self.cell; }
- (NSArray *)visibleCells { return self.cell ? @[self.cell] : @[]; }
- (void)reloadData { self.reloads++; }
@end

@interface TZPhotoRequestTestPicker : TZImagePickerController
@property (nonatomic, assign) BOOL showingHUD;
@property (nonatomic, assign) NSUInteger alerts;
@end

@implementation TZPhotoRequestTestPicker
- (void)showProgressHUD { self.showingHUD = YES; }
- (void)hideProgressHUD { self.showingHUD = NO; }
- (UIAlertController *)showAlertWithTitle:(NSString *)title {
    self.alerts++;
    return nil;
}
@end

@interface TZPhotoPickerController (ScrollTests)
@property (nonatomic, strong) TZCollectionView *collectionView;
- (void)applyModels:(NSArray<TZAssetModel *> *)models forAlbum:(TZAlbumModel *)album generation:(NSUInteger)generation;
- (void)scrollCollectionViewToBottom;
@end

@interface TZCameraRollTestManager : TZImageManager
@property (nonatomic, strong) TZAlbumModel *cameraRoll;
@end

@implementation TZCameraRollTestManager
- (TZAlbumModel *)tz_cameraRollAlbumWithFetchAssets:(BOOL)needFetchAssets {
    return self.cameraRoll;
}
@end

@interface TZFetchTestController : TZPhotoPickerController
@property (nonatomic, copy) void (^onGridRefresh)(NSArray<TZAssetModel *> *models);
@end

@implementation TZFetchTestController
- (void)configCollectionView {
    self.onGridRefresh([self valueForKey:@"models"]);
}
@end

@interface TZScrollTestCollectionView : TZCollectionView
@property (nonatomic, assign) NSInteger displayedCount;
@property (nonatomic, strong) NSIndexPath *scrollTarget;
@end

@implementation TZScrollTestCollectionView
- (NSInteger)numberOfSections {
    return 1;
}

- (NSInteger)numberOfItemsInSection:(NSInteger)section {
    return self.displayedCount;
}

- (void)scrollToItemAtIndexPath:(NSIndexPath *)indexPath atScrollPosition:(UICollectionViewScrollPosition)position animated:(BOOL)animated {
    self.scrollTarget = indexPath;
}
@end

@interface TZImagePickerControllerTests : XCTestCase

@end

@implementation TZImagePickerControllerTests

- (void)setUp {
    [super setUp];
    // Put setup code here. This method is called before the invocation of each test method in the class.
}

- (void)tearDown {
    // Put teardown code here. This method is called after the invocation of each test method in the class.
    [super tearDown];
}

- (void)testMissingSupportedLanguageFallsBackToEnglish {
    // Simulate a supported language stripped from the app without changing the shipped bundle.
    TZImagePickerConfig *config = [TZImagePickerConfig new];
    config.supportedLanguages = [NSSet setWithObjects:@"zh-Hans", @"tz-missing", @"en", nil];
    config.preferredLanguage = @"zh-Hans-CN";
    XCTAssertEqualObjects(config.languageBundle.bundlePath.lastPathComponent, @"zh-Hans.lproj");

    config.preferredLanguage = @"tz-missing";
    XCTAssertEqualObjects(config.languageBundle.bundlePath.lastPathComponent, @"en.lproj");
    XCTAssertEqualObjects(config.preferredLanguage, @"tz-missing");
    config.preferredLanguage = @"zh-Hans";
    XCTAssertEqualObjects(config.languageBundle.bundlePath.lastPathComponent, @"zh-Hans.lproj");
}

- (void)testClearingPreferredLanguageRestoresSystemLanguageAfterCustomBundle {
    TZImagePickerConfig *config = [TZImagePickerConfig sharedInstance];
    NSString *previousLanguage = config.preferredLanguage;
    NSBundle *previousBundle = config.languageBundle;
    [self addTeardownBlock:^{
        config.preferredLanguage = previousLanguage;
        config.languageBundle = previousBundle;
    }];

    config.preferredLanguage = NSLocale.preferredLanguages.firstObject;
    NSString *systemPath = config.languageBundle.bundlePath;
    XCTAssertNotNil(systemPath);
    NSBundle *custom = [NSBundle bundleWithPath:[[NSBundle tz_imagePickerBundle] pathForResource:@"zh-Hans" ofType:@"lproj"]];
    config.preferredLanguage = @"en";
    config.languageBundle = custom;
    XCTAssertEqualObjects([NSBundle tz_localizedStringForKey:@"Cancel"], @"取消");
    config.preferredLanguage = nil;
    XCTAssertEqualObjects(config.languageBundle.bundlePath, systemPath);
    config.preferredLanguage = @"";
    XCTAssertEqualObjects(config.languageBundle.bundlePath, systemPath);
}

- (void)testMissingLanguageBundlePreservesDefaultAndFormatKey {
    TZImagePickerConfig *config = [TZImagePickerConfig sharedInstance];
    NSBundle *previous = config.languageBundle;
    [self addTeardownBlock:^{ config.languageBundle = previous; }];
    config.languageBundle = nil;
    XCTAssertEqualObjects([NSBundle tz_localizedStringForKey:@"Cancel" value:@"Back"], @"Back");
    NSString *format = [NSBundle tz_localizedStringForKey:@"Select a maximum of %zd photos"];
    XCTAssertEqualObjects(format, @"Select a maximum of %zd photos");
    if (format) {
        XCTAssertEqualObjects(([NSString stringWithFormat:format, (NSInteger)3]), @"Select a maximum of 3 photos");
    }
}

- (void)testCameraRollCallbackDistinguishesMissingAndEmptyAlbums {
    TZCameraRollTestManager *manager = [TZCameraRollTestManager new];
    [manager getCameraRollAlbumWithFetchAssets:YES completion:^(TZAlbumModel *album) {
        XCTFail(@"A missing camera roll must not trigger the public success callback");
    }];

    manager.cameraRoll = [TZAlbumModel new];
    manager.cameraRoll.models = @[];
    __block NSUInteger callbacks = 0;
    [manager getCameraRollAlbumWithFetchAssets:YES completion:^(TZAlbumModel *album) {
        XCTAssertEqual(album, manager.cameraRoll);
        callbacks++;
    }];
    XCTAssertEqual(callbacks, 1u);
}

- (void)testOnlyLatestFetchUpdatesGridOnMainQueue {
    TZFetchTestController *controller = [TZFetchTestController new];
    TZAlbumModel *latestAlbum = [TZAlbumModel new];
    NSArray *latestModels = @[[TZAssetModel new]];
    [controller setValue:@2 forKey:@"assetFetchGeneration"];
    __block NSUInteger refreshCount = 0;
    controller.onGridRefresh = ^(NSArray<TZAssetModel *> *models) {
        XCTAssertTrue(NSThread.isMainThread);
        XCTAssertEqualObjects(models, latestModels);
        refreshCount++;
    };

    // Finish the newest fetch first, then deliver the stale result before the main queue drains.
    XCTestExpectation *drained = [self expectationWithDescription:@"Both fetch results processed"];
    dispatch_async(dispatch_get_main_queue(), ^{
        [controller applyModels:latestModels forAlbum:latestAlbum generation:2];
        XCTAssertNil([controller valueForKey:@"models"]);
        [controller applyModels:@[[TZAssetModel new]] forAlbum:[TZAlbumModel new] generation:1];
        XCTAssertNil([controller valueForKey:@"models"]);

        dispatch_async(dispatch_get_main_queue(), ^{
            XCTAssertEqual(refreshCount, 1u);
            XCTAssertEqual(controller.model, latestAlbum);
            XCTAssertEqualObjects([controller valueForKey:@"models"], latestModels);
            [drained fulfill];
        });
    });
    [self waitForExpectationsWithTimeout:2 handler:nil];
}

- (UIImage *)thumbnailWithColor:(UIColor *)color {
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(8, 8)];
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
        [color setFill];
        [context fillRect:CGRectMake(0, 0, 8, 8)];
    }];
}

- (TZPhotoRequestTestPicker *)limitedPickerWithThumbnailGrid {
    BOOL ascending = [TZImageManager manager].sortAscendingByModificationDate;
    [self addTeardownBlock:^{ [TZImageManager manager].sortAscendingByModificationDate = ascending; }];
    TZPhotoPickerController *controller = [TZPhotoPickerController new];
    TZPhotoRequestTestPicker *picker = [[TZPhotoRequestTestPicker alloc] initWithRootViewController:controller];
    picker.sortAscendingByModificationDate = YES;
    controller.columnNumber = 4;
    [controller loadViewIfNeeded];
    [controller setValue:@YES forKey:@"authorizationLimited"];
    [controller setValue:@NO forKey:@"shouldScrollToBottom"];
    TZAlbumModel *album = [TZAlbumModel new];
    album.isCameraRoll = YES;
    controller.model = album;

    UICollectionViewFlowLayout *layout = [UICollectionViewFlowLayout new];
    layout.itemSize = CGSizeMake(60, 60);
    TZCollectionView *grid = [[TZCollectionView alloc] initWithFrame:CGRectMake(0, 0, 300, 100) collectionViewLayout:layout];
    controller.collectionView = grid;
    [grid registerClass:TZThumbnailTestCell.class forCellWithReuseIdentifier:@"TZAssetCell"];
    [grid registerClass:TZAssetAddMoreCell.class forCellWithReuseIdentifier:@"TZAssetAddMoreCell"];
    grid.dataSource = (id)controller;
    [UIApplication.sharedApplication.delegate.window addSubview:grid];
    [self addTeardownBlock:^{ [grid removeFromSuperview]; }];

    return picker;
}

- (void)testLimitedReloadPreservesLayoutHeightAndScrollRange {
    TZPhotoRequestTestPicker *picker = [self limitedPickerWithThumbnailGrid];
    TZPhotoPickerController *controller = (id)picker.topViewController;
    TZCollectionView *grid = controller.collectionView;
    grid.prefetchingEnabled = NO;
    dispatch_block_t finishVisibleRequests = ^{
        for (TZThumbnailTestCell *cell in grid.visibleCells) {
            if ([cell isKindOfClass:TZThumbnailTestCell.class] && cell.pending) [cell finishThumbnail:nil];
        }
    };
    NSMutableArray *models = [NSMutableArray array];
    for (NSInteger i = 0; i < 80; i++) {
        [models addObject:[TZAssetModel modelWithAsset:(id)[TZTestPhotoAsset new] type:TZAssetModelMediaTypePhoto]];
    }
    [controller setValue:models forKey:@"models"];
    [grid reloadData];
    [grid layoutIfNeeded];
    CGFloat height = grid.collectionViewLayout.collectionViewContentSize.height;
    XCTAssertGreaterThan(height, grid.bounds.size.height);
    finishVisibleRequests();

    XCTestExpectation *reloaded = [self expectationWithDescription:@"Scroll range after limited reload"];
    [controller applyModels:models forAlbum:controller.model generation:0];
    dispatch_async(dispatch_get_main_queue(), ^{
        XCTAssertEqual(picker.topViewController, controller);
        // A second layout pass could hide an incorrect manual contentSize override.
        XCTAssertEqualWithAccuracy(grid.contentSize.height, height, 0.5);
        finishVisibleRequests();
        grid.contentOffset = CGPointMake(0, grid.contentSize.height - grid.bounds.size.height);
        [grid layoutIfNeeded];
        NSIndexPath *lastPhoto = [NSIndexPath indexPathForItem:models.count - 1 inSection:0];
        XCTAssertTrue([grid.indexPathsForVisibleItems containsObject:lastPhoto]);
        finishVisibleRequests();
        [reloaded fulfill];
    });
    [self waitForExpectationsWithTimeout:3 handler:nil];
}

- (void)testLimitedReloadMatchesVisibleThumbnailsByAssetID {
    TZPhotoRequestTestPicker *picker = [self limitedPickerWithThumbnailGrid];
    TZPhotoPickerController *controller = (id)picker.topViewController;
    TZCollectionView *grid = controller.collectionView;
    TZAssetModel *(^photo)(NSString *) = ^TZAssetModel *(NSString *identifier) {
        TZTestPhotoAsset *asset = [TZTestPhotoAsset new];
        asset.localIdentifier = identifier;
        return [TZAssetModel modelWithAsset:(id)asset type:TZAssetModelMediaTypePhoto];
    };
    TZThumbnailTestCell *(^cell)(NSInteger) = ^TZThumbnailTestCell *(NSInteger item) {
        return (id)[grid cellForItemAtIndexPath:[NSIndexPath indexPathForItem:item inSection:0]];
    };
    [controller setValue:[@[photo(@"A"), photo(@"B"), photo(@"C")] mutableCopy] forKey:@"models"];
    [grid reloadData];
    [grid layoutIfNeeded];
    UIImage *a = [self thumbnailWithColor:UIColor.redColor];
    UIImage *b = [self thumbnailWithColor:UIColor.greenColor];
    [cell(0) finishThumbnail:a];
    [cell(1) finishThumbnail:b];
    [cell(2) finishThumbnail:[self thumbnailWithColor:UIColor.blueColor]];

    XCTestExpectation *reloaded = [self expectationWithDescription:@"Visible thumbnails rebound"];
    [controller applyModels:@[photo(@"B"), photo(@"A"), photo(@"D")] forAlbum:controller.model generation:0];
    dispatch_async(dispatch_get_main_queue(), ^{
        [grid layoutIfNeeded];
        XCTAssertEqual(picker.topViewController, controller);
        XCTAssertEqual(cell(0).imageView.image, b);
        XCTAssertEqual(cell(1).imageView.image, a);
        XCTAssertNil(cell(2).imageView.image);
        UIImage *edited = [self thumbnailWithColor:UIColor.orangeColor];
        [cell(0) finishThumbnail:edited];
        [cell(1) finishThumbnail:nil];
        [cell(2) finishThumbnail:nil];
        XCTAssertEqual(cell(0).imageView.image, edited);
        XCTAssertNil(cell(1).imageView.image);
        [reloaded fulfill];
    });
    [self waitForExpectationsWithTimeout:3 handler:nil];
}

- (void)testLimitedReloadKeepsCustomImageOnFinalFailure {
    TZThumbnailTestCell *cell = [[TZThumbnailTestCell alloc] initWithFrame:CGRectMake(0, 0, 60, 60)];
    UIImage *placeholder = [self thumbnailWithColor:UIColor.redColor];
    UIImage *custom = [self thumbnailWithColor:UIColor.blueColor];
    cell.reloadPlaceholder = placeholder;
    cell.assetCellDidSetModelBlock = ^(TZAssetCell *cell, UIImageView *imageView, UIImageView *selectImageView,
                                      UILabel *indexLabel, UIView *bottomView, UILabel *timeLength, UIImageView *videoImgView) {
        XCTAssertEqual(imageView.image, placeholder);
        imageView.image = custom;
    };
    cell.model = [TZAssetModel modelWithAsset:(id)[TZTestPhotoAsset new] type:TZAssetModelMediaTypePhoto];
    XCTAssertEqual(cell.imageView.image, custom);
    [cell finishThumbnail:nil];
    XCTAssertEqual(cell.imageView.image, custom);
}

- (void)testLimitedReloadKeepsSameCachedCustomImageAcrossFailures {
    TZPhotoRequestTestPicker *picker = [self limitedPickerWithThumbnailGrid];
    TZPhotoPickerController *controller = (id)picker.topViewController;
    TZCollectionView *grid = controller.collectionView;
    TZAssetModel *model = [TZAssetModel modelWithAsset:(id)[TZTestPhotoAsset new] type:TZAssetModelMediaTypePhoto];
    [controller setValue:[NSMutableArray arrayWithObject:model] forKey:@"models"];

    // The host uses the same cached UIImage instance every time the cell is configured.
    UIImage *custom = [self thumbnailWithColor:UIColor.blueColor];
    picker.assetCellDidSetModelBlock = ^(TZAssetCell *cell, UIImageView *imageView, UIImageView *selectImageView,
                                        UILabel *indexLabel, UIView *bottomView, UILabel *timeLength, UIImageView *videoImgView) {
        imageView.image = custom;
    };
    NSIndexPath *path = [NSIndexPath indexPathForItem:0 inSection:0];
    [grid reloadData];
    [grid layoutIfNeeded];
    TZThumbnailTestCell *first = (id)[grid cellForItemAtIndexPath:path];
    [first finishThumbnail:nil];
    XCTAssertEqual(first.imageView.image, custom);

    XCTestExpectation *reloaded = [self expectationWithDescription:@"Cached fallback survives a second failure"];
    [controller applyModels:@[model] forAlbum:controller.model generation:0];
    dispatch_async(dispatch_get_main_queue(), ^{
        XCTAssertEqual(picker.topViewController, controller);
        [grid layoutIfNeeded];
        TZThumbnailTestCell *current = (id)[grid cellForItemAtIndexPath:path];
        XCTAssertEqual(current.imageView.image, custom);
        [current finishThumbnail:nil];
        XCTAssertEqual(current.imageView.image, custom);
        [reloaded fulfill];
    });
    [self waitForExpectationsWithTimeout:3 handler:nil];
}

- (void)testLimitedReloadKeepsDegradedThumbnailOnFinalFailure {
    TZThumbnailTestCell *cell = [[TZThumbnailTestCell alloc] initWithFrame:CGRectMake(0, 0, 60, 60)];
    cell.reloadPlaceholder = [self thumbnailWithColor:UIColor.purpleColor];
    cell.model = [TZAssetModel modelWithAsset:(id)[TZTestPhotoAsset new] type:TZAssetModelMediaTypePhoto];
    UIImage *degraded = [self thumbnailWithColor:UIColor.yellowColor];
    cell.pending.sendResult(degraded, @{PHImageResultIsDegradedKey: @YES});
    [cell finishThumbnail:nil];
    XCTAssertEqual(cell.imageView.image, degraded);
}

- (void)testDelayedScrollUsesDisplayedItemCount {
    BOOL previousSortOrder = [TZImageManager manager].sortAscendingByModificationDate;
    [self addTeardownBlock:^{
        [TZImageManager manager].sortAscendingByModificationDate = previousSortOrder;
    }];
    TZPhotoPickerController *controller = [[TZPhotoPickerController alloc] init];
    TZImagePickerController *picker = [[TZImagePickerController alloc] initWithRootViewController:controller];
    TZScrollTestCollectionView *grid = [[TZScrollTestCollectionView alloc] initWithFrame:CGRectZero
                                                                 collectionViewLayout:[UICollectionViewFlowLayout new]];
    controller.collectionView = grid;
    // #1729: a photo was inserted, but the grid still displays the previous snapshot.
    [controller setValue:[@[[TZAssetModel new], [TZAssetModel new], [TZAssetModel new]] mutableCopy] forKey:@"models"];
    grid.displayedCount = 2;
    picker.sortAscendingByModificationDate = YES;
    [controller scrollCollectionViewToBottom];
    XCTAssertEqualObjects(grid.scrollTarget, [NSIndexPath indexPathForItem:1 inSection:0]);

    picker.sortAscendingByModificationDate = NO;
    [controller scrollCollectionViewToBottom];
    XCTAssertEqualObjects(grid.scrollTarget, [NSIndexPath indexPathForItem:0 inSection:0]);
}

- (void)testDelayedScrollRevealsEmptyGridWithoutScrolling {
    TZPhotoPickerController *controller = [[TZPhotoPickerController alloc] init];
    TZScrollTestCollectionView *grid = [[TZScrollTestCollectionView alloc] initWithFrame:CGRectZero
                                                                 collectionViewLayout:[UICollectionViewFlowLayout new]];
    controller.collectionView = grid;
    grid.hidden = YES;
    [controller scrollCollectionViewToBottom];
    XCTAssertNil(grid.scrollTarget);
    XCTAssertFalse(grid.hidden);
}

- (void)testLocalDecodeErrorCompletesAfterDegradedResult {
    TZPhotoRequestTestManager *manager = [TZPhotoRequestTestManager new];
    manager.stub = [TZTestPhotoKit new];
    NSError *error = [NSError errorWithDomain:NSCocoaErrorDomain code:NSFileReadCorruptFileError userInfo:nil];
    __block NSUInteger finalResults = 0;
    [manager getPhotoWithAsset:(id)[TZTestPhotoAsset new] completion:^(UIImage *photo, NSDictionary *info, BOOL isDegraded) {
        if (isDegraded) return;
        XCTAssertNil(photo);
        XCTAssertEqualObjects(info[PHImageErrorKey], error);
        finalResults++;
    }];
    manager.stub.sendResult(nil, @{PHImageResultIsDegradedKey: @YES});
    XCTAssertEqual(finalResults, 0u);
    manager.stub.sendResult(nil, @{PHImageErrorKey: error, PHImageResultIsDegradedKey: @NO});
    XCTAssertEqual(finalResults, 1u);
    XCTAssertFalse(manager.stub.requestedData);
    manager.stub.sendResult = nil;
}

- (void)testCloudFlagControlsFallbackOnMissingImage {
    for (NSNumber *inCloud in @[@NO, @YES]) {
        TZPhotoRequestTestManager *manager = [TZPhotoRequestTestManager new];
        manager.stub = [TZTestPhotoKit new];
        __block NSUInteger finalResults = 0;
        [manager getPhotoWithAsset:(id)[TZTestPhotoAsset new] completion:^(UIImage *photo, NSDictionary *info, BOOL isDegraded) {
            XCTAssertNil(photo);
            XCTAssertFalse(isDegraded);
            if (inCloud.boolValue) XCTAssertEqualObjects([info[PHImageErrorKey] domain], NSURLErrorDomain);
            finalResults++;
        }];
        manager.stub.sendResult(nil, @{PHImageResultIsInCloudKey: inCloud});
        XCTAssertEqual(manager.stub.requestedData, inCloud.boolValue);
        XCTAssertEqual(finalResults, 1u);
        manager.stub.sendResult = nil;
    }
}

- (void)testOperationIgnoresDuplicateResultsAndLateProgress {
    TZTestPhotoKit *stub = [TZTestPhotoKit new];
    stub.cancelledIDs = [NSMutableSet set];
    __block NSUInteger completions = 0;
    TZTestImageRequestOperation *request = [[TZTestImageRequestOperation alloc] initWithAsset:(id)[TZTestPhotoAsset new] completion:^(UIImage *photo, NSDictionary *info, BOOL degraded) {
        XCTAssertFalse(degraded);
        completions++;
    } progressHandler:^(double progress, NSError *error, BOOL *stop, NSDictionary *info) {
        XCTFail(@"Progress after completion");
    }];
    request.imageManager = [TZPhotoRequestTestManager new];
    request.imageManager.stub = stub;
    XCTestExpectation *finished = [self expectationWithDescription:@"Only one final result"];
    request.completionBlock = ^{ [finished fulfill]; };
    [request start];
    stub.sendResult([UIImage new], @{PHImageResultIsDegradedKey: @YES});
    stub.sendResult(nil, @{PHImageResultIsInCloudKey: @YES});
    stub.sendData(nil, nil, UIImageOrientationUp, @{});
    stub.sendData(nil, nil, UIImageOrientationUp, @{});
    BOOL stop = NO;
    stub.sendProgress(0.5, nil, &stop, @{});
    [self waitForExpectationsWithTimeout:2 handler:nil];
    XCTAssertEqual(completions, 1u);
    XCTAssertTrue(request.finished);
    request.imageManager.stub = nil;
}

- (void)testLateCloudFlagAfterCancellationDoesNotStartDownload {
    TZTestImageRequestOperation *request = [[TZTestImageRequestOperation alloc] initWithAsset:(id)[TZTestPhotoAsset new] completion:^(UIImage *photo, NSDictionary *info, BOOL degraded) {
        XCTFail(@"Cancelled result");
    } progressHandler:^(double progress, NSError *error, BOOL *stop, NSDictionary *info) {
        XCTFail(@"Cancelled progress");
    }];
    request.imageManager = [TZPhotoRequestTestManager new];
    TZTestPhotoKit *stub = [TZTestPhotoKit new];
    request.imageManager.stub = stub;
    [request start];
    [request cancel];
    stub.sendResult(nil, @{PHImageResultIsInCloudKey: @YES});
    XCTAssertFalse(stub.requestedData);
    request.imageManager.stub = nil;
}

- (void)testCancellingRunningOperationStopsPhotoKitAndCloudRequests {
    TZTestPhotoKit *stub = [TZTestPhotoKit new];
    stub.cancelledIDs = [NSMutableSet set];
    TZTestImageRequestOperation *request = [[TZTestImageRequestOperation alloc] initWithAsset:(id)[TZTestPhotoAsset new] completion:^(UIImage *photo, NSDictionary *info, BOOL degraded) {
        XCTFail(@"Cancelled result");
    } progressHandler:^(double progress, NSError *error, BOOL *stop, NSDictionary *info) {
        XCTFail(@"Cancelled progress");
    }];
    request.imageManager = [TZPhotoRequestTestManager new];
    request.imageManager.stub = stub;
    [request start];
    stub.sendResult(nil, @{PHImageResultIsInCloudKey: @YES});
    XCTestExpectation *drained = [self expectationWithDescription:@"Cancelled without waiting for PhotoKit"];
    dispatch_async(dispatch_get_main_queue(), ^{
        [request cancel];
        dispatch_async(dispatch_get_main_queue(), ^{
            XCTAssertTrue(request.finished);
            XCTAssertFalse(request.executing);
            XCTAssertEqualObjects(stub.cancelledIDs, [NSSet setWithArray:(@[@11, @22])]);
            BOOL stop = NO;
            stub.sendProgress(0.5, nil, &stop, @{});
            stub.sendData(nil, nil, UIImageOrientationUp, @{});
            dispatch_async(dispatch_get_main_queue(), ^{
                dispatch_async(dispatch_get_main_queue(), ^{ [drained fulfill]; });
            });
        });
    });
    [self waitForExpectationsWithTimeout:2 handler:nil];
    request.imageManager.stub = nil;
}

- (void)testFailedBatchRestoresPickerAndAllowsRetry {
    TZPhotoPickerController *controller = [TZPhotoPickerController new];
    TZPhotoRequestTestPicker *picker = [[TZPhotoRequestTestPicker alloc] initWithRootViewController:controller];
    picker.maxImagesCount = 2;
    picker.autoDismiss = NO;
    picker.selectedModels = [NSMutableArray array];
    for (NSUInteger i = 0; i < 2; i++) {
        [picker.selectedModels addObject:[TZAssetModel modelWithAsset:(id)[TZTestPhotoAsset new] type:TZAssetModelMediaTypePhoto]];
    }
    __block NSUInteger successes = 0;
    picker.didFinishPickingPhotosHandle = ^(NSArray *photos, NSArray *assets, BOOL original) {
        XCTAssertEqual(photos.count, 2u);
        XCTAssertEqual(assets.count, 2u);
        successes++;
    };
    UIButton *done = [UIButton new];
    [controller setValue:done forKey:@"doneButton"];
    NSOperationQueue *queue = [NSOperationQueue new];
    queue.suspended = YES; // Drive the request callbacks without accessing the system photo library.
    controller.operationQueue = queue;
    BOOL previousFixOrientation = [TZImageManager manager].shouldFixOrientation;
    [controller doneButtonClick];
    [controller doneButtonClick];
    XCTAssertEqual(queue.operationCount, 2u);
    XCTAssertFalse(done.enabled);
    XCTAssertTrue(picker.showingHUD);
    TZImageRequestOperation *request = (id)queue.operations.firstObject;
    request.completedBlock(nil, @{}, NO);
    XCTAssertFalse(picker.showingHUD);
    XCTAssertFalse(controller.isFetchingMedia);
    XCTAssertTrue(done.enabled);
    XCTAssertEqual(picker.alerts, 1u);
    XCTAssertEqual(successes, 0u);
    XCTAssertEqual(picker.selectedModels.count, 2u);
    XCTAssertTrue(request.isCancelled);
    for (NSOperation *operation in queue.operations) XCTAssertTrue(operation.isCancelled);
    [controller doneButtonClick];
    XCTAssertTrue(controller.isFetchingMedia);
    UIGraphicsBeginImageContext(CGSizeMake(2, 2));
    UIImage *photo = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    for (TZImageRequestOperation *operation in queue.operations) {
        if (!operation.isCancelled) operation.completedBlock(photo, @{}, NO);
    }
    XCTAssertEqual(successes, 1u);
    XCTAssertFalse(controller.isFetchingMedia);
    [queue cancelAllOperations];
    queue.suspended = NO;
    [TZImageManager manager].shouldFixOrientation = previousFixOrientation;
}

- (void)testFailedAutomaticSelectionDoesNotBlockAnotherPhoto {
    TZPhotoPickerController *controller = [TZPhotoPickerController new];
    TZPhotoRequestTestPicker *picker = [[TZPhotoRequestTestPicker alloc] initWithRootViewController:controller];
    picker.maxImagesCount = 1;
    picker.allowPreview = NO;
    picker.selectedAssets = [NSMutableArray array];
    TZAssetModel *model = [TZAssetModel modelWithAsset:(id)[TZTestPhotoAsset new] type:TZAssetModelMediaTypePhoto];
    NSOperationQueue *queue = [NSOperationQueue new];
    queue.suspended = YES;
    controller.operationQueue = queue;
    BOOL previousFixOrientation = [TZImageManager manager].shouldFixOrientation;
    [controller finishSelectionWithAutomaticModel:model];
    TZImageRequestOperation *request = (id)queue.operations.firstObject;
    request.completedBlock(nil, @{}, NO);
    XCTAssertFalse(model.isSelected);
    XCTAssertEqual(picker.selectedModels.count, 0u);
    XCTAssertEqual(picker.selectedAssetIds.count, 0u);
    XCTAssertFalse(controller.isFetchingMedia);
    queue.suspended = NO;
    [TZImageManager manager].shouldFixOrientation = previousFixOrientation;
}

- (void)testFailedCameraSelectionFreesSingleSelectionSlot {
    TZPhotoPickerController *controller = [TZPhotoPickerController new];
    TZPhotoRequestTestPicker *picker = [[TZPhotoRequestTestPicker alloc] initWithRootViewController:controller];
    picker.maxImagesCount = 1;
    picker.showSelectBtn = YES;
    picker.allowPreview = YES;
    picker.selectedAssets = [NSMutableArray array];
    NSOperationQueue *queue = [NSOperationQueue new];
    queue.suspended = YES;
    controller.operationQueue = queue;
    BOOL previousFixOrientation = [TZImageManager manager].shouldFixOrientation;
    [controller addPHAsset:(id)[TZTestPhotoAsset new]];
    XCTAssertEqual(picker.selectedModels.count, 1u);
    TZImageRequestOperation *request = (id)queue.operations.firstObject;
    request.completedBlock(nil, @{}, NO);
    XCTAssertEqual(picker.selectedModels.count, 0u);
    XCTAssertEqual(picker.selectedAssetIds.count, 0u);
    PHAsset *replacement = (id)[TZTestPhotoAsset new];
    [controller addPHAsset:replacement];
    XCTAssertEqual(picker.selectedModels.firstObject.asset, replacement);
    [queue cancelAllOperations];
    queue.suspended = NO;
    [TZImageManager manager].shouldFixOrientation = previousFixOrientation;
}

- (void)testFailureRollsBackOnlyTheAutomaticallyAddedGIF {
    TZPhotoPickerController *controller = [TZPhotoPickerController new];
    TZPhotoRequestTestPicker *picker = [[TZPhotoRequestTestPicker alloc] initWithRootViewController:controller];
    picker.maxImagesCount = 3;
    picker.allowPreview = NO;
    picker.selectedAssets = [NSMutableArray array];
    TZAssetModel *photo = [TZAssetModel modelWithAsset:(id)[TZTestPhotoAsset new] type:TZAssetModelMediaTypePhoto];
    TZAssetModel *gif = [TZAssetModel modelWithAsset:(id)[TZTestPhotoAsset new] type:TZAssetModelMediaTypePhotoGif];
    photo.isSelected = YES;
    [picker addSelectedModel:photo];
    NSOperationQueue *queue = [NSOperationQueue new];
    queue.suspended = YES;
    controller.operationQueue = queue;
    BOOL previousFixOrientation = [TZImageManager manager].shouldFixOrientation;
    [controller finishSelectionWithAutomaticModel:gif];
    XCTAssertEqual(picker.selectedModels.count, 2u);
    TZImageRequestOperation *request = (id)queue.operations.firstObject;
    request.completedBlock(nil, @{}, NO);
    XCTAssertFalse(gif.isSelected);
    XCTAssertTrue(photo.isSelected);
    XCTAssertEqualObjects(picker.selectedModels, @[photo]);
    XCTAssertEqualObjects(picker.selectedAssetIds, @[photo.asset.localIdentifier]);
    queue.suspended = NO;
    [TZImageManager manager].shouldFixOrientation = previousFixOrientation;
}

- (void)testHiddenPreviewRollsBackOnlyItsOwnSelection {
    for (NSNumber *preselected in @[@YES, @NO]) {
        TZPhotoPickerController *grid = [TZPhotoPickerController new];
        TZPhotoRequestTestPicker *picker = [[TZPhotoRequestTestPicker alloc] initWithRootViewController:grid];
        picker.maxImagesCount = 1;
        picker.showSelectBtn = NO;
        picker.autoSelectCurrentWhenDone = YES;
        picker.selectedAssets = [NSMutableArray array];
        TZAssetModel *model = [TZAssetModel modelWithAsset:(id)[TZTestPhotoAsset new] type:TZAssetModelMediaTypePhoto];
        if (preselected.boolValue) {
            model.isSelected = YES;
            [picker addSelectedModel:model];
        }
        TZPhotoPreviewController *preview = [TZPhotoPreviewController new];
        preview.models = [NSMutableArray arrayWithObject:model];
        [preview setValue:[UIButton new] forKey:@"selectButton"];
        [grid pushPhotoPrevireViewController:preview];
        NSOperationQueue *queue = [NSOperationQueue new];
        queue.suspended = YES;
        grid.operationQueue = queue;
        [preview doneButtonClick];
        XCTAssertEqualObjects(picker.selectedModels, @[model]);
        TZImageRequestOperation *request = (id)queue.operations.firstObject;
        XCTAssertNotNil(request.completedBlock);
        if (request.completedBlock) request.completedBlock(nil, @{}, NO);
        XCTAssertEqualObjects(picker.selectedModels, preselected.boolValue ? @[model] : @[]);
        XCTAssertEqualObjects(picker.selectedAssetIds, preselected.boolValue ? @[model.asset.localIdentifier] : @[]);
        XCTAssertEqual(model.isSelected, preselected.boolValue);
        queue.suspended = NO;
    }
}

- (void)testPreviewFailureAfterThumbnailCannotResumeCrop {
    TZPhotoPreviewController *preview = [TZPhotoPreviewController new];
    TZPhotoRequestTestPicker *picker = [[TZPhotoRequestTestPicker alloc] initWithRootViewController:preview];
    picker.maxImagesCount = 1;
    picker.allowCrop = YES;
    picker.selectedAssets = [NSMutableArray array];
    TZAssetModel *model = [TZAssetModel modelWithAsset:(id)[TZTestPhotoAsset new] type:TZAssetModelMediaTypePhoto];
    preview.models = [NSMutableArray arrayWithObject:model];
    preview.doneButtonClickBlockCropMode = ^(UIImage *image, id asset) { XCTFail(@"Cropped a thumbnail"); };
    TZTestPreviewView *view = [[TZTestPreviewView alloc] initWithFrame:CGRectMake(0, 0, 100, 100)];
    view.imageManager = [TZPhotoRequestTestManager new];
    TZTestPhotoKit *stub = [TZTestPhotoKit new];
    view.imageManager.stub = stub;
    TZTestPreviewCollection *collection = [[TZTestPreviewCollection alloc] initWithFrame:CGRectZero collectionViewLayout:[UICollectionViewFlowLayout new]];
    collection.cell = [TZPhotoPreviewCell new];
    [preview setValue:collection forKey:@"collectionView"];
    collection.cell.previewView = view;
    collection.cell.model = model;
    view.imageProgressUpdateBlock = ^(double progress) { XCTAssertLessThan(progress, 1); };
    stub.cancelledIDs = [NSMutableSet set];
    stub.sendResult(nil, @{PHImageResultIsInCloudKey: @YES});
    BOOL stop = NO;
    stub.sendProgress(0.5, nil, &stop, @{});
    XCTestExpectation *progress = [self expectationWithDescription:@"Cloud progress delivered"];
    dispatch_async(dispatch_get_main_queue(), ^{ [progress fulfill]; });
    [self waitForExpectationsWithTimeout:2 handler:nil];
    [preview doneButtonClick];
    XCTAssertEqual(picker.alerts, 1u);
    stub.sendResult([UIImage systemImageNamed:@"photo"], @{PHImageResultIsDegradedKey: @YES});
    XCTAssertEqual(picker.alerts, 1u);
    stub.sendData(nil, nil, UIImageOrientationUp, @{PHImageErrorKey: [NSError errorWithDomain:@"Test" code:1 userInfo:nil]});
    XCTAssertEqual(picker.alerts, 2u);
    XCTAssertEqual(view.tz_imageRequest.state, TZPreviewImageFailed);
    XCTAssertEqual(picker.selectedModels.count, 0u);
    view.imageManager.stub = nil;
}

- (void)testGIFPlaybackRequiresCurrentPoster {
    TZTestPreviewView *view = [[TZTestPreviewView alloc] initWithFrame:CGRectMake(0, 0, 100, 100)];
    view.imageManager = [TZPhotoRequestTestManager new];
    TZTestPhotoKit *stub = [TZTestPhotoKit new];
    view.imageManager.stub = stub;
    view.model = [TZAssetModel modelWithAsset:(id)[TZTestPhotoAsset new] type:TZAssetModelMediaTypePhotoGif];
    void (^stale)(UIImage *, NSDictionary *) = stub.sendResult;
    view.model = [TZAssetModel modelWithAsset:(id)[TZTestPhotoAsset new] type:TZAssetModelMediaTypePhotoGif];
    stale([UIImage systemImageNamed:@"photo"], @{});
    stub.sendResult(nil, @{PHImageErrorKey: [NSError errorWithDomain:@"Test" code:1 userInfo:nil]});
    XCTAssertNil(view.imageView.image);
    XCTAssertEqual(view.imageManager.originalRequests, 0u);
    view.model = [TZAssetModel modelWithAsset:(id)[TZTestPhotoAsset new] type:TZAssetModelMediaTypePhotoGif];
    stub.sendResult([UIImage systemImageNamed:@"photo"], @{});
    XCTAssertEqual(view.imageManager.originalRequests, 1u);
    view.imageManager.stub = nil;
}

- (void)testVideoPreviewFinishesWithAndWithoutPhotoCropping {
    for (NSNumber *crop in @[@NO, @YES]) {
        TZPhotoPickerController *grid = [TZPhotoPickerController new];
        TZPhotoRequestTestPicker *picker = [[TZPhotoRequestTestPicker alloc] initWithRootViewController:grid];
        picker.maxImagesCount = 1;
        picker.allowPickingImage = YES;
        picker.allowPickingVideo = YES;
        picker.allowPickingMultipleVideo = YES;
        picker.allowCrop = crop.boolValue;
        picker.onlyReturnAsset = YES;
        picker.autoDismiss = NO;
        picker.autoSelectCurrentWhenDone = YES;
        picker.selectedAssets = [NSMutableArray array];
        TZAssetModel *model = [TZAssetModel modelWithAsset:(id)[TZTestVideoAsset new] type:TZAssetModelMediaTypeVideo];
        TZPhotoPreviewController *preview = [TZPhotoPreviewController new];
        preview.models = [NSMutableArray arrayWithObject:model];
        [grid pushPhotoPrevireViewController:preview];
        [preview setValue:[UIButton new] forKey:@"selectButton"];
        TZTestPreviewCollection *collection = [[TZTestPreviewCollection alloc] initWithFrame:CGRectZero collectionViewLayout:[UICollectionViewFlowLayout new]];
        collection.cell = (id)[TZVideoPreviewCell new];
        [preview setValue:collection forKey:@"collectionView"];
        __block NSUInteger calls = 0;
        picker.didFinishPickingPhotosHandle = ^(NSArray *photos, NSArray *assets, BOOL original) {
            XCTAssertEqualObjects(assets, @[model.asset]);
            calls++;
        };
        [preview doneButtonClick];
        XCTAssertEqual(calls, 1u, @"allowCrop=%@", crop);
    }
}

- (void)testAssetOnlyDoneDoesNotWaitForPreview {
    TZPhotoPreviewController *preview = [TZPhotoPreviewController new];
    TZPhotoRequestTestPicker *picker = [[TZPhotoRequestTestPicker alloc] initWithRootViewController:preview];
    picker.onlyReturnAsset = YES;
    picker.selectedAssets = [NSMutableArray array];
    TZTestPreviewCollection *collection = [[TZTestPreviewCollection alloc] initWithFrame:CGRectZero collectionViewLayout:[UICollectionViewFlowLayout new]];
    collection.cell = [TZPhotoPreviewCell new];
    [preview setValue:collection forKey:@"collectionView"];
    collection.cell.previewView.tz_imageRequest = [TZPreviewImageRequest new];
    collection.cell.previewView.tz_imageRequest.state = TZPreviewImageSyncing;
    __block NSUInteger completions = 0;
    preview.doneButtonClickBlock = ^(BOOL original) { completions++; };
    [preview doneButtonClick];
    XCTAssertEqual(completions, 1u);
    XCTAssertEqual(picker.alerts, 0u);
}

- (void)testCropLayoutKeepsPendingRequestAndRejectsStaleResult {
    [self verifyPendingCropForType:TZAssetModelMediaTypePhoto];
}

- (void)testGIFCropWaitsForFinalStaticImage {
    [self verifyPendingCropForType:TZAssetModelMediaTypePhotoGif];
}

- (void)verifyPendingCropForType:(TZAssetModelMediaType)type {
    TZPhotoPreviewController *preview = [TZPhotoPreviewController new];
    TZPhotoRequestTestPicker *picker = [[TZPhotoRequestTestPicker alloc] initWithRootViewController:preview];
    picker.selectedAssets = [NSMutableArray array];
    picker.maxImagesCount = 1;
    picker.allowCrop = YES;
    picker.cropRect = CGRectMake(10, 10, 60, 60);
    [preview loadViewIfNeeded];
    TZTestPreviewView *view = [[TZTestPreviewView alloc] initWithFrame:CGRectMake(0, 0, 100, 100)];
    view.imageManager = [TZPhotoRequestTestManager new];
    TZTestPhotoKit *stub = [TZTestPhotoKit new];
    stub.cancelledIDs = [NSMutableSet set];
    view.imageManager.stub = stub;
    TZTestPreviewCollection *collection = [[TZTestPreviewCollection alloc] initWithFrame:CGRectZero collectionViewLayout:[UICollectionViewFlowLayout new]];
    collection.cell = [TZPhotoPreviewCell new];
    [preview setValue:collection forKey:@"collectionView"];
    collection.cell.previewView = view;
    [preview.view addSubview:view];
    [view layoutIfNeeded];
    PHAsset *asset = (id)[TZTestPhotoAsset new];
    TZAssetModel *model = [TZAssetModel modelWithAsset:asset type:type];
    preview.models = [NSMutableArray arrayWithObject:model];
    __block NSUInteger completions = 0;
    preview.doneButtonClickBlockCropMode = ^(UIImage *image, id result) {
        XCTAssertTrue(NSThread.isMainThread);
        XCTAssertNotNil(image);
        XCTAssertEqual(result, asset);
        completions++;
    };
    view.asset = asset;
    void (^stale)(UIImage *, NSDictionary *) = stub.sendResult;
    stub.sendResult(nil, @{PHImageResultIsInCloudKey: @YES});
    collection.cell.allowCrop = picker.allowCrop;
    collection.cell.model = model;
    if (type == TZAssetModelMediaTypePhoto) {
        view.tz_imageRequest.state = TZPreviewImageSyncing;
    }
    UIImage *thumbnail = [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(8, 8)] imageWithActions:^(UIGraphicsImageRendererContext *context) {
        [context fillRect:CGRectMake(0, 0, 8, 8)];
    }];
    stub.sendResult(thumbnail, @{PHImageResultIsDegradedKey: @YES});
    [preview doneButtonClick];
    XCTAssertEqual(completions, 0u, @"Done must not crop the thumbnail");
    XCTAssertEqual(view.imageManager.originalRequests, 0u);
    NSUInteger reloads = collection.reloads;
    [preview viewDidLayoutSubviews];
    XCTAssertEqual(collection.reloads, reloads);
    XCTAssertTrue(CGRectEqualToRect(view.cropRect, picker.cropRect));
    XCTAssertNotNil(view.tz_imageRequest.completion);
    UIImage *photo = [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(100, 100)] imageWithActions:^(UIGraphicsImageRendererContext *context) {
        [context fillRect:CGRectMake(0, 0, 100, 100)];
    }];
    stale(photo, @{});
    XCTAssertEqual(view.imageView.image, thumbnail);
    XCTAssertEqual(completions, 0u);
    XCTestExpectation *finished = [self expectationWithDescription:@"Current preview finished on main"];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        stub.sendResult(photo, @{});
        stub.sendResult(photo, @{});
        dispatch_async(dispatch_get_main_queue(), ^{ [finished fulfill]; });
    });
    [self waitForExpectationsWithTimeout:2 handler:nil];
    XCTAssertEqual(completions, 1u);
    XCTAssertEqual(view.imageView.image, photo);
    XCTAssertEqualObjects(stub.cancelledIDs, [NSSet setWithArray:(@[@11, @22])]);
    view.imageManager.stub = nil;
}

- (void)testPreviewAutoSelectionCanBeUncheckedAfterDone {
    TZPhotoPreviewController *preview = [TZPhotoPreviewController new];
    TZPhotoRequestTestPicker *picker = [[TZPhotoRequestTestPicker alloc] initWithRootViewController:preview];
    picker.maxImagesCount = 3;
    picker.autoSelectCurrentWhenDone = YES;
    picker.selectedAssets = [NSMutableArray array];
    TZAssetModel *model = [TZAssetModel modelWithAsset:(id)[TZTestPhotoAsset new] type:TZAssetModelMediaTypePhoto];
    preview.models = [NSMutableArray arrayWithObject:model];
    UIButton *checkmark = [UIButton new];
    [preview setValue:checkmark forKey:@"selectButton"];
    [preview doneButtonClick];
    XCTAssertTrue(checkmark.selected);
    XCTAssertEqualObjects(picker.selectedModels, @[model]);
    [preview select:checkmark];
    XCTAssertFalse(checkmark.selected);
    XCTAssertEqual(picker.selectedModels.count, 0u);
}

- (void)testRetryAutoSelectsPhotoWhenHiddenCheckmarkIsStale {
    TZPhotoPreviewController *preview = [TZPhotoPreviewController new];
    TZPhotoRequestTestPicker *picker = [[TZPhotoRequestTestPicker alloc] initWithRootViewController:preview];
    picker.maxImagesCount = 1;
    picker.showSelectBtn = NO;
    picker.autoSelectCurrentWhenDone = YES;
    picker.selectedAssets = [NSMutableArray array];
    TZAssetModel *model = [TZAssetModel modelWithAsset:(id)[TZTestPhotoAsset new] type:TZAssetModelMediaTypePhoto];
    preview.models = [NSMutableArray arrayWithObject:model];
    UIButton *checkmark = [UIButton new];
    checkmark.hidden = YES;
    checkmark.selected = YES;
    [preview setValue:checkmark forKey:@"selectButton"];
    [preview doneButtonClick];
    XCTAssertEqualObjects(picker.selectedModels, @[model]);
    XCTAssertTrue(model.isSelected);
}

- (void)testFailureDuringCloudAlertDismissalPresentsError {
    [self completeDuringCloudAlertDismissalWithPhoto:nil];
}

- (void)testSuccessDuringCloudAlertDismissalFinishesOnce {
    [self completeDuringCloudAlertDismissalWithPhoto:[UIImage new]];
}

- (void)completeDuringCloudAlertDismissalWithPhoto:(UIImage *)photo {
    BOOL previousFixOrientation = [TZImageManager manager].shouldFixOrientation;
    UIViewController *host = UIApplication.sharedApplication.delegate.window.rootViewController;
    UIViewController *root = [UIViewController new];
    TZImagePickerController *picker = [[TZImagePickerController alloc] initWithRootViewController:root];
    picker.autoDismiss = NO;
    picker.maxImagesCount = 2;
    TZAssetModel *model = [TZAssetModel modelWithAsset:(id)[TZTestPhotoAsset new] type:TZAssetModelMediaTypePhoto];
    picker.selectedModels = [NSMutableArray arrayWithObject:model];
    __block NSUInteger successes = 0;
    picker.didFinishPickingPhotosHandle = ^(NSArray *photos, NSArray *assets, BOOL original) {
        successes++;
        XCTAssertEqual(photos.firstObject, photo);
    };
    XCTestExpectation *presented = [self expectationWithDescription:@"Picker presented"];
    [host presentViewController:picker animated:NO completion:^{ [presented fulfill]; }];
    [self waitForExpectationsWithTimeout:3 handler:nil];

    // Use real UIKit transitions and drive only the PhotoKit results manually.
    TZPhotoPickerController *controller = [TZPhotoPickerController new];
    [root addChildViewController:controller];
    [controller didMoveToParentViewController:root];
    NSOperationQueue *queue = [NSOperationQueue new];
    queue.suspended = YES;
    controller.operationQueue = queue;
    [self addTeardownBlock:^{
        [queue cancelAllOperations];
        queue.suspended = NO;
        [host dismissViewControllerAnimated:NO completion:nil];
        [TZImageManager manager].shouldFixOrientation = previousFixOrientation;
    }];
    [controller doneButtonClick];
    TZImageRequestOperation *request = (id)queue.operations.firstObject;
    BOOL stop = NO;
    request.progressBlock(0.3, [NSError errorWithDomain:NSURLErrorDomain code:0 userInfo:nil], &stop, @{});
    UIAlertController *sync = (id)picker.presentedViewController;
    XCTAssertNotNil(sync);
    NSPredicate *visible = [NSPredicate predicateWithBlock:^BOOL(UIViewController *alert, NSDictionary *bindings) {
        return alert.viewIfLoaded.window != nil && !alert.isBeingPresented;
    }];
    [self expectationForPredicate:visible evaluatedWithObject:sync handler:nil];
    [self waitForExpectationsWithTimeout:3 handler:nil];

    [sync dismissViewControllerAnimated:YES completion:nil];
    XCTAssertTrue(sync.isBeingDismissed);
    XCTAssertNotNil(sync.presentingViewController);
    request.completedBlock(photo, @{}, NO);
    NSPredicate *settled = [NSPredicate predicateWithBlock:^BOOL(UIViewController *presenter, NSDictionary *bindings) {
        UIViewController *alert = presenter.presentedViewController;
        if (photo) return !alert && successes == 1;
        return alert && alert != sync && [visible evaluateWithObject:alert];
    }];
    [self expectationForPredicate:settled evaluatedWithObject:picker handler:nil];
    [self waitForExpectationsWithTimeout:3 handler:nil];
    XCTAssertFalse(controller.isFetchingMedia);
    XCTAssertEqual(successes, photo ? 1u : 0u);
    if (!photo) {
        NSString *format = [NSBundle tz_localizedStringForKey:@"Could not load photo %zd. Try again or change your selection."];
        NSString *expectedTitle = [NSString stringWithFormat:format, (NSInteger)1];
        XCTAssertEqualObjects(picker.presentedViewController.title, expectedTitle);
    }
}

- (void)testPerformanceExample {
    // This is an example of a performance test case.
    [self measureBlock:^{
        // Put the code you want to measure the time of here.
    }];
}

@end
