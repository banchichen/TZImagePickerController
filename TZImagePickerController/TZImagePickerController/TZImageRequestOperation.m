//
//  TZImageRequestOperation.m
//  TZImagePickerControllerFramework
//
//  Created by 谭真 on 2018/12/20.
//  Copyright © 2018 谭真. All rights reserved.
//

#import "TZImageRequestOperation.h"
#import "TZImageManager.h"

@interface TZImageManager (TZOperationRequests)
- (PHImageManager *)photoKitManager;
- (CGFloat)tz_fullScreenWidth;
- (PHImageRequestID)tz_getPhotoWithAsset:(PHAsset *)asset photoWidth:(CGFloat)photoWidth completion:(void (^)(UIImage *photo,NSDictionary *info,BOOL isDegraded))completion progressHandler:(void (^)(double progress, NSError *error, BOOL *stop, NSDictionary *info))progressHandler networkAccessAllowed:(BOOL)networkAccessAllowed cloudRequestHandler:(void (^)(PHImageRequestID))cloudRequestHandler;
@end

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
    } networkAccessAllowed:YES cloudRequestHandler:^(PHImageRequestID cloudID) {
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
