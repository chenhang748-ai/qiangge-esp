// 强哥 · 三角洲行动 骨骼透视 —— 面板（App 内 UI）
//
// 说明：dfs_kernel.m / dfs_esp.m / dfs_draw.m 通过 #import 合进 main.m 这一个
// 编译单元，所以不用改 Terminus.xcodeproj 的源文件列表。

#import "dfs_ui.h"
#import "dfs_config.h"
#import "dfs_kernel.h"
#import "dfs_esp.h"
#import "dfs_draw.h"
#import "krw.h"

#import "dfs_kernel.m"
#import "dfs_esp.m"
#import "dfs_draw.m"

@implementation DFSCheatViewController {
    DFSESPView *_espView;
    UITextView *_log;
    UITextField *_baseField;
    UIButton *_autoButton;
    NSTimer *_timer;
    BOOL _auto;
    DFSProcRef _target;
    BOOL _hasTarget;
}

- (void)dealloc
{
    [_timer invalidate];
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.blackColor;
    self.title = DFS_PANEL_TITLE;

    _espView = [[DFSESPView alloc] initWithFrame:CGRectZero];
    _espView.translatesAutoresizingMaskIntoConstraints = NO;
    _espView.showSkeleton = YES;
    _espView.showDistance = DFS_ENABLE_DISTANCE ? YES : NO;
    _espView.showNames = DFS_ENABLE_NAMES ? YES : NO;
    _espView.showRadar = DFS_ENABLE_RADAR ? YES : NO;

    _log = [UITextView new];
    _log.translatesAutoresizingMaskIntoConstraints = NO;
    _log.backgroundColor = [UIColor colorWithWhite:0.08 alpha:1.0];
    _log.textColor = UIColor.whiteColor;
    _log.font = [UIFont monospacedSystemFontOfSize:10 weight:UIFontWeightRegular];
    _log.editable = NO;

    _baseField = [UITextField new];
    _baseField.placeholder = @"游戏镜像基址 hex";
    _baseField.textColor = UIColor.whiteColor;
    _baseField.borderStyle = UITextBorderStyleRoundedRect;
    _baseField.autocapitalizationType = UITextAutocapitalizationTypeNone;
    _baseField.autocorrectionType = UITextAutocorrectionTypeNo;
    _baseField.font = [UIFont monospacedSystemFontOfSize:11 weight:UIFontWeightRegular];
    _baseField.translatesAutoresizingMaskIntoConstraints = NO;
    [_baseField.widthAnchor constraintEqualToConstant:130].active = YES;

    UIStackView *row1 = [self rowWithButtons:@[
        [self button:@"关闭" action:@selector(onClose)],
        [self button:@"进程" action:@selector(onProcs)],
        [self button:@"选目标" action:@selector(onSelectTarget)],
        [self button:@"刷新" action:@selector(onRefresh)],
    ]];
    _autoButton = [self button:@"自动:关" action:@selector(onAuto)];
    UIStackView *row2 = [self rowWithButtons:@[
        _autoButton,
        [self button:@"演示" action:@selector(onDemo)],
        [self button:@"设基址" action:@selector(onSetBase)],
    ]];
    [row2 addArrangedSubview:_baseField];

    UIStackView *rows = [[UIStackView alloc] initWithArrangedSubviews:@[ row1, row2 ]];
    rows.axis = UILayoutConstraintAxisVertical;
    rows.spacing = 6;
    rows.translatesAutoresizingMaskIntoConstraints = NO;

    [self.view addSubview:rows];
    [self.view addSubview:_espView];
    [self.view addSubview:_log];

    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [rows.topAnchor constraintEqualToAnchor:safe.topAnchor constant:4],
        [rows.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:10],
        [rows.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-10],

        [_espView.topAnchor constraintEqualToAnchor:rows.bottomAnchor constant:4],
        [_espView.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [_espView.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [_espView.bottomAnchor constraintEqualToAnchor:_log.topAnchor],

        [_log.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:8],
        [_log.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-8],
        [_log.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-4],
        [_log.heightAnchor constraintEqualToConstant:150],
    ]];

    [self log:@"强哥骨骼面板  |  目标进程: %s", DFS_TARGET_PROC_NAME];
    [self log:@"krw_ready=%d  target=%d  imageBase=0x%llx",
        DFSKernelIsReady() ? 1 : 0, _hasTarget ? 1 : 0, DFSGameImageBase()];
    [self log:@"先点「进程」看列表 →「选目标」→ 填基址 →「刷新」或「自动」"];
}

- (void)viewDidLayoutSubviews
{
    [super viewDidLayoutSubviews];
    DFSESPSetViewport((float)CGRectGetWidth(_espView.bounds),
                      (float)CGRectGetHeight(_espView.bounds));
}

- (UIButton *)button:(NSString *)title action:(SEL)action
{
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:title forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
    b.backgroundColor = [UIColor colorWithWhite:0.18 alpha:1.0];
    b.layer.cornerRadius = 6;
    b.contentEdgeInsets = UIEdgeInsetsMake(6, 8, 6, 8);
    [b addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return b;
}

- (UIStackView *)rowWithButtons:(NSArray<UIButton *> *)buttons
{
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:buttons];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.spacing = 6;
    row.distribution = UIStackViewDistributionFillEqually;
    return row;
}

// ---------------------------------------------------------------------------
// 日志
// ---------------------------------------------------------------------------

- (void)log:(NSString *)format, ...
{
    va_list args;
    va_start(args, format);
    NSString *line = [[NSString alloc] initWithFormat:format arguments:args];
    va_end(args);
    dispatch_async(dispatch_get_main_queue(), ^{
        self->_log.text = [self->_log.text stringByAppendingFormat:@"%@\n", line];
        [self->_log scrollRangeToVisible:NSMakeRange(self->_log.text.length, 0)];
    });
}

