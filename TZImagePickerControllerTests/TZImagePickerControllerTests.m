//
//  TZImagePickerControllerTests.m
//  TZImagePickerControllerTests
//
//  Created by 谭真 on 15/12/24.
//  Copyright © 2015年 谭真. All rights reserved.
//

#import <XCTest/XCTest.h>
#import "../TZImagePickerController/TZImagePickerController/TZAssetCell.h"
#import "../TZImagePickerController/Private/TZPhotoPreview+Private.h"
#import "../TZImagePickerController/TZImagePickerController/TZImagePickerController.h"
#import "../TZImagePickerController/TZImagePickerController/TZPhotoPickerController.h"
#import "../TZImagePickerController/TZImagePickerController/TZImageRequestOperation.h"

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
- (void)applyIncrementalChanges:(PHFetchResultChangeDetails *)details limited:(BOOL)limited;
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

// Simulate the normalized PhotoKit details without relying on the simulator's library.
@interface TZGridChanges : NSObject
@property (nonatomic, copy) NSArray *fetchResultAfterChanges;
@property (nonatomic, copy) NSArray *changedObjects;
@property (nonatomic, copy) NSArray *insertedObjects;
@property (nonatomic, copy) NSArray *removedObjects;
@property (nonatomic) BOOL hasMoves;
@end

@implementation TZGridChanges
@end

// Use the real badge notification handler without making a PhotoKit request.
@interface TZBadgeTestCell : TZAssetCell
@property (nonatomic, strong) TZAssetModel *representedModel;
@end

@implementation TZBadgeTestCell
- (TZAssetModel *)model { return self.representedModel; }
@end

@interface TZByteCountTestController : TZPhotoPickerController
@property (nonatomic, strong) PHAsset *countedAsset;
@end

@implementation TZByteCountTestController
- (void)getSelectedPhotoBytes {
    TZImagePickerController *picker = (id)self.navigationController;
    self.countedAsset = picker.selectedModels.firstObject.asset;
}
@end

@interface TZChangeTestGrid : TZScrollTestCollectionView
@property (nonatomic) NSUInteger fullReloads;
@property (nonatomic) NSUInteger hides;
@property (nonatomic, copy) NSArray<NSIndexPath *> *updatedPaths;
@property (nonatomic, strong) XCTestExpectation *updated;
@end

