//
//  TZVideoPlayerController.m
//  TZImagePickerController
//
//  Created by 谭真 on 16/1/5.
//  Copyright © 2016年 谭真. All rights reserved.
//

#import "TZVideoPlayerController.h"
#import <MediaPlayer/MediaPlayer.h>
#import "UIView+TZLayout.h"
#import "TZImageManager.h"
#import "TZAssetModel.h"
#import "TZImagePickerController.h"
#import "TZPhotoPreviewController.h"
#import "TZVideoCropController.h"
#import "../Private/TZVideoLoadError.h"

static void *TZVideoItemStatusContext = &TZVideoItemStatusContext;

@implementation TZVideoItemFailureObserver {
    AVPlayerItem *_item;
    void (^_handler)(NSError *);
}

- (instancetype)initWithItem:(AVPlayerItem *)item handler:(void (^)(NSError *))handler {
    if ((self = [super init])) {
        _item = item;
        _handler = [handler copy];
        [item addObserver:self forKeyPath:@"status" options:NSKeyValueObservingOptionInitial | NSKeyValueObservingOptionNew context:TZVideoItemStatusContext];
    }
    return self;
}

- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary *)change context:(void *)context {
    if (context != TZVideoItemStatusContext) {
        [super observeValueForKeyPath:keyPath ofObject:object change:change context:context];
        return;
    }
    if ([change[NSKeyValueChangeNewKey] integerValue] == AVPlayerItemStatusFailed) {
        AVPlayerItem *item = object;
        void (^handler)(NSError *) = _handler;
        dispatch_async(dispatch_get_main_queue(), ^{
            handler(item.error);
        });
    }
}

- (void)dealloc {
    [_item removeObserver:self forKeyPath:@"status" context:TZVideoItemStatusContext];
}
@end

typedef NS_ENUM(NSUInteger, TZVideoCoverFallback) {
    TZVideoCoverFallbackNone,
    TZVideoCoverFallbackWaitingForVideo,
    TZVideoCoverFallbackGenerating,
    TZVideoCoverFallbackFailed,
};

@interface TZVideoPlayerController () {
    TZVideoItemFailureObserver *_failureObserver;
    AVPlayer *_player;
    AVPlayerLayer *_playerLayer;
    UIButton *_playButton;
    UIImage *_playButtonNormalImage;
    UIImage *_cover;
    UIImage *_thumbnail;
    TZVideoCoverFallback _fallback;
    BOOL _playerFailed;
    NSError *_coverError;
    AVAssetImageGenerator *_coverGenerator;
    UILabel *_loadErrorLabel;
    UIButton *_closeButton;
    NSString *_outputPath;
    NSString *_errorMsg;
    
    UIView *_toolBar;
    UIButton *_doneButton;
    UIButton *_editButton;
    
    UIStatusBarStyle _originStatusBarStyle;
}
@property (assign, nonatomic) BOOL needShowStatusBar;

@end

#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"

@implementation TZVideoPlayerController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.needShowStatusBar = ![UIApplication sharedApplication].statusBarHidden;
    self.view.backgroundColor = [UIColor blackColor];
    TZImagePickerController *tzImagePickerVc = (TZImagePickerController *)self.navigationController;
    if (tzImagePickerVc) {
        self.navigationItem.title = tzImagePickerVc.previewBtnTitleStr;
    }
    [self configMoviePlayer];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(pausePlayerAndShowNaviBar) name:UIApplicationWillResignActiveNotification object:nil];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    _originStatusBarStyle = [UIApplication sharedApplication].statusBarStyle;
    [UIApplication sharedApplication].statusBarStyle = UIStatusBarStyleLightContent;
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    if (self.needShowStatusBar) {
        [UIApplication sharedApplication].statusBarHidden = NO;
    }
    [UIApplication sharedApplication].statusBarStyle = _originStatusBarStyle;
}

- (TZImageManager *)imageManager {
    return [TZImageManager manager];
}

- (void)configMoviePlayer {
    __weak typeof(self) weakSelf = self;
    [self.imageManager getPhotoWithAsset:_model.asset completion:^(UIImage *photo, NSDictionary *info, BOOL isDegraded) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf receiveCover:photo degraded:isDegraded error:info[PHImageErrorKey]];
        });
    }];
    [self.imageManager getVideoWithAsset:_model.asset completion:^(AVPlayerItem *playerItem, NSDictionary *info) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf configurePlayerWithItem:playerItem error:info[PHImageErrorKey]];
        });
    }];
}