- (void)runBackground:(dispatch_block_t)block
{
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), block);
}

// ---------------------------------------------------------------------------
// KRW 初始化
// ---------------------------------------------------------------------------

- (BOOL)ensureKRW
{
    if (DFSKernelIsReady()) return YES;
    [self log:@"krw 未就绪，正在 krw_init（首次要解 KASLR，可能几十秒）..."];
    __block int status = -999;
    dispatch_semaphore_t sem = dispatch_semaphore_create(0);
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        status = krw_init(^(NSString *line) {
            [self log:@"%@", line];
        });
        dispatch_semaphore_signal(sem);
    });
    dispatch_semaphore_wait(sem, dispatch_time(DISPATCH_TIME_NOW,
                                               (int64_t)(180 * NSEC_PER_SEC)));
    if (status == KRWStatusOK) {
        KRWInfo info = krw_info();
        [self log:@"KRW OK base=0x%llx slide=0x%llx caps=0x%llx",
            info.kernelBase, info.kernelSlide, info.capabilities];
        return YES;
    }
    [self log:@"krw_init 未成功 status=%d err=%@", status, krw_lastError()];
    return NO;
}

// ---------------------------------------------------------------------------
// 按钮
// ---------------------------------------------------------------------------

- (void)onClose
{
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)onProcs
{
    [self runBackground:^{
        if (![self ensureKRW]) return;
        DFSProcRef list[128];
        int n = DFSKListProcs(list, 128);
        [self log:@"allproc 共 %d 个进程：", n];
        for (int i = 0; i < n; i++) {
            BOOL hit = strncmp(list[i].name, DFS_TARGET_PROC_NAME,
                               sizeof(list[i].name) - 1) == 0;
            [self log:@"%@ %5u  %s  proc=0x%llx", hit ? @">" : @" ",
                list[i].pid, list[i].name, list[i].proc];
        }
        [self log:@"如果目标名字不对，改 dfs_config.h 的 DFS_TARGET_PROC_NAME"];
    }];
}

- (void)onSelectTarget
{
    [self runBackground:^{
        if (![self ensureKRW]) return;
        DFSProcRef ref;
        if (DFSKFindProcByName(DFS_TARGET_PROC_NAME, &ref)) {
            self->_target = ref;
            self->_hasTarget = YES;
            DFSESPSetTarget(&ref);
            [self log:@"选中 %s pid=%u proc=0x%llx task=0x%llx",
                ref.name, ref.pid, ref.proc, ref.task];
        } else {
            [self log:@"没找到进程 %s —— 先用「进程」按钮看真实名字",
                DFS_TARGET_PROC_NAME];
        }
    }];
}

- (void)onSetBase
{
    unsigned long long v = 0;
    NSString *s = [_baseField.text stringByTrimmingCharactersInSet:
        NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (s.length > 2 && ([s hasPrefix:@"0x"] || [s hasPrefix:@"0X"]))
        s = [s substringFromIndex:2];
    NSScanner *sc = [NSScanner scannerWithString:s];
    if (![sc scanHexLongLong:&v] || v == 0) {
        [self log:@"基址格式不对，要 16 进制，例如 0x102a00000"];
        return;
    }
    DFSSetGameImageBase((uint64_t)v);
    [self log:@"游戏镜像基址 = 0x%llx", (unsigned long long)v];
    [_baseField resignFirstResponder];
}

- (void)onDemo
{
    DFSESPInjectDemo();
    [self refreshView];
    [self log:@"演示数据：2 个假实体（验证骨骼绘制/雷达）"];
}

- (void)onRefresh
{
    [self runBackground:^{
        [self doReadOnce];
    }];
}

- (void)doReadOnce
{
    if (!self->_hasTarget) {
        [self log:@"未选目标，先点「选目标」"];
        return;
    }
    if (!DFSGameImageBase()) {
        [self log:@"未设游戏镜像基址，先填「游戏镜像基址」再点「设基址」"];
        return;
    }
    int n = DFSESPReadOnce();
    if (n < 0) {
        [self log:@"读取失败：pmap 翻译未通过或读链断裂（iPhone18,2 需先打通跨进程读，见 docs）"];
        return;
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        [self refreshView];
    });
    [self log:@"读到 %d 个实体", n];
}

- (void)refreshView
{
    int n = 0;
    const DFSEntity *e = DFSESPEntities(&n);
    DFSCamera cam = DFSESPLastCamera();
    [_espView refreshWithEntities:e count:n camera:cam hasCamera:DFSESPHasCamera()];
}

- (void)onAuto
{
    _auto = !_auto;
    [_autoButton setTitle:_auto ? @"自动:开" : @"自动:关"
                 forState:UIControlStateNormal];
    [_timer invalidate];
    _timer = nil;
    if (!_auto) return;

    NSTimeInterval interval = 1.0 / (DFS_REFRESH_HZ > 0 ? DFS_REFRESH_HZ : 4);
    _timer = [NSTimer scheduledTimerWithTimeInterval:interval
                                             repeats:YES
                                               block:^(__unused NSTimer *t) {
        [self runBackground:^{
            if (!self->_hasTarget || !DFSGameImageBase()) return;
            // 防封：每轮加随机抖动，别做固定节拍
            uint32_t jitter = arc4random_uniform(DFS_REFRESH_JITTER_MS + 1);
            usleep(jitter * 1000);
            int n = DFSESPReadOnce();
            if (n < 0) return;
            dispatch_async(dispatch_get_main_queue(), ^{
                [self refreshView];
            });
        }];
    }];
}

@end
