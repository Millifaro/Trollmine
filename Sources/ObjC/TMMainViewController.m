#import "TMMainViewController.h"
#import "TMEngine.h"

@interface TMSettingsViewController : UITableViewController
@end

@implementation TMSettingsViewController

- (instancetype)init {
    return [super initWithStyle:UITableViewStyleInsetGrouped];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Настройки";
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Готово"
                                                                              style:UIBarButtonItemStyleDone
                                                                             target:self
                                                                             action:@selector(closeTapped)];
}

- (void)closeTapped {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 3; }

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) return 3;
    if (section == 1) return 5;
    return 2;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section == 0) return @"Устройство";
    if (section == 1) return @"Твики SpringBoard";
    return @"Движок";
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    TMEngine *eng = [TMEngine shared];

    if (indexPath.section == 0) {
        NSArray *titles = @[@"Модель", @"Сборка", @"iOS"];
        NSArray *vals = @[eng.machine, eng.osBuild, eng.iosVersion];
        cell.textLabel.text = titles[indexPath.row];
        cell.detailTextLabel.text = vals[indexPath.row];
    } else if (indexPath.section == 1) {
        NSArray *titles = @[@"5 иконок в доке", @"Скрыть подписи иконок", @"Сетка App Switcher", @"Плавающий док", @"Debug Overlay"];
        cell.textLabel.text = titles[indexPath.row];
        UISwitch *sw = [[UISwitch alloc] init];
        sw.tag = indexPath.row;
        BOOL on = NO;
        switch (indexPath.row) {
            case 0: on = eng.tweakFiveIconDock; break;
            case 1: on = eng.tweakHideLabels; break;
            case 2: on = eng.tweakGridSwitcher; break;
            case 3: on = eng.tweakFloatingDock; break;
            case 4: on = eng.tweakDebugOverlay; break;
        }
        sw.on = on;
        [sw addTarget:self action:@selector(switchChanged:) forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = sw;
    } else {
        NSArray *titles = @[@"KRW", @"Post-Exploit"];
        NSArray *vals = @[@"ANE F2", @"SBX / VFS / RemoteCall"];
        cell.textLabel.text = titles[indexPath.row];
        cell.detailTextLabel.text = vals[indexPath.row];
    }
    return cell;
}

- (void)switchChanged:(UISwitch *)sender {
    TMEngine *eng = [TMEngine shared];
    switch (sender.tag) {
        case 0: eng.tweakFiveIconDock = sender.isOn; break;
        case 1: eng.tweakHideLabels = sender.isOn; break;
        case 2: eng.tweakGridSwitcher = sender.isOn; break;
        case 3: eng.tweakFloatingDock = sender.isOn; break;
        case 4: eng.tweakDebugOverlay = sender.isOn; break;
    }
}

@end

@interface TMMainViewController ()
@property (nonatomic, strong) UIView *menuCard;
@property (nonatomic, strong) UIButton *actionButton;
@property (nonatomic, strong) UIView *logPanel;
@property (nonatomic, strong) UIView *statusDot;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@property (nonatomic, strong) UILabel *stageLabel;
@property (nonatomic, strong) UIButton *closeLogButton;
@property (nonatomic, strong) UITextView *logTextView;
@property (nonatomic, strong) NSMutableArray<NSString *> *logLines;
@end

@implementation TMMainViewController

- (UIStatusBarStyle)preferredStatusBarStyle {
    return UIStatusBarStyleLightContent;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.logLines = [NSMutableArray array];
    [self setupBackground];
    [self setupLayout];
}

