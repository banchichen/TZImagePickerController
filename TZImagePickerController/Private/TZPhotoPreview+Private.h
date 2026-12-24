#import "../TZImagePickerController/TZPhotoPreviewController.h"
#import "../TZImagePickerController/TZPhotoPreviewCell.h"

@interface TZPhotoPreviewController ()
// 网格页只需回滚本次完成操作临时加入的单选项。
@property (nonatomic, copy) void (^tz_finishSelection)(BOOL original, TZAssetModel *automaticModel);
@end

typedef NS_ENUM(NSUInteger, TZPreviewImageState) {
    TZPreviewImageLoading,
    TZPreviewImageSyncing,
    TZPreviewImageReady,
    TZPreviewImageFailed
};

/// 每次配置预览图都有独立的请求，复用同一 cell 或重新请求同一资源也不会混用结果。
@interface TZPreviewImageRequest : NSObject
@property (nonatomic, assign) TZPreviewImageState state;
@property (nonatomic, readonly) BOOL finished;
@property (nonatomic, copy) void (^completion)(TZPreviewImageRequest *request);
@end

@interface TZPhotoPreviewView ()
@property (nonatomic, strong) TZPreviewImageRequest *tz_imageRequest;
@end