- (void)configurePlayerWithItem:(AVPlayerItem *)item error:(NSError *)error {
    if (_player || _playerFailed) return;
    if (!item || item.status == AVPlayerItemStatusFailed) {
        [self playerDidFailWithError:error ?: item.error];
        return;
    }
    _player = [AVPlayer playerWithPlayerItem:item];
    _playerLayer = [AVPlayerLayer playerLayerWithPlayer:_player];
    _playerLayer.frame = self.view.bounds;
    [self.view.layer addSublayer:_playerLayer];
    __weak typeof(self) weakSelf = self;
    _failureObserver = [[TZVideoItemFailureObserver alloc] initWithItem:item handler:^(NSError *failure) {
        [weakSelf playerDidFailWithError:failure];
    }];
    [self configPlayButton];
    [self configBottomToolBar];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(pausePlayerAndShowNaviBar) name:AVPlayerItemDidPlayToEndTimeNotification object:item];
    [self generateCoverIfNeeded];
}

- (void)playerDidFailWithError:(NSError *)error {
    _playerFailed = YES;
    [_coverGenerator cancelAllCGImageGeneration];
    [self pausePlayerAndShowNaviBar];
    _playButton.enabled = NO;
    [self updateVideoActions];
    [self showLoadError:error];
}

- (void)receiveCover:(UIImage *)photo degraded:(BOOL)degraded error:(NSError *)error {
    if (_playerFailed) return;
    if (degraded) {
        if (!photo || _cover) return;
        if (_fallback == TZVideoCoverFallbackFailed) {
            // 取帧失败后才收到缩略图，仍然可以恢复选择。
            [self setVideoCover:photo];
        } else {
            _thumbnail = photo;
        }
        return;
    }
    // iCloud 数据请求与原始请求可能分别回调。迟到的高清封面仍优先于取帧结果。
    if (photo) {
        [_coverGenerator cancelAllCGImageGeneration];
        [self setVideoCover:photo];
    } else if (_fallback == TZVideoCoverFallbackNone && !_cover) {
        _fallback = TZVideoCoverFallbackWaitingForVideo;
        _coverError = error;
        [self generateCoverIfNeeded];
    }
}

// 封面和播放器并行加载。只有最终封面为空且已取得视频时，才从同一视频异步取帧。
- (void)generateCoverIfNeeded {
    AVPlayerItem *item = _player.currentItem;
    if (_fallback != TZVideoCoverFallbackWaitingForVideo || !item) return;

    _fallback = TZVideoCoverFallbackGenerating;
    __weak typeof(self) weakSelf = self;
    [self generateCoverForItem:item completion:^(UIImage *frame) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        self->_coverGenerator = nil;
        if (self->_cover || self->_playerFailed) return;
        [self setVideoCover:frame ?: self->_thumbnail];
    }];
}

- (void)generateCoverForItem:(AVPlayerItem *)item completion:(void (^)(UIImage *))completion {
    _coverGenerator = [[AVAssetImageGenerator alloc] initWithAsset:item.asset];
    _coverGenerator.appliesPreferredTrackTransform = YES;
    _coverGenerator.videoComposition = item.videoComposition;
    TZImagePickerController *picker = (TZImagePickerController *)self.navigationController;
    CGFloat maxSize = picker.photoWidth > 0 ? picker.photoWidth : 828;
    _coverGenerator.maximumSize = CGSizeMake(maxSize, maxSize);
    [_coverGenerator generateCGImagesAsynchronouslyForTimes:@[[NSValue valueWithCMTime:kCMTimeZero]] completionHandler:^(CMTime requestedTime, CGImageRef image, CMTime actualTime, AVAssetImageGeneratorResult result, NSError *error) {
        UIImage *frame = result == AVAssetImageGeneratorSucceeded && image ? [UIImage imageWithCGImage:image] : nil;
        dispatch_async(dispatch_get_main_queue(), ^{
            completion(frame);
        });
    }];
}

