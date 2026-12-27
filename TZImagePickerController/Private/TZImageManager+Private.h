#import "../TZImagePickerController/TZImageManager.h"

NS_ASSUME_NONNULL_BEGIN

@interface TZImageManager ()

// 内部查询允许没有相册，公开的成功回调仍然只传递有效相册。
- (nullable TZAlbumModel *)tz_cameraRollAlbumWithFetchAssets:(BOOL)needFetchAssets;
- (PHImageManager *)photoKitManager;
- (CGFloat)tz_fullScreenWidth;
- (PHImageRequestID)tz_getPhotoWithAsset:(PHAsset *)asset
                              photoWidth:(CGFloat)photoWidth
                              completion:(nullable void (^)(UIImage * _Nullable photo, NSDictionary * _Nullable info, BOOL isDegraded))completion
                         progressHandler:(nullable PHAssetImageProgressHandler)progressHandler
                    networkAccessAllowed:(BOOL)networkAccessAllowed
                             isCancelled:(nullable BOOL (^)(void))isCancelled
                     cloudRequestHandler:(nullable void (^)(PHImageRequestID requestID))cloudRequestHandler;

@end

NS_ASSUME_NONNULL_END