- (void)setupBackground {
    UIImageView *bg = [[UIImageView alloc] initWithImage:[UIImage imageNamed:@"Background_Blue"]];
    bg.contentMode = UIViewContentModeScaleAspectFill;
    bg.clipsToBounds = YES;
    bg.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:bg];

    UIVisualEffectView *blur = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterialDark]];
    blur.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:blur];

    UIView *tint = [[UIView alloc] init];
    tint.backgroundColor = [UIColor colorWithRed:4.0/255.0 green:12.0/255.0 blue:28.0/255.0 alpha:0.42];
    tint.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:tint];

    for (UIView *v in @[bg, blur, tint]) {
        [NSLayoutConstraint activateConstraints:@[
            [v.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
            [v.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
            [v.topAnchor constraintEqualToAnchor:self.view.topAnchor],
            [v.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        ]];
    }
}

- (void)setupLayout {
    TMEngine *eng = [TMEngine shared];
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;

    // Header
    UILabel *titleLabel = [[UILabel alloc] init];
    titleLabel.text = @"Trollmine";
    titleLabel.font = [UIFont systemFontOfSize:40 weight:UIFontWeightBold];
    titleLabel.textColor = [UIColor whiteColor];

    UILabel *sub1 = [[UILabel alloc] init];
    sub1.text = [NSString stringWithFormat:@"iOS %@ (%@) • %@", eng.iosVersion, eng.osBuild, eng.machine];
    sub1.font = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
    sub1.textColor = [UIColor colorWithWhite:1.0 alpha:0.82];

    UILabel *sub2 = [[UILabel alloc] init];
    sub2.text = @"ANE F2 • v0.1.0";
    sub2.font = [UIFont systemFontOfSize:13 weight:UIFontWeightRegular];
    sub2.textColor = [UIColor colorWithWhite:1.0 alpha:0.62];

    UIStackView *headerStack = [[UIStackView alloc] initWithArrangedSubviews:@[titleLabel, sub1, sub2]];
    headerStack.axis = UILayoutConstraintAxisVertical;
    headerStack.spacing = 4;
    headerStack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:headerStack];

    // Menu Card
    self.menuCard = [self buildGlassCardWithCornerRadius:16];
    UIColor *menuTint = [UIColor colorWithRed:12.0/255.0 green:37.0/255.0 blue:113.0/255.0 alpha:0.45];
    self.menuCard.backgroundColor = menuTint;
    [self.view addSubview:self.menuCard];

    NSArray *rows = @[
        @{@"icon": @"gearshape", @"title": @"Настройки", @"chevron": @YES, @"sel": @"openSettings"},
        @{@"icon": @"arrow.clockwise", @"title": @"Перезапустить SpringBoard", @"chevron": @NO, @"sel": @"respringTapped"},
        @{@"icon": @"terminal", @"title": @"Лог запуска", @"chevron": @YES, @"sel": @"showLogTapped"},
        @{@"icon": @"arrow.down.app", @"title": @"Установить Sileo", @"chevron": @NO, @"sel": @"installSileoTapped"},
        @{@"icon": @"info.circle", @"title": @"О проекте", @"chevron": @YES, @"sel": @"openAbout"},
    ];

    UIStackView *menuStack = [[UIStackView alloc] init];
    menuStack.axis = UILayoutConstraintAxisVertical;
    menuStack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.menuCard addSubview:menuStack];

    [NSLayoutConstraint activateConstraints:@[
        [menuStack.leadingAnchor constraintEqualToAnchor:self.menuCard.leadingAnchor],
        [menuStack.trailingAnchor constraintEqualToAnchor:self.menuCard.trailingAnchor],
        [menuStack.topAnchor constraintEqualToAnchor:self.menuCard.topAnchor],
        [menuStack.bottomAnchor constraintEqualToAnchor:self.menuCard.bottomAnchor],
    ]];

    [rows enumerateObjectsUsingBlock:^(NSDictionary *item, NSUInteger idx, BOOL *stop) {
        UIButton *btn = [self menuButtonWithIcon:item[@"icon"]
                                           title:item[@"title"]
                                     showChevron:[item[@"chevron"] boolValue]
                                          action:NSSelectorFromString(item[@"sel"])];
        [menuStack addArrangedSubview:btn];
        if (idx + 1 < rows.count) {
            UIView *divWrap = [[UIView alloc] init];
            UIView *div = [[UIView alloc] init];
            div.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.12];
            div.translatesAutoresizingMaskIntoConstraints = NO;
            [divWrap addSubview:div];
            [NSLayoutConstraint activateConstraints:@[
                [div.leadingAnchor constraintEqualToAnchor:divWrap.leadingAnchor constant:16],
                [div.trailingAnchor constraintEqualToAnchor:divWrap.trailingAnchor constant:-16],
                [div.topAnchor constraintEqualToAnchor:divWrap.topAnchor],
                [div.bottomAnchor constraintEqualToAnchor:divWrap.bottomAnchor],
                [div.heightAnchor constraintEqualToConstant:0.5],
            ]];
            [menuStack addArrangedSubview:divWrap];
        }
    }];

    // Main Action Button
    self.actionButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.actionButton.translatesAutoresizingMaskIntoConstraints = NO;
    self.actionButton.backgroundColor = [UIColor colorWithRed:45.0/255.0 green:135.0/255.0 blue:255.0/255.0 alpha:0.45];
    self.actionButton.layer.cornerRadius = 14;
    self.actionButton.layer.cornerCurve = kCACornerCurveContinuous;
    self.actionButton.layer.borderWidth = 0.75;
    self.actionButton.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.22].CGColor;
    [self.actionButton setTitle:@"  Запустить Trollmine" forState:UIControlStateNormal];
    [self.actionButton setImage:[UIImage systemImageNamed:@"bolt.fill"] forState:UIControlStateNormal];
    self.actionButton.tintColor = [UIColor whiteColor];
    self.actionButton.titleLabel.font = [UIFont systemFontOfSize:18 weight:UIFontWeightSemibold];
    [self.actionButton addTarget:self action:@selector(startTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.actionButton];

    // Expanded Log Panel (hidden initially)
    self.logPanel = [self buildGlassCardWithCornerRadius:24];
    self.logPanel.backgroundColor = [UIColor colorWithRed:12.0/255.0 green:37.0/255.0 blue:113.0/255.0 alpha:0.52];
    self.logPanel.hidden = YES;
    self.logPanel.alpha = 0;
    [self.view addSubview:self.logPanel];

    self.statusDot = [[UIView alloc] init];
    self.statusDot.backgroundColor = [UIColor colorWithRed:45.0/255.0 green:135.0/255.0 blue:255.0/255.0 alpha:1.0];
    self.statusDot.layer.cornerRadius = 5;
    self.statusDot.translatesAutoresizingMaskIntoConstraints = NO;

    self.spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    self.spinner.color = [UIColor whiteColor];
    self.spinner.hidesWhenStopped = YES;
    self.spinner.translatesAutoresizingMaskIntoConstraints = NO;

    self.stageLabel = [[UILabel alloc] init];
    self.stageLabel.text = @"Idle";
    self.stageLabel.font = [UIFont systemFontOfSize:20 weight:UIFontWeightBold];
    self.stageLabel.textColor = [UIColor whiteColor];
    self.stageLabel.translatesAutoresizingMaskIntoConstraints = NO;

    self.closeLogButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.closeLogButton setImage:[UIImage systemImageNamed:@"xmark.circle.fill"] forState:UIControlStateNormal];
    self.closeLogButton.tintColor = [UIColor colorWithWhite:1.0 alpha:0.65];
    self.closeLogButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.closeLogButton addTarget:self action:@selector(hideLogTapped) forControlEvents:UIControlEventTouchUpInside];

    self.logTextView = [[UITextView alloc] init];
    self.logTextView.backgroundColor = [UIColor clearColor];
    self.logTextView.editable = NO;
    self.logTextView.font = [UIFont monospacedSystemFontOfSize:13 weight:UIFontWeightRegular];
    self.logTextView.textColor = [UIColor colorWithWhite:1.0 alpha:0.88];
    self.logTextView.text = @"Готов к запуску...";
    self.logTextView.translatesAutoresizingMaskIntoConstraints = NO;

    [self.logPanel addSubview:self.statusDot];
    [self.logPanel addSubview:self.spinner];
    [self.logPanel addSubview:self.stageLabel];
    [self.logPanel addSubview:self.closeLogButton];
    [self.logPanel addSubview:self.logTextView];

    [NSLayoutConstraint activateConstraints:@[
        [headerStack.topAnchor constraintEqualToAnchor:safe.topAnchor constant:24],
        [headerStack.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:26],
        [headerStack.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-26],

        [self.menuCard.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:22],
        [self.menuCard.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-22],
        [self.menuCard.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor constant:28],

        [self.actionButton.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:22],
        [self.actionButton.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-22],
        [self.actionButton.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-24],
        [self.actionButton.heightAnchor constraintEqualToConstant:54],

        [self.logPanel.topAnchor constraintEqualToAnchor:headerStack.bottomAnchor constant:20],
        [self.logPanel.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.logPanel.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.logPanel.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor constant:24],

        [self.statusDot.leadingAnchor constraintEqualToAnchor:self.logPanel.leadingAnchor constant:22],
        [self.statusDot.topAnchor constraintEqualToAnchor:self.logPanel.topAnchor constant:24],
        [self.statusDot.widthAnchor constraintEqualToConstant:10],
        [self.statusDot.heightAnchor constraintEqualToConstant:10],

        [self.spinner.centerXAnchor constraintEqualToAnchor:self.statusDot.centerXAnchor],
        [self.spinner.centerYAnchor constraintEqualToAnchor:self.statusDot.centerYAnchor],

        [self.stageLabel.leadingAnchor constraintEqualToAnchor:self.statusDot.trailingAnchor constant:12],
        [self.stageLabel.centerYAnchor constraintEqualToAnchor:self.statusDot.centerYAnchor],

        [self.closeLogButton.trailingAnchor constraintEqualToAnchor:self.logPanel.trailingAnchor constant:-20],
        [self.closeLogButton.centerYAnchor constraintEqualToAnchor:self.stageLabel.centerYAnchor],

        [self.logTextView.topAnchor constraintEqualToAnchor:self.stageLabel.bottomAnchor constant:12],
        [self.logTextView.leadingAnchor constraintEqualToAnchor:self.logPanel.leadingAnchor constant:18],
        [self.logTextView.trailingAnchor constraintEqualToAnchor:self.logPanel.trailingAnchor constant:-18],
        [self.logTextView.bottomAnchor constraintEqualToAnchor:self.logPanel.bottomAnchor constant:-42],
    ]];
}

