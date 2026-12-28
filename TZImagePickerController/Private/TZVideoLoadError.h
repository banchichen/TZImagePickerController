#import "../TZImagePickerController/TZImagePickerController.h"

/// 由控制器持有，释放时自动停止观察。失败通知统一交付到主线程。
@interface TZVideoItemFailureObserver : NSObject
- (instancetype)initWithItem:(AVPlayerItem *)item handler:(void (^)(NSError *error))handler;
@end

static inline UILabel *TZVideoLoadErrorLabel(NSError *error) {
    NSString *key = [TZCommonTools isICloudSyncError:error] ? @"iCloud sync failed" : @"Could not load video. Go back and try again.";
    UILabel *label = [[UILabel alloc] init];
    label.text = [NSBundle tz_localizedStringForKey:key];
    label.textColor = UIColor.whiteColor;
    label.backgroundColor = [UIColor colorWithWhite:0 alpha:0.7];
    label.font = [UIFont systemFontOfSize:14];
    label.numberOfLines = 0;
    label.textAlignment = NSTextAlignmentCenter;
    return label;
}

static inline void TZLayoutVideoLoadError(UILabel *label, CGFloat top) {
    CGFloat width = MAX(0, CGRectGetWidth(label.superview.bounds) - 32);
    CGSize size = [label sizeThatFits:CGSizeMake(width, CGFLOAT_MAX)];
    label.frame = CGRectMake(16, top, width, size.height + 12);
}
