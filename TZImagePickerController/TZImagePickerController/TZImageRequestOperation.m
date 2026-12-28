//
//  TZImageRequestOperation.m
//  TZImagePickerControllerFramework
//
//  Created by 谭真 on 2018/12/20.
//  Copyright © 2018 谭真. All rights reserved.
//

#import "../Private/TZImageRequestOperation+Batch.h"
#import "../Private/TZImageManager+Private.h"

@interface TZImageRequestOperation ()
@property (nonatomic, strong) NSMutableArray<NSNumber *> *requestIDs;
@end

@implementation TZImageRequestOperation

@synthesize executing = _executing;
@synthesize finished = _finished;

- (instancetype)initWithAsset:(PHAsset *)asset completion:(TZImageRequestCompletedBlock)completionBlock progressHandler:(TZImageRequestProgressBlock)progressHandler {
    self = [super init];
    self.asset = asset;
    self.completedBlock = completionBlock;
    self.progressBlock = progressHandler;
    _executing = NO;
    _finished = NO;
    return self;
}

- (TZImageManager *)imageManager {
    return [TZImageManager manager];
}

// PhotoKit 可能在返回请求 ID 前回调。两个阶段的 ID 注册和取消都在主队列串行处理。
- (void)trackRequestID:(PHImageRequestID)requestID {
    if (requestID == PHInvalidImageRequestID) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self.isCancelled) {
            [self.imageManager.photoKitManager cancelImageRequest:requestID];
        } else if (!self.isFinished) {
            [self.requestIDs addObject:@(requestID)];
        }
    });
}

- (void)start {
    if (self.isCancelled) {
        [self done];
        return;
    }
    PHAsset *asset = self.asset;
    self.requestIDs = [NSMutableArray array];
    self.executing = YES;
    if (self.isCancelled) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self done]; });
        return;
    }

    __block BOOL receivedFinalResult = NO;
    TZImageManager *manager = self.imageManager;
    PHImageRequestID requestID = [manager tz_getPhotoWithAsset:asset photoWidth:manager.tz_fullScreenWidth completion:^(UIImage *photo, NSDictionary *info, BOOL isDegraded) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (isDegraded || receivedFinalResult || self.isCancelled || self.isFinished) return;
            receivedFinalResult = YES;
            if (self.completedBlock) self.completedBlock(photo, info, NO);
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                [self done];
            });
        });
    } progressHandler:^(double progress, NSError *error, BOOL *stop, NSDictionary *info) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!self.isCancelled && !receivedFinalResult && self.progressBlock) {
                self.progressBlock(progress, error, stop, info);
            }
        });
    } networkAccessAllowed:YES isCancelled:^BOOL{
        return self.isCancelled;
    } cloudRequestHandler:^(PHImageRequestID cloudID) {
        [self trackRequestID:cloudID];
    }];
    [self trackRequestID:requestID];
}

- (void)cancel {
    [super cancel];
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!self.isExecuting || self.isFinished) return;
        for (NSNumber *requestID in self.requestIDs) {
            [self.imageManager.photoKitManager cancelImageRequest:requestID.intValue];
        }
        [self done];
    });
}

- (void)done {
    if (self.isFinished) return;
    self.executing = NO;
    self.finished = YES;
    [self reset];
}

- (void)reset {
    self.asset = nil;
    self.completedBlock = nil;
    self.progressBlock = nil;
}

- (void)setFinished:(BOOL)finished {
    [self willChangeValueForKey:@"isFinished"];
    _finished = finished;
    [self didChangeValueForKey:@"isFinished"];
}

- (void)setExecuting:(BOOL)executing {
    [self willChangeValueForKey:@"isExecuting"];
    _executing = executing;
    [self didChangeValueForKey:@"isExecuting"];
}

- (BOOL)isAsynchronous {
    return YES;
}

@end

@implementation TZImageRequestOperation (Batch)

+ (void)requestPhotosForAssets:(NSArray<PHAsset *> *)assets
                       onQueue:(NSOperationQueue *)queue
                  scaleToWidth:(CGFloat)width
                       syncing:(void (^)(void))syncing
                     completed:(void (^)(NSArray<UIImage *> *photos, NSArray<NSDictionary *> *infos))completed
                        failed:(void (^)(NSInteger index))failed {
    NSAssert(NSThread.isMainThread, @"Submit photo batches on the main thread");
    if (!assets.count) {
        completed(@[], @[]);
        return;
    }

    [TZImageManager manager].shouldFixOrientation = YES;
    __block NSUInteger remaining = assets.count;
    __block BOOL reportedSync = NO;
    NSMutableArray *photos = [NSMutableArray arrayWithCapacity:remaining];
    NSMutableArray *infos = [NSMutableArray arrayWithCapacity:remaining];
    for (NSUInteger i = 0; i < remaining; i++) {
        [photos addObject:NSNull.null];
        [infos addObject:@{}];
    }

    // 单个操作在主队列交付最终结果和进度，批次的状态也只在这里更新。
    [assets enumerateObjectsUsingBlock:^(PHAsset *asset, NSUInteger index, BOOL *stop) {
        TZImageRequestOperation *operation = [[self alloc] initWithAsset:asset completion:^(UIImage *photo, NSDictionary *info, BOOL isDegraded) {
            if (!remaining) return;
            if (photo && width > 0 && photo.size.width > width) {
                CGFloat height = floor(width * photo.size.height / photo.size.width);
                photo = [[TZImageManager manager] scaleImage:photo toSize:CGSizeMake(width, height)];
            }
            if (!photo) {
                remaining = 0;
                [queue cancelAllOperations];
                failed(index);
                return;
            }
            photos[index] = photo;
            if (info) infos[index] = info;
            if (--remaining == 0) completed(photos, infos);
        } progressHandler:^(double progress, NSError *error, BOOL *stop, NSDictionary *info) {
            if (remaining && progress < 1 && !reportedSync) {
                reportedSync = YES;
                syncing();
            }
        }];
        [queue addOperation:operation];
    }];
}

@end