- (UIView *)buildGlassCardWithCornerRadius:(CGFloat)radius {
    UIView *card = [[UIView alloc] init];
    card.translatesAutoresizingMaskIntoConstraints = NO;
    card.layer.cornerRadius = radius;
    card.layer.cornerCurve = kCACornerCurveContinuous;
    card.layer.borderWidth = 0.75;
    card.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.14].CGColor;
    card.clipsToBounds = YES;

    UIVisualEffectView *blur = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterialDark]];
    blur.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:blur];
    [NSLayoutConstraint activateConstraints:@[
        [blur.leadingAnchor constraintEqualToAnchor:card.leadingAnchor],
        [blur.trailingAnchor constraintEqualToAnchor:card.trailingAnchor],
        [blur.topAnchor constraintEqualToAnchor:card.topAnchor],
        [blur.bottomAnchor constraintEqualToAnchor:card.bottomAnchor],
    ]];
    return card;
}

- (UIButton *)menuButtonWithIcon:(NSString *)iconName title:(NSString *)title showChevron:(BOOL)chevron action:(SEL)sel {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
    btn.translatesAutoresizingMaskIntoConstraints = NO;
    [btn.heightAnchor constraintEqualToConstant:54].active = YES;
    [btn addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];

    UIImageView *iv = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:iconName]];
    iv.tintColor = [UIColor colorWithWhite:1.0 alpha:0.92];
    iv.contentMode = UIViewContentModeScaleAspectFit;
    iv.translatesAutoresizingMaskIntoConstraints = NO;
    iv.userInteractionEnabled = NO;

    UILabel *lbl = [[UILabel alloc] init];
    lbl.text = title;
    lbl.font = [UIFont systemFontOfSize:17 weight:UIFontWeightMedium];
    lbl.textColor = [UIColor whiteColor];
    lbl.translatesAutoresizingMaskIntoConstraints = NO;
    lbl.userInteractionEnabled = NO;

    [btn addSubview:iv];
    [btn addSubview:lbl];

    [NSLayoutConstraint activateConstraints:@[
        [iv.leadingAnchor constraintEqualToAnchor:btn.leadingAnchor constant:18],
        [iv.centerYAnchor constraintEqualToAnchor:btn.centerYAnchor],
        [iv.widthAnchor constraintEqualToConstant:22],
        [iv.heightAnchor constraintEqualToConstant:22],
        [lbl.leadingAnchor constraintEqualToAnchor:iv.trailingAnchor constant:14],
        [lbl.centerYAnchor constraintEqualToAnchor:btn.centerYAnchor],
    ]];

    if (chevron) {
        UIImageView *chev = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.right"]];
        chev.tintColor = [UIColor colorWithWhite:1.0 alpha:0.55];
        chev.contentMode = UIViewContentModeScaleAspectFit;
        chev.translatesAutoresizingMaskIntoConstraints = NO;
        chev.userInteractionEnabled = NO;
        [btn addSubview:chev];
        [NSLayoutConstraint activateConstraints:@[
            [chev.trailingAnchor constraintEqualToAnchor:btn.trailingAnchor constant:-18],
            [chev.centerYAnchor constraintEqualToAnchor:btn.centerYAnchor],
            [chev.widthAnchor constraintEqualToConstant:12],
            [chev.heightAnchor constraintEqualToConstant:14],
        ]];
    }
    return btn;
}

