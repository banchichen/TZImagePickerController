#import "../TZImagePickerController/TZImagePickerController.h"

static inline void TZAfterSyncAlertTransition(UIAlertController *alert, dispatch_block_t action) {
    if (!alert.isBeingDismissed && !alert.isBeingPresented) {
        action();
        return;
    }
    // 关闭动画期间 presentingViewController 仍然存在，转场结束后再决定复用还是新建弹窗。
    id<UIViewControllerTransitionCoordinator> coordinator = alert.transitionCoordinator ?: alert.presentingViewController.transitionCoordinator;
    if (coordinator) {
        [coordinator animateAlongsideTransition:nil completion:^(id<UIViewControllerTransitionCoordinatorContext> context) {
            dispatch_async(dispatch_get_main_queue(), action);
        }];
    } else {
        dispatch_async(dispatch_get_main_queue(), action);
    }
}

static inline void TZDismissSyncAlert(UIAlertController *alert, dispatch_block_t completion) {
    TZAfterSyncAlertTransition(alert, ^{
        if (alert.presentingViewController) {
            [alert dismissViewControllerAnimated:YES completion:completion];
        } else if (completion) {
            completion();
        }
    });
}

static inline void TZShowPhotoLoadError(TZImagePickerController *picker, UIAlertController *alertView, NSInteger index) {
    NSString *title = [NSString stringWithFormat:[NSBundle tz_localizedStringForKey:@"Could not load photo %zd. Try again or change your selection."], index + 1];
    if (alertView.presentingViewController) {
        alertView.title = title;
    } else {
        [picker showAlertWithTitle:title];
    }
}
