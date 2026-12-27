#import "../TZImagePickerController/TZImageRequestOperation.h"

@interface TZImageRequestOperation (Batch)

/// 在主线程提交到选图页专用队列。成功时按选择顺序返回，失败时取消余下的请求。
+ (void)requestPhotosForAssets:(NSArray<PHAsset *> *)assets
                       onQueue:(NSOperationQueue *)queue
                  scaleToWidth:(CGFloat)width
                       syncing:(void (^)(void))syncing
                     completed:(void (^)(NSArray<UIImage *> *photos, NSArray<NSDictionary *> *infos))completed
                        failed:(void (^)(NSInteger index))failed;

@end