- (void)setVideoCover:(UIImage *)cover {
    _fallback = cover ? TZVideoCoverFallbackNone : TZVideoCoverFallbackFailed;
    _thumbnail = nil;
    _cover = cover;
    [self updateVideoActions];
    if (cover) {
        [_loadErrorLabel removeFromSuperview];
        _loadErrorLabel = nil;
        [_closeButton removeFromSuperview];
        _closeButton = nil;
    } else {
        [self showLoadError:_coverError];
    }
}

- (void)updateVideoActions {
    BOOL enabled = _cover && !_playerFailed && _player.currentItem.status != AVPlayerItemStatusFailed;
    _doneButton.enabled = enabled;
    _editButton.enabled = enabled;
}

- (void)configPlayButton {
    _playButton = [UIButton buttonWithType:UIButtonTypeCustom];
    [_playButton setImage:[UIImage tz_imageNamedFromMyBundle:@"MMVideoPreviewPlay"] forState:UIControlStateNormal];
    [_playButton setImage:[UIImage tz_imageNamedFromMyBundle:@"MMVideoPreviewPlayHL"] forState:UIControlStateHighlighted];
    [_playButton addTarget:self action:@selector(playButtonClick) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_playButton];
}

- (void)configBottomToolBar {
    _toolBar = [[UIView alloc] initWithFrame:CGRectZero];
    CGFloat rgb = 34 / 255.0;
    _toolBar.backgroundColor = [UIColor colorWithRed:rgb green:rgb blue:rgb alpha:0.7];
    
    _doneButton = [UIButton buttonWithType:UIButtonTypeCustom];
    _doneButton.titleLabel.font = [UIFont systemFontOfSize:16];
    [_doneButton addTarget:self action:@selector(doneButtonClick) forControlEvents:UIControlEventTouchUpInside];
    TZImagePickerController *tzImagePickerVc = (TZImagePickerController *)self.navigationController;
    if (tzImagePickerVc) {
        [_doneButton setTitle:tzImagePickerVc.doneBtnTitleStr forState:UIControlStateNormal];
        [_doneButton setTitleColor:tzImagePickerVc.oKButtonTitleColorNormal forState:UIControlStateNormal];
    } else {
        [_doneButton setTitle:[NSBundle tz_localizedStringForKey:@"Done"] forState:UIControlStateNormal];
        [_doneButton setTitleColor:[UIColor colorWithRed:(83/255.0) green:(179/255.0) blue:(17/255.0) alpha:1.0] forState:UIControlStateNormal];
    }
    [_doneButton setTitleColor:tzImagePickerVc.oKButtonTitleColorDisabled forState:UIControlStateDisabled];
    [_toolBar addSubview:_doneButton];
    [self.view addSubview:_toolBar];
    
    if (tzImagePickerVc && tzImagePickerVc.allowEditVideo && roundf(self.model.asset.duration) > 1) {
        _editButton = [UIButton buttonWithType:UIButtonTypeCustom];
        _editButton.titleLabel.font = [UIFont systemFontOfSize:16];
        [_editButton addTarget:self action:@selector(editButtonClick) forControlEvents:UIControlEventTouchUpInside];
        [_editButton setTitle:tzImagePickerVc.editBtnTitleStr forState:UIControlStateNormal];
        [_editButton setTitleColor:tzImagePickerVc.oKButtonTitleColorNormal forState:UIControlStateNormal];
        [_editButton setTitleColor:tzImagePickerVc.oKButtonTitleColorDisabled forState:UIControlStateDisabled];
        [_toolBar addSubview:_editButton];
    }
    
    [self updateVideoActions];
    if (tzImagePickerVc.videoPreviewPageUIConfigBlock) {
        tzImagePickerVc.videoPreviewPageUIConfigBlock(_playButton, _toolBar, _editButton, _doneButton);
    }
}

- (UIStatusBarStyle)preferredStatusBarStyle {
    TZImagePickerController *tzImagePicker = (TZImagePickerController *)self.navigationController;
    if (tzImagePicker && [tzImagePicker isKindOfClass:[TZImagePickerController class]]) {
        return tzImagePicker.statusBarStyle;
    }
    return [super preferredStatusBarStyle];
}

