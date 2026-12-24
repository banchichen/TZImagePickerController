//
//  TZImagePickerControllerTests.m
//  TZImagePickerControllerTests
//
//  Created by 谭真 on 15/12/24.
//  Copyright © 2015年 谭真. All rights reserved.
//

#import <XCTest/XCTest.h>
#import "../TZImagePickerController/TZImagePickerController/TZImagePickerController.h"
#import "../TZImagePickerController/TZImagePickerController/TZPhotoPickerController.h"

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

- (void)testPerformanceExample {
    // This is an example of a performance test case.
    [self measureBlock:^{
        // Put the code you want to measure the time of here.
    }];
}

@end