@implementation TZChangeTestGrid
- (void)setHidden:(BOOL)hidden {
    if (hidden) self.hides++;
    [super setHidden:hidden];
}
- (void)reloadData {
    self.fullReloads++;
    [self.updated fulfill];
}
- (void)reloadItemsAtIndexPaths:(NSArray<NSIndexPath *> *)paths {
    self.updatedPaths = paths;
    [self.updated fulfill];
}
- (void)reconfigureItemsAtIndexPaths:(NSArray<NSIndexPath *> *)paths {
    [self reloadItemsAtIndexPaths:paths];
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

- (void)testLimitedChangesKeepSelectionAndAccountForLeadingCells {
    [self verifyLimitedChangesAscending:YES burst:NO];
    [self verifyLimitedChangesAscending:NO burst:NO];
}

- (void)testConsecutiveLimitedChangesRefreshBothAssets {
    [self verifyLimitedChangesAscending:NO burst:YES];
}

- (void)verifyLimitedChangesAscending:(BOOL)ascending burst:(BOOL)burst {
    TZPhotoPickerController *controller = [TZPhotoPickerController new];
    TZPhotoRequestTestPicker *picker = [self limitedPickerWithController:controller ascending:ascending];
    TZChangeTestGrid *grid = (id)controller.collectionView;
    NSArray<TZAssetModel *> *original = [controller valueForKey:@"models"];
    TZAssetModel *first = original.firstObject;
    TZAssetModel *second = original.lastObject;
    first.isSelected = YES;
    first.iCloudFailed = YES;
    second.isSelected = YES;
    // The caller preselected B before the grid was loaded, so its model is separate.
    picker.selectedAssets = [NSMutableArray arrayWithObject:second.asset];
    [picker addSelectedModel:first];
    NSArray *selection = picker.selectedAssetIds.copy;

    TZTestPhotoAsset *a = (id)first.asset;
    TZTestPhotoAsset *b = [TZTestPhotoAsset new];
    b.localIdentifier = second.asset.localIdentifier;
    TZTestVideoAsset *video = [(id)controller.model.result objectAtIndex:1];
    if (burst) {
        a = [TZTestPhotoAsset new];
        a.localIdentifier = first.asset.localIdentifier;
        TZGridChanges *earlier = [TZGridChanges new];
        earlier.fetchResultAfterChanges = @[a, video, second.asset];
        earlier.changedObjects = @[a];
        [controller applyIncrementalChanges:(id)earlier limited:YES];
    }
    TZGridChanges *change = [TZGridChanges new];
    change.fetchResultAfterChanges = @[a, video, b]; // Video filtered out before indexing.
    change.changedObjects = @[b];
    [controller applyIncrementalChanges:(id)change limited:YES];
    [self waitForExpectationsWithTimeout:3 handler:nil];

    XCTAssertEqual(grid.fullReloads, 0u);
    XCTAssertEqual(grid.hides, 0u);
    XCTAssertNil(grid.scrollTarget);
    NSInteger offset = ascending ? 0 : 2;
    NSIndexPath *pathA = [NSIndexPath indexPathForItem:offset inSection:0];
    NSIndexPath *pathB = [NSIndexPath indexPathForItem:offset + 1 inSection:0];
    XCTAssertEqualObjects(grid.updatedPaths, (burst ? @[pathA, pathB] : @[pathB]));
    XCTAssertEqualObjects([controller valueForKey:@"models"], original);
    XCTAssertTrue(first.isSelected && first.iCloudFailed && second.isSelected);
    XCTAssertEqual(first.asset, (id)a);
    XCTAssertEqual(second.asset, (id)b);
    XCTAssertEqualObjects(picker.selectedAssetIds, selection);
    TZAssetModel *preselected = picker.selectedModels.firstObject;
    XCTAssertNotEqual(preselected, second);
    XCTAssertEqual(preselected.asset, (id)b);
    XCTAssertEqual(controller.model.result, (id)change.fetchResultAfterChanges);
}

- (TZPhotoRequestTestPicker *)limitedPickerWithController:(TZPhotoPickerController *)controller ascending:(BOOL)ascending {
    TZImagePickerConfig *config = [TZImagePickerConfig sharedInstance];
    BOOL images = config.allowPickingImage, videos = config.allowPickingVideo;
    BOOL sort = [TZImageManager manager].sortAscendingByModificationDate;
    [self addTeardownBlock:^{
        config.allowPickingImage = images;
        config.allowPickingVideo = videos;
        [TZImageManager manager].sortAscendingByModificationDate = sort;
    }];
    TZPhotoRequestTestPicker *picker = [[TZPhotoRequestTestPicker alloc] initWithRootViewController:controller];
    picker.sortAscendingByModificationDate = ascending;
    picker.allowPickingImage = YES;
    picker.allowPickingVideo = NO;
    picker.maxImagesCount = 3;
    controller.columnNumber = 4;
    [controller loadViewIfNeeded];
    controller.isFirstAppear = NO;
    [controller setValue:@YES forKey:@"showTakePhotoBtn"];
    [controller setValue:@YES forKey:@"authorizationLimited"];
    [controller setValue:@NO forKey:@"shouldScrollToBottom"];
    TZAssetModel *a = [TZAssetModel modelWithAsset:(id)[TZTestPhotoAsset new] type:TZAssetModelMediaTypePhoto];
    TZAssetModel *b = [TZAssetModel modelWithAsset:(id)[TZTestPhotoAsset new] type:TZAssetModelMediaTypePhoto];
    [controller setValue:[@[a, b] mutableCopy] forKey:@"models"];
    controller.model = [TZAlbumModel new];
    controller.model.isCameraRoll = YES;
    controller.model.result = (id)@[a.asset, [TZTestVideoAsset new], b.asset];
    controller.model.count = 3;
    TZChangeTestGrid *grid = [[TZChangeTestGrid alloc] initWithFrame:CGRectZero collectionViewLayout:[UICollectionViewFlowLayout new]];
    grid.displayedCount = [(id<UICollectionViewDataSource>)controller collectionView:grid numberOfItemsInSection:0];
    grid.fullReloads = grid.hides = 0;
    grid.updated = [self expectationWithDescription:@"Grid updated"];
    controller.collectionView = grid;
    return picker;
}

- (void)testLimitedEditReconcilesReplacedPreselectionAcrossTheGrid {
    TZPhotoPickerController *controller = [TZPhotoPickerController new];
    TZPhotoRequestTestPicker *picker = [self limitedPickerWithController:controller ascending:YES];
    TZChangeTestGrid *grid = (id)controller.collectionView;
    NSArray<TZAssetModel *> *models = [controller valueForKey:@"models"];
    models.firstObject.isSelected = YES;
    picker.selectedAssets = [NSMutableArray arrayWithObject:models.lastObject.asset];
    TZTestPhotoAsset *edited = [TZTestPhotoAsset new];
    edited.localIdentifier = models.lastObject.asset.localIdentifier;
    TZGridChanges *change = [TZGridChanges new];
    change.fetchResultAfterChanges = @[models.firstObject.asset, edited];
    change.changedObjects = @[edited];
    [controller applyIncrementalChanges:(id)change limited:YES];
    [self waitForExpectationsWithTimeout:3 handler:nil];

    XCTAssertFalse(models.firstObject.isSelected);
    XCTAssertTrue(models.lastObject.isSelected);
    XCTAssertEqual(picker.selectedModels.firstObject.asset, (id)edited);
    XCTAssertEqual(grid.fullReloads, 1u);
    XCTAssertEqual(grid.hides, 0u);
}

- (void)testLimitedEditRefreshesToolbarForSelectionOutsideGrid {
    TZPhotoPickerController *controller = [TZPhotoPickerController new];
    TZPhotoRequestTestPicker *picker = [self limitedPickerWithController:controller ascending:YES];
    UILabel *count = [UILabel new];
    count.text = @"0";
    UIButton *done = [UIButton new];
    done.enabled = NO;
    [controller setValue:count forKey:@"numberLabel"];
    [controller setValue:done forKey:@"doneButton"];
    picker.selectedAssets = [NSMutableArray arrayWithObject:[TZTestPhotoAsset new]];
    TZGridChanges *edit = [TZGridChanges new];
    edit.fetchResultAfterChanges = (id)controller.model.result;
    edit.changedObjects = @[edit.fetchResultAfterChanges.firstObject];
    [controller applyIncrementalChanges:(id)edit limited:YES];
    [self waitForExpectationsWithTimeout:3 handler:nil];

    XCTAssertEqualObjects(count.text, @"1");
    XCTAssertTrue(done.enabled);
    XCTAssertEqual([(TZChangeTestGrid *)controller.collectionView fullReloads], 0u);
}

- (void)testLimitedEditRefreshesUnchangedBadgeAfterReorderingPreselection {
    TZPhotoPickerController *controller = [TZPhotoPickerController new];
    TZPhotoRequestTestPicker *picker = [self limitedPickerWithController:controller ascending:YES];
    TZChangeTestGrid *grid = (id)controller.collectionView;
    BOOL previous = [TZImagePickerConfig sharedInstance].showSelectedIndex;
    [self addTeardownBlock:^{ [TZImagePickerConfig sharedInstance].showSelectedIndex = previous; }];
    picker.showSelectedIndex = YES;
    NSArray<TZAssetModel *> *models = [controller valueForKey:@"models"];
    models.firstObject.isSelected = YES;
    models.lastObject.isSelected = YES;
    picker.selectedAssets = [@[models.firstObject.asset, models.lastObject.asset] mutableCopy];
    TZBadgeTestCell *cell = [[TZBadgeTestCell alloc] initWithFrame:CGRectMake(0, 0, 80, 80)];
    cell.representedModel = models.lastObject;
    cell.selectPhotoButton.selected = YES;
    cell.index = 2;
    [controller.view addSubview:cell];

    picker.selectedAssets = [@[models.lastObject.asset, models.firstObject.asset] mutableCopy];
    TZGridChanges *edit = [TZGridChanges new];
    edit.fetchResultAfterChanges = (id)controller.model.result;
    edit.changedObjects = @[models.firstObject.asset];
    [controller applyIncrementalChanges:(id)edit limited:YES];
    [self waitForExpectationsWithTimeout:3 handler:nil];

    XCTAssertEqual(cell.index, 1);
    XCTAssertEqual(grid.fullReloads, 0u);
    XCTAssertEqualObjects(grid.updatedPaths, @[[NSIndexPath indexPathForItem:0 inSection:0]]);
}

- (void)testLimitedEditKeepsPreviewSnapshotUntilGridReturns {
    TZPhotoPickerController *controller = [TZPhotoPickerController new];
    TZPhotoRequestTestPicker *picker = [self limitedPickerWithController:controller ascending:YES];
    TZChangeTestGrid *grid = (id)controller.collectionView;
    TZPhotoPreviewController *preview = [TZPhotoPreviewController new];
    preview.models = [controller valueForKey:@"models"];
    [picker pushViewController:preview animated:NO];
    TZAssetModel *model = preview.models.firstObject;
    PHAsset *original = model.asset;
    TZTestPhotoAsset *edited = [TZTestPhotoAsset new];
    edited.localIdentifier = original.localIdentifier;
    TZGridChanges *change = [TZGridChanges new];
    change.fetchResultAfterChanges = @[edited, [preview.models.lastObject asset]];
    change.changedObjects = @[edited];
    [controller applyIncrementalChanges:(id)change limited:YES];

    // Simulate an in-flight result reaching the main queue while preview is still open.
    TZAssetModel *fresh = [TZAssetModel modelWithAsset:(id)edited type:TZAssetModelMediaTypePhoto];
    NSUInteger generation = [[controller valueForKey:@"assetFetchGeneration"] unsignedIntegerValue];
    [controller applyModels:@[fresh, preview.models.lastObject] forAlbum:controller.model generation:generation];
    dispatch_async(dispatch_get_main_queue(), ^{
        XCTAssertEqual(model.asset, original);
        XCTAssertNil(grid.updatedPaths);
        [picker popViewControllerAnimated:NO];
        [controller beginAppearanceTransition:YES animated:NO];
        [controller endAppearanceTransition];
    });
    [self waitForExpectationsWithTimeout:3 handler:nil];
    XCTAssertEqual(model.asset, (id)edited);
    XCTAssertEqualObjects(grid.updatedPaths, @[[NSIndexPath indexPathForItem:0 inSection:0]]);
}

- (void)testLimitedEditDuringPreviewInvalidatesFetchBeforeViewDidAppear {
    TZByteCountTestController *controller = [TZByteCountTestController new];
    TZPhotoRequestTestPicker *picker = [self limitedPickerWithController:controller ascending:YES];
    [controller setValue:@YES forKey:@"isSelectOriginalPhoto"];
    NSArray<TZAssetModel *> *models = [controller valueForKey:@"models"];
    TZAssetModel *first = models.firstObject;
    first.isSelected = YES;
    picker.selectedAssets = [NSMutableArray arrayWithObject:first.asset];
    PHAsset *original = first.asset;
    TZTestPhotoAsset *edited = [TZTestPhotoAsset new];
    edited.localIdentifier = original.localIdentifier;
    TZGridChanges *change = [TZGridChanges new];
    change.fetchResultAfterChanges = @[edited, models.lastObject.asset];
    change.changedObjects = @[edited];

    // A previous fetch finishes during the pop transition, before the grid appears.
    NSUInteger previous = [[controller valueForKey:@"assetFetchGeneration"] unsignedIntegerValue];
    [picker pushViewController:[TZPhotoPreviewController new] animated:NO];
    [controller applyIncrementalChanges:(id)change limited:YES];
    [picker popViewControllerAnimated:NO];
    XCTAssertEqual(picker.topViewController, controller);
    [controller applyModels:models forAlbum:controller.model generation:previous];
    dispatch_async(dispatch_get_main_queue(), ^{
        XCTAssertNil([(TZChangeTestGrid *)controller.collectionView updatedPaths]);
        [controller beginAppearanceTransition:YES animated:NO];
        [controller endAppearanceTransition];
    });
    [self waitForExpectationsWithTimeout:3 handler:nil];
    XCTAssertEqual(first.asset, (id)edited);
    XCTAssertEqual(controller.countedAsset, (id)edited);
}

- (void)testLimitedChangeFallsBackWhenFilteringChangesMembership {
    TZPhotoPickerController *controller = [TZPhotoPickerController new];
    TZPhotoRequestTestPicker *picker = [self limitedPickerWithController:controller ascending:YES];
    TZChangeTestGrid *grid = (id)controller.collectionView;
    TZAssetModel *first = [[controller valueForKey:@"models"] firstObject];
    picker.selectedAssets = [NSMutableArray arrayWithObject:first.asset];
    TZTestVideoAsset *filtered = [TZTestVideoAsset new];
    TZAssetModel *last = [[controller valueForKey:@"models"] lastObject];
    filtered.localIdentifier = last.asset.localIdentifier;
    TZGridChanges *change = [TZGridChanges new];
    change.fetchResultAfterChanges = @[first.asset, [TZTestVideoAsset new], filtered];
    change.changedObjects = @[filtered];
    [controller applyIncrementalChanges:(id)change limited:YES];
    [self waitForExpectationsWithTimeout:3 handler:nil];
    XCTAssertEqual(grid.fullReloads, 1u);
    XCTAssertNil(grid.updatedPaths);
    NSArray<TZAssetModel *> *current = [controller valueForKey:@"models"];
    XCTAssertEqual(current.count, 1u);
    XCTAssertTrue(current.firstObject.isSelected);
    XCTAssertEqual(picker.selectedModels.count, 1u);
}

- (void)testLimitedChangeWithSameCountButDifferentIDsDoesNotPartiallyMutateOldModels {
    TZPhotoPickerController *controller = [TZPhotoPickerController new];
    TZPhotoRequestTestPicker *picker = [self limitedPickerWithController:controller ascending:YES];
    TZChangeTestGrid *grid = (id)controller.collectionView;
    NSArray *before = (id)controller.model.result;
    TZAssetModel *original = [[controller valueForKey:@"models"] firstObject];
    TZTestPhotoAsset *edited = [TZTestPhotoAsset new];
    edited.localIdentifier = original.asset.localIdentifier;
    TZTestPhotoAsset *nowVisible = [TZTestPhotoAsset new];
    nowVisible.localIdentifier = [before[1] localIdentifier];
    TZTestVideoAsset *nowHidden = [TZTestVideoAsset new];
    nowHidden.localIdentifier = [before[2] localIdentifier];
    TZGridChanges *change = [TZGridChanges new];
    change.fetchResultAfterChanges = @[edited, nowVisible, nowHidden];
    change.changedObjects = change.fetchResultAfterChanges;
    [controller applyIncrementalChanges:(id)change limited:YES];
    [self waitForExpectationsWithTimeout:3 handler:nil];

    NSArray<TZAssetModel *> *current = [controller valueForKey:@"models"];
    XCTAssertEqual(grid.fullReloads, 1u);
    XCTAssertNil(grid.updatedPaths);
    XCTAssertEqual(original.asset, before[0]);
    XCTAssertEqual(current.firstObject.asset, (id)edited);
    XCTAssertEqual(current.lastObject.asset, (id)nowVisible);
    XCTAssertEqual(picker.topViewController, controller);
}

- (void)testLimitedEditRebuildsSinglePhotoGridAfterSortDirectionChanges {
    TZPhotoPickerController *controller = [TZPhotoPickerController new];
    TZPhotoRequestTestPicker *picker = [self limitedPickerWithController:controller ascending:YES];
    TZChangeTestGrid *grid = (id)controller.collectionView;
    TZAssetModel *only = [[controller valueForKey:@"models"] firstObject];
    [controller setValue:[NSMutableArray arrayWithObject:only] forKey:@"models"];
    controller.model.result = (id)@[only.asset];
    controller.model.count = 1;
    grid.displayedCount = [(id<UICollectionViewDataSource>)controller collectionView:grid numberOfItemsInSection:0];
    XCTAssertEqual(grid.displayedCount, 3);
    // Item 2 is still a camera cell until the grid is rebuilt.
    picker.sortAscendingByModificationDate = NO;
    TZTestPhotoAsset *edited = [TZTestPhotoAsset new];
    edited.localIdentifier = only.asset.localIdentifier;
    TZGridChanges *edit = [TZGridChanges new];
    edit.fetchResultAfterChanges = @[edited];
    edit.changedObjects = @[edited];
    [controller applyIncrementalChanges:(id)edit limited:YES];
    [self waitForExpectationsWithTimeout:3 handler:nil];
    XCTAssertEqual(grid.fullReloads, 1u);
    XCTAssertNil(grid.updatedPaths);
    XCTAssertEqual([[[controller valueForKey:@"models"] firstObject] asset], (id)edited);
}

- (void)testMoveOnlyChangeCannotBeDowngradedByLaterEdit {
    TZPhotoPickerController *controller = [TZPhotoPickerController new];
    TZPhotoRequestTestPicker *picker = [self limitedPickerWithController:controller ascending:YES];
    TZChangeTestGrid *grid = (id)controller.collectionView;
    TZGridChanges *move = [TZGridChanges new];
    NSArray *before = (id)controller.model.result;
    move.fetchResultAfterChanges = @[before[1], before[0], before[2]];
    move.hasMoves = YES; // The move affects a filtered asset, so displayed order stays the same.
    [controller applyIncrementalChanges:(id)move limited:YES];
    TZGridChanges *edit = [TZGridChanges new];
    edit.fetchResultAfterChanges = move.fetchResultAfterChanges;
    edit.changedObjects = @[edit.fetchResultAfterChanges.lastObject];
    [controller applyIncrementalChanges:(id)edit limited:YES];
    [self waitForExpectationsWithTimeout:3 handler:nil];
    XCTAssertEqual(grid.fullReloads, 1u);
    XCTAssertNil(grid.updatedPaths);
    XCTAssertEqual(picker.topViewController, controller);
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