#pragma mark - Layout

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    TZImagePickerController *tzImagePickerVc = (TZImagePickerController *)self.navigationController;
    
    BOOL isFullScreen = self.view.tz_height == [UIScreen mainScreen].bounds.size.height;
    BOOL isRTL = [TZCommonTools tz_isRightToLeftLayout];
    
    CGFloat statusBarHeight = isFullScreen ? [TZCommonTools tz_statusBarHeight] : 0;
    CGFloat statusBarAndNaviBarHeight = statusBarHeight + self.navigationController.navigationBar.tz_height;
    _playerLayer.frame = self.view.bounds;
    if (_loadErrorLabel) {
        TZLayoutVideoLoadError(_loadErrorLabel, statusBarAndNaviBarHeight + 10);
        _closeButton.frame = CGRectMake(16, CGRectGetMaxY(_loadErrorLabel.frame), _loadErrorLabel.tz_width, 44);
    }
    CGFloat toolBarHeight = 44 + [TZCommonTools tz_safeAreaInsets].bottom;
    _toolBar.frame = CGRectMake(0, self.view.tz_height - toolBarHeight, self.view.tz_width, toolBarHeight);
    [_doneButton sizeToFit];
    if (isRTL) {
        _doneButton.frame = CGRectMake(12, 0, MAX(44, _doneButton.tz_width), 44);
    } else {
        _doneButton.frame = CGRectMake(self.view.tz_width - _doneButton.tz_width - 12, 0, MAX(44, _doneButton.tz_width), 44);
    }
    _playButton.frame = CGRectMake(0, statusBarAndNaviBarHeight, self.view.tz_width, self.view.tz_height - statusBarAndNaviBarHeight - toolBarHeight);
    if (tzImagePickerVc.allowEditVideo) {
        [_editButton sizeToFit];
        if (isRTL) {
            _editButton.frame = CGRectMake(self.view.tz_width - _editButton.tz_width - 12, 0, _editButton.tz_width, 44);
        } else {
            _editButton.frame = CGRectMake(12, 0, _editButton.tz_width, 44);
        }
    }
    if (_toolBar && tzImagePickerVc.videoPreviewPageDidLayoutSubviewsBlock) {
        tzImagePickerVc.videoPreviewPageDidLayoutSubviewsBlock(_playButton, _toolBar, _editButton, _doneButton);
    }
}

#pragma mark - Click Event

- (void)playButtonClick {
    CMTime currentTime = _player.currentItem.currentTime;
    CMTime durationTime = _player.currentItem.duration;
    if (_player.rate == 0.0f) {
        [[NSNotificationCenter defaultCenter] postNotificationName:@"TZ_VIDEO_PLAY_NOTIFICATION" object:_player];
        if (currentTime.value == durationTime.value) [_player.currentItem seekToTime:CMTimeMake(0, 1)];
        [_player play];
        [self.navigationController setNavigationBarHidden:YES];
        _toolBar.hidden = YES;
        _playButtonNormalImage = [_playButton imageForState:UIControlStateNormal];
        [_playButton setImage:nil forState:UIControlStateNormal];
        [UIApplication sharedApplication].statusBarHidden = YES;
    } else {
        [self pausePlayerAndShowNaviBar];
    }
}

- (void)editButtonClick {
    TZImagePickerController *imagePickerVc = (TZImagePickerController *)self.navigationController;
    TZVideoCropController *videoCropVc = [[TZVideoCropController alloc] init];
    videoCropVc.model = self.model;
    videoCropVc.modalTransitionStyle = UIModalTransitionStyleCrossDissolve;
    videoCropVc.modalPresentationStyle = UIModalPresentationFullScreen;
    videoCropVc.modalPresentationCapturesStatusBarAppearance = YES;
    videoCropVc.imagePickerVc = imagePickerVc;
    [self presentViewController:videoCropVc animated:YES completion:nil];
}