- (void)setExpanded:(BOOL)expanded {
    if (expanded) {
        self.logPanel.hidden = NO;
        [UIView animateWithDuration:0.28 animations:^{
            self.logPanel.alpha = 1.0;
            self.menuCard.alpha = 0.0;
            self.actionButton.alpha = 0.0;
        }];
    } else {
        [UIView animateWithDuration:0.25 animations:^{
            self.logPanel.alpha = 0.0;
            self.menuCard.alpha = 1.0;
            self.actionButton.alpha = 1.0;
        } completion:^(BOOL finished) {
            self.logPanel.hidden = YES;
        }];
    }
}

- (void)runWithRespringOnly:(BOOL)respringOnly {
    [self.logLines removeAllObjects];
    self.logTextView.text = @"";
    self.stageLabel.text = @"Starting";
    self.statusDot.hidden = YES;
    [self.spinner startAnimating];
    self.closeLogButton.hidden = YES;
    self.actionButton.enabled = NO;
    [self setExpanded:YES];

    [[TMEngine shared] runPipelineWithRespringOnly:respringOnly logBlock:^(NSString *stage, NSString *line) {
        self.stageLabel.text = stage;
        [self.logLines addObject:line];
        self.logTextView.text = [self.logLines componentsJoinedByString:@"\n\n"];
        if (self.logTextView.text.length > 0) {
            [self.logTextView scrollRangeToVisible:NSMakeRange(self.logTextView.text.length - 1, 1)];
        }
    } completion:^(BOOL success, NSString *finalStage) {
        [self.spinner stopAnimating];
        self.statusDot.hidden = NO;
        self.statusDot.backgroundColor = success
            ? [UIColor colorWithRed:45.0/255.0 green:135.0/255.0 blue:255.0/255.0 alpha:1.0]
            : [UIColor systemRedColor];
        self.stageLabel.text = finalStage;
        self.closeLogButton.hidden = NO;
        self.actionButton.enabled = YES;
    }];
}

- (void)startTapped { [self runWithRespringOnly:NO]; }
- (void)respringTapped { [self runWithRespringOnly:YES]; }
- (void)showLogTapped { [self setExpanded:YES]; }
- (void)hideLogTapped { [self setExpanded:NO]; }
- (void)installSileoTapped { [[TMEngine shared] triggerSileoOTAInstall]; }

- (void)openSettings {
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:[[TMSettingsViewController alloc] init]];
    nav.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    [self presentViewController:nav animated:YES completion:nil];
}

- (void)openAbout {
    UIAlertController *ac = [UIAlertController alertControllerWithTitle:@"Trollmine v0.1.0"
                                                                message:@"ANE F2 KRW • SBX • VFS • SpringBoard RemoteCall\narm64e (iOS 27.0–27.2.1)"
                                                         preferredStyle:UIAlertControllerStyleAlert];
    [ac addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:ac animated:YES completion:nil];
}

@end