- (void)doneButtonClick {
    if ([[TZImageManager manager] isAssetCannotBeSelected:_model.asset]) {
        return;
    }
    TZImagePickerController *imagePickerVc = (TZImagePickerController *)self.navigationController;
    if (imagePickerVc.allowEditVideo) {
        [imagePickerVc showProgressHUD];
        [[TZImageManager manager] getVideoOutputPathWithAsset:_model.asset presetName:imagePickerVc.presetName success:^(NSString *outputPath) {
            [imagePickerVc hideProgressHUD];
            self->_outputPath = outputPath;
            [self dismissAndCallDelegateMethod];
        } failure:^(NSString *errorMessage, NSError *error) {
            [imagePickerVc hideProgressHUD];
            self->_errorMsg = errorMessage;
            [self dismissAndCallDelegateMethod];
        }];
    } else {
        [self dismissAndCallDelegateMethod];
    }
}

- (void)dismissAndCallDelegateMethod {
    TZImagePickerController *imagePickerVc = (TZImagePickerController *)self.navigationController;
    if (!imagePickerVc) {
        [self dismissViewControllerAnimated:YES completion:nil];
        return;
    }
    if (imagePickerVc.autoDismiss) {
        [imagePickerVc dismissViewControllerAnimated:YES completion:^{
            [self callDelegateMethod];
        }];
    } else {
        [self callDelegateMethod];
    }
}

- (void)callDelegateMethod {
    TZImagePickerController *imagePickerVc = (TZImagePickerController *)self.navigationController;
    if (imagePickerVc.allowEditVideo) {
        if (_outputPath) {
            if ([imagePickerVc.pickerDelegate respondsToSelector:@selector(imagePickerController:didFinishPickingAndEditingVideo:outputPath:error:)]) {
                [imagePickerVc.pickerDelegate imagePickerController:imagePickerVc didFinishPickingAndEditingVideo:self->_cover outputPath:self->_outputPath error:nil];
            }
            if (imagePickerVc.didFinishPickingAndEditingVideoHandle) {
                imagePickerVc.didFinishPickingAndEditingVideoHandle(self->_cover, self->_outputPath, nil);
            }
        } else {
            if ([imagePickerVc.pickerDelegate respondsToSelector:@selector(imagePickerController:didFinishPickingAndEditingVideo:outputPath:error:)]) {
                [imagePickerVc.pickerDelegate imagePickerController:imagePickerVc didFinishPickingAndEditingVideo:nil outputPath:nil error:self->_errorMsg];
            }
            if (imagePickerVc.didFinishPickingAndEditingVideoHandle) {
                imagePickerVc.didFinishPickingAndEditingVideoHandle(nil, nil, self->_errorMsg);
            }
        }
    } else {
        if ([imagePickerVc.pickerDelegate respondsToSelector:@selector(imagePickerController:didFinishPickingVideo:sourceAssets:)]) {
            [imagePickerVc.pickerDelegate imagePickerController:imagePickerVc didFinishPickingVideo:_cover sourceAssets:_model.asset];
        }
        if (imagePickerVc.didFinishPickingVideoHandle) {
            imagePickerVc.didFinishPickingVideoHandle(_cover,_model.asset);
        }
    }
}

#pragma mark - Notification Method

- (void)pausePlayerAndShowNaviBar {
    [_player pause];
    _toolBar.hidden = NO;
    [self.navigationController setNavigationBarHidden:NO];
    UIImage *normalImage = _playButtonNormalImage ?: [UIImage tz_imageNamedFromMyBundle:@"MMVideoPreviewPlay"];
    [_playButton setImage:normalImage forState:UIControlStateNormal];
    
    if (self.needShowStatusBar) {
        [UIApplication sharedApplication].statusBarHidden = NO;
    }
}

- (void)showLoadError:(NSError *)error {
    [_loadErrorLabel removeFromSuperview];
    _loadErrorLabel = TZVideoLoadErrorLabel(error);
    [self.view addSubview:_loadErrorLabel];
    if (!self.navigationController && !_closeButton) {
        _closeButton = [UIButton buttonWithType:UIButtonTypeSystem];
        [_closeButton setTitle:[NSBundle tz_localizedStringForKey:@"Cancel"] forState:UIControlStateNormal];
        [_closeButton addTarget:self action:@selector(closePreview) forControlEvents:UIControlEventTouchUpInside];
        [self.view addSubview:_closeButton];
    }
    [self.view setNeedsLayout];
}

- (void)closePreview {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)dealloc {
    [_coverGenerator cancelAllCGImageGeneration];
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

#pragma clang diagnostic pop

@end
