// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get readerImagePreview => '查看图片';

  @override
  String readerFootnote(String number) {
    return '脚注 $number';
  }

  @override
  String get localBookContents => '全书目录';

  @override
  String get localNavigationCover => '封面';

  @override
  String get localNavigationTitlePage => '扉页';

  @override
  String get localNavigationCredits => '制作信息';

  @override
  String get localNavigationSynopsis => '简介';

  @override
  String get localNavigationAuthor => '作者介绍';

  @override
  String get localNavigationIllustrator => '画师介绍';

  @override
  String get localNavigationIllustrations => '彩插';

  @override
  String get localNavigationContents => '目录';

  @override
  String get localNavigationPreface => '前言';

  @override
  String get localNavigationDedication => '献辞';

  @override
  String get readerLocateChapter => '定位当前章节';

  @override
  String get articleContents => '卷内目录';

  @override
  String get articleContentsEmpty => '暂无卷内目录，可切换至分卷目录。';

  @override
  String get volumesTitle => '分卷目录';

  @override
  String get volumesLoad => '加载目录';

  @override
  String get volumesDescription => '选择卷册或章节开始阅读。';

  @override
  String get discoverTagline => '下一本，读什么？';

  @override
  String get offlineEnvironment => '离线演示 · 仅含测试书籍';

  @override
  String get historyTitle => '阅读历史';

  @override
  String get historyClear => '清除此书阅读记录';

  @override
  String get chapterFallback => '原章节已不在目录中，已打开相邻章节。';

  @override
  String get historyEmpty => '暂无阅读记录。';

  @override
  String get shelfTitle => '书架';

  @override
  String get noSources => '暂无可用书源，已保存书籍仍保留在书架。';

  @override
  String get discoverEmpty => '暂无推荐内容。';

  @override
  String get importTitle => '导入书籍';

  @override
  String get importPending => 'TXT / EPUB 导入及通过其他应用打开已纳入规划，仍在开发中。';

  @override
  String get discoverUnsupported => '该书源不提供推荐，请使用搜索查找小说。';

  @override
  String get discoverTitle => '发现';

  @override
  String get shelfEmpty => '书架暂无书籍。';

  @override
  String get shelfLayout => '切换书架布局';

  @override
  String get nextChapter => '下一章';

  @override
  String get previousChapter => '上一章';

  @override
  String get catalogUnnamedVolume => '未命名卷';

  @override
  String get catalogStale => '已保存的目录可能不是最新内容。';

  @override
  String get catalogEmpty => '暂无章节。';

  @override
  String get detailRefresh => '刷新详情';

  @override
  String get detailStale => '已保存的详情可能不是最新信息。';

  @override
  String get detailStart => '开始阅读';

  @override
  String get detailContinue => '继续阅读';

  @override
  String homeLastRead(String time) {
    return '$time 阅读';
  }

  @override
  String homeYesterdayAt(String time) {
    return '昨天 $time';
  }

  @override
  String get detailAddShelf => '加入书架';

  @override
  String get detailRemoveShelf => '移出书架';

  @override
  String get shelfDelete => '删除';

  @override
  String get onlineRemoveTitle => '移出书架？';

  @override
  String get onlineRemoveConfirm => '移出书架';

  @override
  String get localDeleteBook => '删除本地书籍';

  @override
  String get onlineRemoveMessage => '将同时清除这本书的缓存、阅读进度和书签。\n再次阅读时将从头开始。';

  @override
  String get onlineBookRemoved => '已移出书架';

  @override
  String get onlineRemovePartial => '缓存已清除，但未能移出书架。';

  @override
  String get bookDeleteAndRemove => '移除所选';

  @override
  String get bookBatchMixedAction => '删除并移出';

  @override
  String get detailActionsPending => '暂不可用的阅读和书架操作仍在开发中。';

  @override
  String get detailSynopsis => '简介';

  @override
  String get detailOnShelf => '已在书架';

  @override
  String get detailShowMore => '展开';

  @override
  String get detailShowLess => '收起';

  @override
  String get detailNoSynopsis => '暂无简介。';

  @override
  String get detailCover => '书籍封面';

  @override
  String get detailStatusUnknown => '连载状态未知';

  @override
  String get detailStatusOngoing => '连载中';

  @override
  String get detailStatusCompleted => '已完结';

  @override
  String get detailStatusHiatus => '暂停连载';

  @override
  String get searchKeyword => '书名或关键词';

  @override
  String get searchInitial => '最近搜索会显示在这里';

  @override
  String get searchRecent => '最近搜索';

  @override
  String get searchClearHistory => '清空';

  @override
  String get searchClearHistoryBody => '将清除这台设备上的所有最近搜索记录。';

  @override
  String get searchClearHistoryConfirm => '清空历史';

  @override
  String get searchClearHistoryTitle => '清空搜索历史？';

  @override
  String get searchHistoryReadError => '无法读取最近搜索。';

  @override
  String get searchHistoryWriteError => '最近搜索的更改未保存，请重试。';

  @override
  String searchRemoveQuery(String query) {
    return '从最近搜索中移除“$query”';
  }

  @override
  String get searchResults => '搜索结果';

  @override
  String searchLoaded(int count) {
    return '已加载 $count 本';
  }

  @override
  String get searchNoResults => '没有找到小说，试试其他关键词。';

  @override
  String get searchNoMore => '已显示全部结果';

  @override
  String get searchDraftNotice => '关键词已修改，点击搜索以更新结果。';

  @override
  String searchResultsFor(String query) {
    return '“$query”的搜索结果';
  }

  @override
  String get devSearchTitle => '离线搜索';

  @override
  String get devSearchHint => '搜索“a”可体验分页并查看离线小说详情。';

  @override
  String get readerImageNotCached => '插图未缓存';

  @override
  String get readerImageLoadFailed => '插图加载失败';

  @override
  String get readerImageInvalid => '无法显示此图片';

  @override
  String get readerNotCached => '未缓存';

  @override
  String get readerPaused => '阅读已暂停';

  @override
  String get readerRemoved => '书籍已移出书架';

  @override
  String get readerRemovedDetails => '这本书的缓存、阅读进度和书签已清除。';

  @override
  String get readerImagePlaceholder => '插图';

  @override
  String get readerAudioPlay => '播放音频';

  @override
  String get readerAudioPause => '暂停音频';

  @override
  String get readerAudioUnavailable => '此音频不可用';

  @override
  String get readerAudioFailed => '音频播放失败，点按重试';

  @override
  String get hideReaderControls => '隐藏阅读操作栏';

  @override
  String get showReaderControls => '显示阅读操作栏';

  @override
  String get readerExperimentAction => '视口实验';

  @override
  String get accessRestrictedMessage => '此内容的访问受到限制。';

  @override
  String detailChapterCount(int count) {
    return '共 $count 章';
  }

  @override
  String detailEntryCount(int count) {
    return '共 $count 项';
  }

  @override
  String detailCurrentChapter(String title) {
    return '上次读到：$title';
  }

  @override
  String get catalogTitle => '目录';

  @override
  String get catalogRefresh => '刷新目录';

  @override
  String catalogLastFetched(String time) {
    return '上次获取：$time';
  }

  @override
  String get loadMoreAction => '加载更多';

  @override
  String get openReaderAction => '打开阅读器';

  @override
  String get pagedReading => '左右翻页';

  @override
  String get scrollReading => '上下滚动';

  @override
  String get appTitle => 'Shiori';

  @override
  String get appClosing => '正在关闭 Shiori…';

  @override
  String get backAction => '返回';

  @override
  String get connectionFailureMessage => '无法连接，请检查网络后重试。';

  @override
  String get databaseFailureMessage => '无法读写本地数据，操作未完成。';

  @override
  String get featurePending => '此功能尚在开发中。';

  @override
  String get loading => '正在加载…';

  @override
  String get loadingSettings => '正在读取设置';

  @override
  String get notFoundMessage => '未找到这项内容。';

  @override
  String get novelDetailsTitle => '小说详情';

  @override
  String get parseFailureMessage => '无法读取书源返回的内容。';

  @override
  String get rateLimitedMessage => '请求过于频繁，请稍后再试。';

  @override
  String get readCacheAction => '读取缓存';

  @override
  String get readerTitle => '阅读';

  @override
  String get readingFeaturesPending => '阅读功能正在准备中。';

  @override
  String get libraryReload => '重新加载';

  @override
  String get shelfLoadFailed => '暂时无法加载书架';

  @override
  String get localBooksLoadFailed => '暂时无法加载本地书籍';

  @override
  String get libraryRefreshFailed => '更新失败，仍显示上次的内容。';

  @override
  String get importViewDetails => '查看详情';

  @override
  String get offlineEmptyTitle => '暂无离线内容';

  @override
  String get offlineEmptyHint => '阅读在线书籍时，已缓存的章节会显示在这里。';

  @override
  String retryCountdown(int seconds) {
    return '重试（$seconds 秒）';
  }

  @override
  String get retryAction => '重试';

  @override
  String get searchTitle => '搜索';

  @override
  String get sessionFailureMessage => '暂时无法访问书源，请稍后重试。';

  @override
  String get sourceUnavailableMessage => '内容服务暂时不可用，请稍后再试。';

  @override
  String get tooLargeMessage => '内容超出当前可处理的大小。';

  @override
  String get unsupportedMessage => '暂不支持此功能。';

  @override
  String get unrecognizedSourceResponseMessage => '书源未能完成这次请求。';

  @override
  String get readerSettings => '阅读设置';

  @override
  String get readerFontSize => '字号';

  @override
  String get readerLineHeight => '行高';

  @override
  String get readerParagraphSpacing => '段间距';

  @override
  String get readerHorizontalPadding => '左右边距';

  @override
  String get readerThemeSystem => '跟随系统';

  @override
  String get readerThemeLight => '浅色';

  @override
  String get readerThemeDark => '深色';

  @override
  String get readerSettingsFailure => '无法读取或保存阅读设置。';

  @override
  String get readerReset => '恢复默认';

  @override
  String get readerProgressNotSaved => '未保存';

  @override
  String get readerProgressSavingPaused => '保存已暂停';

  @override
  String get readerRetrySaveProgress => '重试保存进度';

  @override
  String get readerRetryReadProgress => '重试读取进度';

  @override
  String get readerProgressUnsaved => '阅读进度暂未保存，点按重试。';

  @override
  String get labTitle => '视觉样板';

  @override
  String get labNotice => '离线视觉样板 · 不修改书架数据';

  @override
  String get labShelf => '书架';

  @override
  String get labDetail => '小说详情';

  @override
  String get labReader => '阅读器';

  @override
  String get labContinue => '继续阅读';

  @override
  String get labMyBooks => '我的书架';

  @override
  String get labDiscover => '发现';

  @override
  String get labChapter => '第一章 · 末班列车';

  @override
  String get labProgress => '本章 36%';

  @override
  String get labAuthor => '栞文库编辑室';

  @override
  String get labBook1 => '夏日尽头的车站';

  @override
  String get labBook2 => '寄往月亮的信';

  @override
  String get labBook3 => '雨中的城市';

  @override
  String get labBook4 => '海风起时';

  @override
  String get labLongTitle => '那个夏天，我们追着末班列车来到世界尽头，发现了一封寄给明天的信';

  @override
  String get labSynopsis =>
      '没有名字的车站，每到夏天都会收到一封信。这一次，寄信人却尚未出生。沿着海岸线，少女与少年寻找信中的地址，也寻找那些来不及说出口的约定。';

  @override
  String get labParagraph =>
      '站台上很安静。铁轨的另一边，海面收拢了午后最后的光。她小心地拆开信封，仿佛整个夏天都会从那道窄窄的缝隙里溜走。\n信的开头，写着明天的日期。身后的某个地方，铃声轻轻响了一次。';

  @override
  String get labCatalog => '目录';

  @override
  String get labSave => '加入书架';

  @override
  String get labSaved => '已加入书架';

  @override
  String get labEmpty => '下一段故事，正在等你。';

  @override
  String get labSearch => '去找一本书';

  @override
  String get labImport => '导入文件';

  @override
  String get labNormal => '正常内容';

  @override
  String get labLong => '长标题';

  @override
  String get labMissing => '缺封面';

  @override
  String get labEmptyState => '空状态';

  @override
  String get labLoading => '加载';

  @override
  String get labError => '错误';

  @override
  String get labPreviewAction => '仅为样板，此操作将在对应功能任务接通。';

  @override
  String get labSize => '画布宽度';

  @override
  String get labScale => '文字缩放';

  @override
  String get labNight => '深色';

  @override
  String get labIllustration => '自制几何封面插画';

  @override
  String get labSettings => '阅读设置';

  @override
  String get labFullscreen => '全屏预览';

  @override
  String get readerRestoreNearby => '内容更新，已恢复到附近位置';

  @override
  String get readerRestoreReadFailed => '无法读取已存进度，已暂停保存。点按重试。';

  @override
  String get appAppearance => '应用外观';

  @override
  String get appAppearanceDescription => '阅读器的纸张和明暗模式可单独设置。';

  @override
  String get readerColors => '阅读配色';

  @override
  String get readerPaper => '纸白';

  @override
  String get readerWarm => '暖纸';

  @override
  String get readerNight => '夜间';

  @override
  String get readerPageTurn => '翻页方式';

  @override
  String get readerPageTurnCurl => '仿真';

  @override
  String get readerPageTurnCover => '覆盖';

  @override
  String get readerPageTurnSlide => '平移';

  @override
  String get readerPageTurnNone => '无动画';

  @override
  String get readerControlsHint => '工具栏';

  @override
  String get readerSwipeHint => '也可以左右滑动翻页';

  @override
  String get readerTurnHint => '翻页';

  @override
  String get readerWheelHint => '滚轮翻页';

  @override
  String get readerToggleHint => '显示或隐藏工具栏';

  @override
  String get readerGotIt => '知道了';

  @override
  String get readerPreviousPage => '上一页';

  @override
  String get readerNextPage => '下一页';

  @override
  String readerChapterProgress(String percent) {
    return '本章 $percent%';
  }

  @override
  String get moreActions => '更多';

  @override
  String get readerProgressLabel => '进度';

  @override
  String readerShortcutTooltip(String action, String shortcut) {
    return '$action（$shortcut）';
  }

  @override
  String get shelfGrid => '网格';

  @override
  String get shelfList => '列表';

  @override
  String get homeShelf => '我的书架';

  @override
  String get homeNavigation => '主导航';

  @override
  String get homeSettingsTitle => '设置';

  @override
  String get homeSettingsStorage => '书籍与存储';

  @override
  String get homeSettingsLocalBooksDescription => '管理已导入的书籍';

  @override
  String get homeSettingsOfflineDescription => '管理已缓存的阅读内容';

  @override
  String get allChapters => '全部章节';

  @override
  String get onlineSource => '在线书源';

  @override
  String get shelfDetails => '详情';

  @override
  String get shelfRemove => '移除';

  @override
  String shelfBookCount(int count) {
    return '$count 本';
  }

  @override
  String get launchTagline => '故事，即将继续';

  @override
  String get launchLoading => '正在准备书架…';

  @override
  String get cacheTitle => '离线内容';

  @override
  String cacheTextSize(String size) {
    return '正文与资料 $size';
  }

  @override
  String cacheImageSize(String size) {
    return '图片 $size';
  }

  @override
  String get cacheUntitled => '未命名书籍';

  @override
  String get cacheRefresh => '刷新';

  @override
  String get cacheOfflineHint =>
      '已缓存的章节可以离线阅读。未缓存的插图需要联网才能加载。\n\n为释放空间，应用可能会自动清理缓存。';

  @override
  String cacheChapterStatus(int saved, int total) {
    return '插图已缓存 $saved/$total';
  }

  @override
  String get cacheStored => '缓存占用';

  @override
  String get cacheBooks => '可离线阅读';

  @override
  String cacheCounts(int books, int chapters) {
    return '$books 本 · $chapters 章';
  }

  @override
  String get cacheAbout => '缓存说明';

  @override
  String get cacheTextOnly => '仅缓存正文';

  @override
  String get cacheAllImages => '插图已全部缓存';

  @override
  String get cacheNoImages => '无插图';

  @override
  String cacheChapterCount(int chapters) {
    return '$chapters 章';
  }

  @override
  String get cacheNoChapters => '仅缓存资料，暂无离线正文';

  @override
  String get cacheClearAll => '清除全部缓存';

  @override
  String get cacheEmpty => '还没有缓存的正文';

  @override
  String get cacheClearTitle => '清除全部缓存？';

  @override
  String get cacheClearBookTitle => '清除此书缓存？';

  @override
  String get cacheUnnamedBook => '这本书';

  @override
  String cacheClearBookCount(int chapters) {
    return '$chapters 个离线章节';
  }

  @override
  String cacheClearAllCount(int books, int chapters) {
    return '$books 本书 · $chapters 个离线章节';
  }

  @override
  String get cacheClearAllExplanation =>
      '将清除所有在线书籍的正文、目录、资料和图片缓存。\n再次阅读可能需要联网。\n\n本地书籍、书架、阅读进度和书签不受影响。';

  @override
  String get cacheClearExplanation => '清除后，再次阅读可能需要联网。\n书架、阅读进度和书签都会保留。';

  @override
  String get cacheBookCleared => '已清除此书缓存';

  @override
  String get cacheAllCleared => '已清除全部缓存';

  @override
  String get cacheClearBook => '清除此书缓存';

  @override
  String get cacheCancel => '取消';

  @override
  String get cacheClear => '清除缓存';

  @override
  String get prefetchTitle => '阅读缓存';

  @override
  String get prefetchSettings => '缓存设置';

  @override
  String get prefetchGlobal => '这两项设置适用于所有在线书籍。';

  @override
  String get prefetchCurrent => '缓存当前章节插图';

  @override
  String get prefetchNext => '提前缓存后续章节';

  @override
  String get prefetchChoose => '提前缓存章节';

  @override
  String get prefetchAutomatic => '自动';

  @override
  String get prefetchFollow => '自动缓存下一章';

  @override
  String get prefetchManual => '手动指定';

  @override
  String get prefetchManualPick => '手动选择章节';

  @override
  String get prefetchNone => '本章关闭';

  @override
  String get prefetchAutoTarget => '自动缓存';

  @override
  String get prefetchWaiting => '即将提前缓存下一章';

  @override
  String get prefetchNoNext => '已是最后一章';

  @override
  String get prefetchOrderPending => '等待读取目录';

  @override
  String get prefetchAutoHint => '自动缓存下一章正文和前 4 张插图。';

  @override
  String get prefetchManualHint => '缓存所选章节的正文和全部插图。';

  @override
  String get prefetchScopeHint => '提前缓存所选章节的正文和全部插图，翻页时仍按目录顺序阅读。';

  @override
  String get prefetchNotice => '将自动缓存下一章正文和前 4 张插图，可能使用流量。';

  @override
  String get prefetchTurnOff => '关闭预缓存';

  @override
  String get prefetchPick => '选择提前缓存章节';

  @override
  String get prefetchReading => '正在阅读';

  @override
  String get prefetchNoTarget => '仅本章不提前缓存';

  @override
  String get prefetchNoOptions => '暂无其他可选章节';

  @override
  String get prefetchUnavailable => '所选章节暂不可用';

  @override
  String get prefetchNextOff => '已关闭提前缓存';

  @override
  String get prefetchOff => '自动缓存已关闭';

  @override
  String get prefetchPause => '暂停';

  @override
  String get prefetchResume => '继续';

  @override
  String get prefetchMore => '继续缓存';

  @override
  String get prefetchIdle => '尚未开始';

  @override
  String get prefetchRunning => '正在缓存';

  @override
  String get prefetchImages => '当前章节插图';

  @override
  String get prefetchTarget => '后续章节';

  @override
  String get prefetchSelected => '所选章节';

  @override
  String get prefetchWithSelected => '当前章节插图和所选章节';

  @override
  String get prefetchBoth => '当前章节插图和后续章节';

  @override
  String get prefetchPaused => '缓存已暂停';

  @override
  String get prefetchBudget => '已达到本次缓存上限';

  @override
  String get prefetchPartial => '部分内容未能缓存';

  @override
  String prefetchFailures(int count) {
    return '$count 项缓存失败';
  }

  @override
  String get prefetchComplete => '本次缓存已完成';

  @override
  String get prefetchSaveFailed => '未能保存选择，请重试';

  @override
  String get cacheFailureMessage => '缓存暂时不可用，内容可能尚未保存到本地。';

  @override
  String get cacheMissMessage => '暂无可用缓存，请联网后再试。';

  @override
  String importReceivedOne(String title) {
    return '已收到《$title》';
  }

  @override
  String importReceivedCount(int count) {
    return '已收到 $count 个文件';
  }

  @override
  String importReceivedTotal(int added, int total) {
    return '新收到 $added 个文件，共 $total 个待导入';
  }

  @override
  String importAlreadyPending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '这 $count 个文件均已在待导入列表中',
      one: '该文件已在待导入列表中',
    );
    return '$_temp0';
  }

  @override
  String importDuplicatesSkipped(int added, int skipped) {
    return '已收到 $added 个文件，跳过 $skipped 个重复文件';
  }

  @override
  String importDeliveryBusy(int count) {
    return '还有 $count 个文件待导入，请先处理。';
  }

  @override
  String get importReceiveUnreadable => '无法读取文件，请重新分享或打开。';

  @override
  String get importReceiveUnsupported => '仅支持 TXT 和 EPUB 文件。';

  @override
  String get importReceiveUncertain => '文件可能已收到，请先查看待导入列表。';

  @override
  String get importReceiveFull => '待导入文件过多，请先处理已有文件。';

  @override
  String get importReview => '查看';

  @override
  String get importCancel => '取消';

  @override
  String get importReceiving => '正在复制文件…';

  @override
  String get importProcessing => '正在导入';

  @override
  String get importFileReading => '正在读取文件…';

  @override
  String get importBookProcessing => '正在处理书籍…';

  @override
  String get importSuccess => '导入完成';

  @override
  String get importShelfHint => '导入后，这本书会加入书架。原文件不受影响。';

  @override
  String get importAddedToShelf => '已添加到书架';

  @override
  String get importPartial => '部分书籍未能导入';

  @override
  String get importFailedTitle => '未能导入';

  @override
  String get importStopping => '正在停止…';

  @override
  String get importDiscarding => '正在清除待导入副本…';

  @override
  String get importHint => '支持 TXT（≤16 MiB）和 EPUB（≤64 MiB）。';

  @override
  String get importChoose => '选择文件';

  @override
  String get importStart => '导入';

  @override
  String get importRetry => '重试';

  @override
  String get importDone => '完成';

  @override
  String get importImportAll => '导入全部';

  @override
  String get importRetryFailed => '重试失败项';

  @override
  String get importResume => '继续导入';

  @override
  String get importStop => '停止导入';

  @override
  String get importStopReceiving => '停止接收';

  @override
  String get importDiscardFiles => '放弃导入';

  @override
  String get importDiscardRemaining => '放弃剩余文件';

  @override
  String importDiscardTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '放弃导入这 $count 个文件？',
      one: '放弃导入这个文件？',
    );
    return '$_temp0';
  }

  @override
  String get importDiscardMessage => '将清除 Shiori 中的待导入副本。原文件和已导入的书籍不会受到影响。';

  @override
  String get importKeepFiles => '继续保留';

  @override
  String get importWaiting => '等待导入';

  @override
  String get importItemImporting => '正在导入';

  @override
  String get importItemImported => '已导入';

  @override
  String get importAlreadyExists => '书籍已存在';

  @override
  String get importItemExisting => '已存在';

  @override
  String get importBooksTitle => '导入书籍';

  @override
  String get importHandleLater => '稍后处理';

  @override
  String importBatchReady(int count) {
    return '$count 个文件';
  }

  @override
  String importBatchProgress(int current, int total) {
    return '正在导入 $current / $total';
  }

  @override
  String get importBatchComplete => '导入完成';

  @override
  String importBatchCreated(int count) {
    return '新增 $count 本';
  }

  @override
  String get importBatchStopped => '导入已停止';

  @override
  String importBatchExisting(int count) {
    return '已存在 $count 本';
  }

  @override
  String importBatchFailed(int count) {
    return '失败 $count 本';
  }

  @override
  String importBatchAllExisting(int count) {
    return '已存在 $count 本，未新增书籍';
  }

  @override
  String importBatchRemaining(int count) {
    return '剩余 $count 本未处理';
  }

  @override
  String get importTooLarge => '文件超过 128 MiB，请选择较小的文件。';

  @override
  String get importBatchLimit => '选择的文件过多或总大小超过批量导入限制，请减少文件后重试。';

  @override
  String get importMultiple => '每次仅支持一个文件，请重新选择。';

  @override
  String get importBusy => '正在接收其他文件，请稍后重试，或先查看待导入文件。';

  @override
  String get importUnsupported => '请选择 TXT 或 EPUB 文件；不支持导入网页链接。';

  @override
  String get importInvalid => '文件为空或内容与格式不符，请检查文件。';

  @override
  String get importParserUnavailable => '此版本无法读取这种格式，文件尚未导入。';

  @override
  String get importStorage => '无法保存文件，请检查可用空间后重试。';

  @override
  String get importCancelled => '导入已取消，书籍未保存。';

  @override
  String get importUnreadable => '无法读取文件，请确认文件仍可访问后重新选择。';

  @override
  String get importEncodingHint => '请选择文字显示正常的一项。';

  @override
  String get importUseText => '使用此显示';

  @override
  String get importEncodingAuto => '自动识别';

  @override
  String get importEncodingInvalid => '无法完整读取文件中的文字。请检查原文件，或将它另存为 UTF-8 文本后重试。';

  @override
  String get importDrm => '这本 EPUB 受加密保护，请改用未加密的版本。';

  @override
  String get importFixedLayout => '暂不支持固定版式 EPUB，请使用流式排版版本。';

  @override
  String get importParseLimit => '书籍文件或内容过大，暂时无法导入。';

  @override
  String get importParseStructureLimit => 'TXT 的段落或章节过多，请分卷后导入。';

  @override
  String get importParseTimeout => '处理这本书耗时过长，已停止导入。可以重试，或分卷后导入。';

  @override
  String localBooksCount(int count) {
    return '$count 本书';
  }

  @override
  String localBooksImportedOn(String date) {
    return '$date 导入';
  }

  @override
  String get localBooksTitle => '本地文件';

  @override
  String get localBooksHint => '管理导入的 EPUB 和 TXT 书籍。';

  @override
  String get localBooksEmpty => '还没有导入本地书籍。';

  @override
  String get localDeleteTitle => '删除本地书籍？';

  @override
  String get localDeleteMessage => '将删除应用内的书籍副本、阅读进度和书签。\n原始文件不受影响。';

  @override
  String get localDeleteConfirm => '删除书籍';

  @override
  String get localDeleted => '已删除本地书籍';

  @override
  String get localCleanupPending => '书籍和进度已移除，剩余文件将在下次启动时清理。';

  @override
  String get localReadNow => '立即阅读';

  @override
  String get appAccentTitle => '主题色';

  @override
  String get appAccentTeal => '青绿';

  @override
  String get appAccentBlueGrey => '蓝灰';

  @override
  String get appAccentWarmBrown => '暖棕';

  @override
  String get appAccentSoftPink => '淡粉';

  @override
  String get readerOpening => '正在打开书籍…';

  @override
  String get readerOpenFailed => '暂时无法打开书籍';

  @override
  String get readerChapterUnavailable => '暂时无法打开章节';

  @override
  String get readerChapterNotCached => '本章尚未缓存';

  @override
  String get readerOfflineHint => '请从目录选择已缓存的章节，或联网后从书架重新打开这本书。';

  @override
  String get readerOfflineReopen => '联网后，请从书架重新打开这本书。';

  @override
  String get readerOfflineTurnFailed => '目标章节尚未缓存，已保留当前页。';

  @override
  String get readerChapterLoadFailed => '暂时无法打开目标章节，已保留当前页面。';

  @override
  String get localReparseAll => '全部重新解析';

  @override
  String get localFilterAll => '全部';

  @override
  String localReparseAllConfirm(int count) {
    return '将依次重新解析全部 $count 本本地书籍，并尽量恢复阅读位置。失败会保留原内容并继续下一本，可随时停止。';
  }

  @override
  String localReparseAllProgress(int current, int total, String title) {
    return '正在解析 $current/$total：$title';
  }

  @override
  String get localReparseStop => '停止重新解析';

  @override
  String localReparseAllSummary(int succeeded, int failed, int remaining) {
    return '成功 $succeeded 本 · 失败 $failed 本 · 未处理 $remaining 本';
  }

  @override
  String localReparseAllApproximate(int count) {
    return '$count 本书恢复到了附近位置，请在继续阅读时检查。';
  }

  @override
  String get localReparse => '重新解析';

  @override
  String get localTextDisplay => '文字显示异常';

  @override
  String get localTextReviewHint => '先预览原文件中的文字，再更新这本书。';

  @override
  String get localTextPreview => '查看文字预览';

  @override
  String get localTextAdvanced => '高级选项';

  @override
  String get localTextDecodeFailure => '无法用当前方式完整读取文字，请检查原文件。';

  @override
  String get localParseTimeout => '处理这本书耗时过长，已停止。原有内容已保留。';

  @override
  String get localReparseTitle => '重新解析书籍？';

  @override
  String get localReparseConfirm => '将重新解析原文件，并尽量保留当前阅读位置。若解析失败或取消，现有内容不会改变。';

  @override
  String get localReparseDone => '重新解析完成，阅读位置已保留。';

  @override
  String get localReparseApproximate => '重新解析完成，已恢复到附近位置，请检查当前内容。';

  @override
  String get localReparseReaderClosed => '这本书正在重新解析。请返回书架后重新打开。';

  @override
  String get readerLinks => '本章注释';

  @override
  String get readerNotesFootnotes => '注释';

  @override
  String get readerNotesLinks => '链接';

  @override
  String get readerLinkHere => '本章内';

  @override
  String get readerLinkElsewhere => '书中其他位置';

  @override
  String get readerPreviousLocation => '返回上一处';

  @override
  String get readerLinkReturn => '返回原位置';

  @override
  String get readerLinkUnavailable => '无法打开此链接。仅支持跳转到书内文档或指定位置。';

  @override
  String get readerLinkDepth => '打开的书内链接过多，请先返回上一处。';

  @override
  String get readerMarginVeryNarrow => '极窄';

  @override
  String get readerMarginNarrow => '窄';

  @override
  String get readerMarginMedium => '适中';

  @override
  String get readerMarginWide => '宽';

  @override
  String get readerMarginVeryWide => '极宽';

  @override
  String get readerFollowSystem => '跟随系统';

  @override
  String get readerFollowSystemHint => '系统为深色时自动切换到夜间';

  @override
  String get readerUndo => '撤销';

  @override
  String readerDecrease(String label) {
    return '减小$label';
  }

  @override
  String readerIncrease(String label) {
    return '增大$label';
  }

  @override
  String get bookFinished => '已读完';

  @override
  String get bookCaughtUp => '已读至最新';

  @override
  String get bookCurrentEnd => '已读至当前末尾';

  @override
  String bookProgressPercent(String percent) {
    return '阅读进度 $percent%';
  }

  @override
  String readerChapterPercent(String percent) {
    return '本章 $percent%';
  }

  @override
  String get readerReadingProgress => '阅读进度';

  @override
  String get readerBookProgress => '全书进度';

  @override
  String get readerBackToShelf => '返回书架';

  @override
  String get readerViewCatalog => '查看目录';

  @override
  String get readerRestart => '重新阅读';

  @override
  String get bookOnline => '在线';

  @override
  String get updateTitle => '关于与更新';

  @override
  String updateInstalled(String version) {
    return '当前版本：$version';
  }

  @override
  String get updateDevelopment => '开发版本不检查正式发布的更新。';

  @override
  String get updateUnsupported => '请通过原来的安装方式更新。使用自签名 IPA 时，请重新签名安装新版。';

  @override
  String get updateInvalidIdentity => '无法确认当前版本信息，暂时无法检查更新。';

  @override
  String get updateAutomatic => '自动检查更新';

  @override
  String get updateAutomaticHint => '下载和安装由你手动开始。';

  @override
  String get updateCheckOnlyAutomaticHint => '发现新版本时提醒。';

  @override
  String get updateManualInstallHint => '请通过原来的签名方式安装新版，例如 AltStore 或其他自签工具。';

  @override
  String get updateOpenReleasePage => '前往发布页';

  @override
  String get updateAboutDescription => '开源轻小说阅读器';

  @override
  String get updateInstalledVersion => '当前版本';

  @override
  String get updateTestFlightHint => '在 TestFlight 中查看和安装新版。';

  @override
  String get updateChannel => '更新渠道';

  @override
  String get updateStable => '正式版';

  @override
  String get updateBeta => '测试版';

  @override
  String get updateChannelHint => '切换渠道不会降级。';

  @override
  String get updateNeverChecked => '尚未检查更新';

  @override
  String updateLastChecked(String time) {
    return '上次检查：$time';
  }

  @override
  String get updateCheck => '检查更新';

  @override
  String get updateCancel => '取消';

  @override
  String get updateChecking => '正在检查…';

  @override
  String get updateNetworkError => '连接失败，请检查网络后重试。';

  @override
  String updateRateLimited(String time) {
    return '请求较多，请在 $time 后重试。';
  }

  @override
  String get updateIncomplete => '发布文件尚不完整，无法确认新版，请稍后重试。';

  @override
  String get updateVerificationError => '更新校验失败，请重新检查更新。';

  @override
  String get updatePackageInvalid => '下载包已失效，请重新下载。';

  @override
  String get updateStorageError => '无法读写更新文件，请检查可用空间和目录权限后重试。';

  @override
  String get updateCancelled => '已取消';

  @override
  String get updateNoUpdate => '当前渠道暂无可用的新版本。';

  @override
  String updateSize(String size) {
    return '下载大小：$size MB';
  }

  @override
  String updateProgress(int percent) {
    return '已下载 $percent%';
  }

  @override
  String get updateDownload => '下载更新';

  @override
  String get updateVerifying => '正在校验更新包…';

  @override
  String get updateDownloaded => '下载完成，已通过校验。可前往发布页查看安装说明。';

  @override
  String get updateExpandNotes => '展开全文';

  @override
  String get updateCollapseNotes => '收起';

  @override
  String get updateLinkCopied => '无法打开浏览器，链接已复制。';

  @override
  String updateAvailable(String version) {
    return '发现新版本 $version';
  }

  @override
  String get updateView => '查看';

  @override
  String get updateInstall => '安装更新';

  @override
  String get updateInstallHint => '安装时 Shiori 将关闭，书架、阅读位置和设置会保留。';

  @override
  String get updateInstallPermission => '请允许 Shiori 安装应用更新。授权后返回此页面，再点击安装更新。';

  @override
  String get updateInstallSettings => '前往授权';

  @override
  String get updateInstalling => '等待系统安装结果，请在系统界面确认或取消。';

  @override
  String get updateInstallCancelled => '已取消安装，下载包已保留，可以重试。';

  @override
  String get updateInstallFailed => '系统未能完成安装。请检查可用空间和安装权限后重试。';

  @override
  String get updateRestartInstall => '重启并更新';

  @override
  String get updateInstallFailedMacOS =>
      '更新未能完成。请重试，或从 GitHub 下载完整应用后替换原来的 Shiori；阅读数据单独保存。';

  @override
  String get updateInstallLocationMacOS =>
      '当前位置无法自动更新。请先退出 Shiori，将完整应用移到用户可写的应用程序文件夹（例如 ~/Applications），再重新打开。';

  @override
  String get updateInstallHintWindows =>
      'Shiori 将关闭、更新程序文件后重新启动。书架、阅读位置和设置会保留。';

  @override
  String get updateRestarting => '正在关闭 Shiori 以安装更新，安装完成后会自动重新启动。';

  @override
  String get updateInstallFailedWindows =>
      '更新未完成。请重试，或从发布页下载完整安装包：安装版运行 EXE，便携版完整解压 ZIP。书架和阅读数据单独保存。';

  @override
  String get updateInstallInstances => '请先关闭其他 Shiori 窗口，然后重试。';

  @override
  String get updateInstallLocation =>
      '当前位置无法自动更新。安装版请从发布页重新安装；便携版请将完整 ZIP 解压到本地磁盘的可写文件夹。';

  @override
  String get updateWorkspaceConflict =>
      '无法安全使用安装位置旁的“.update”文件夹，更新已停止。若其中有旧版未完成的更新或备份，请先完成恢复；也可退出 Shiori，保留并移走该文件夹后手动安装完整新版。不要直接删除其中的文件。';

  @override
  String get updateInstallBusy => '请等待当前操作完成后再安装更新。';

  @override
  String get updateReturnToLibrary => '请先返回书架并完成导入，再打开「关于与更新」。';

  @override
  String get updatePreferencesTitle => '更新设置';

  @override
  String get updateSection => '更新';

  @override
  String get updateStarHint => '喜欢 Shiori？欢迎在 GitHub 点一颗星。';

  @override
  String get updateProject => '项目';

  @override
  String get updateChooseChannel => '选择更新渠道';

  @override
  String get updateStableHint => '只接收正式版更新';

  @override
  String get updateBetaHint => '接收测试版和正式版更新';

  @override
  String get updateNewVersion => '新版本可用';

  @override
  String get updateLicenses => '开源许可证';

  @override
  String get licensesSearchHint => '搜索组件名称';

  @override
  String licensesPackageCount(int count) {
    return '$count 个开源组件';
  }

  @override
  String licensesEntryCount(int count) {
    return '$count 份许可';
  }

  @override
  String get licensesEmpty => '没有匹配的开源组件';

  @override
  String licensesSection(int index, int total) {
    return '许可 $index / $total';
  }

  @override
  String get updateCopyVersion => '复制版本信息';

  @override
  String get updateVersionCopied => '版本信息已复制';

  @override
  String get imageExportSave => '保存原图';

  @override
  String get imageExportSaving => '正在保存图片…';

  @override
  String get imageExportSavedPhotos => '已保存到照片/图库';

  @override
  String get imageExportSavedFile => '已保存到文件';

  @override
  String get imageExportPermissionDenied => '未获得添加照片权限，可在系统设置中允许。';

  @override
  String get imageExportUnsupported => '照片/图库不支持此原始格式，可另存为文件。';

  @override
  String get imageExportAsFile => '另存为文件';

  @override
  String get imageExportInvalidFormat => '无法确认原图格式。保存时请保留原始文件扩展名。';

  @override
  String get imageExportStorageFailure => '图片写入失败，请检查可用空间与保存位置后重试。';

  @override
  String get imageExportSourceUnavailable => '暂时无法读取原图，请确认图片已下载后重试。';

  @override
  String get imageExportExists => '该位置已有同名文件，请重试并选择其他文件名。';

  @override
  String get imageExportUnavailable => '当前无法保存图片，请重试。';

  @override
  String importRemoveFile(String name) {
    return '从待导入列表移除「$name」';
  }

  @override
  String importRemovedFile(String name) {
    return '已移除「$name」';
  }

  @override
  String importRemovedFiles(int count) {
    return '已移除 $count 个文件';
  }

  @override
  String get importRemovalFailed => '部分文件未能移除，已放回列表。请检查后再试。';

  @override
  String importFailedCount(int count) {
    return '$count 个文件导入失败';
  }

  @override
  String importPendingMixed(int count, int failed) {
    return '$count 个文件待处理，其中 $failed 个导入失败';
  }

  @override
  String get importReceiveStopped => '已停止接收文件';

  @override
  String get importStoppedSaved => '已停止导入，待导入文件已保留';

  @override
  String importStopAdded(int count) {
    return '已导入 $count 本';
  }

  @override
  String importStopRemaining(int count) {
    return '剩余 $count 个文件待处理';
  }

  @override
  String get importTxtTooLarge => 'TXT 文件不能超过 16 MiB，请分卷后重新选择。';

  @override
  String get importEpubTooLarge => 'EPUB 文件不能超过 64 MiB，请选择较小的文件。';

  @override
  String importPendingCount(int count) {
    return '$count 个文件待导入';
  }

  @override
  String get importInboxFull =>
      '收件箱已满（64 个文件 / 512 MiB）。请先在 Shiori 导入或放弃部分待处理文件，再重新分享。';

  @override
  String get importPublicationUncertain =>
      '文件可能已收下。请先在 Shiori 检查待导入文件，再决定是否重新分享。';

  @override
  String get importLater => '稍后导入';

  @override
  String get readerChapterProgressLoading => '章节进度加载中';

  @override
  String get readerCurrentDocument => '当前文档';

  @override
  String readerDocumentPercent(String percent) {
    return '当前文档 $percent%';
  }

  @override
  String get bookMultiSelect => '多选';

  @override
  String bookSelectedCount(int count) {
    return '已选 $count 本';
  }

  @override
  String get bookSelectAll => '全选';

  @override
  String get bookDeselectAll => '取消全选';

  @override
  String get bookRemoveSelected => '移除';

  @override
  String get bookDeleteSelected => '删除所选';

  @override
  String bookReparseSelected(int count) {
    return '重新解析（$count 本）';
  }

  @override
  String get bookNoReparse => '仅支持重新解析仍存在的本地 EPUB／TXT 书籍。';

  @override
  String bookReparseAction(int count) {
    return '重新解析（$count）';
  }

  @override
  String bookReparseAvailable(int count) {
    return '其中 $count 本可重新解析';
  }

  @override
  String get bookNoSelection => '请先选择书籍。';

  @override
  String bookReparseSelectedConfirm(int count, int excluded) {
    String _temp0 = intl.Intl.pluralLogic(
      excluded,
      locale: localeName,
      other: '\n另有 $excluded 本不参与重新解析。',
      zero: '',
    );
    return '重新解析所选 $count 本本地书籍，失败时保留原内容。$_temp0';
  }

  @override
  String get bookBatchRemoveTitle => '移除所选书籍';

  @override
  String get bookBatchLocalTitle => '删除本地书籍';

  @override
  String get bookBatchOnlineTitle => '移出书架';

  @override
  String bookBatchRemoveConfirm(int count) {
    return '移除这 $count 本书？';
  }

  @override
  String bookBatchOnline(int count) {
    return '在线书籍 · $count 本';
  }

  @override
  String bookBatchLocal(int count) {
    return '本地书籍 · $count 本';
  }

  @override
  String get bookBatchOnlineNotice => '移出书架，并清除缓存、阅读进度和书签。';

  @override
  String get bookBatchLocalNotice => '删除应用内副本、阅读进度和书签，保留原始文件。';

  @override
  String bookBatchDeleteConfirm(int count) {
    return '删除这 $count 本本地书籍？';
  }

  @override
  String bookBatchUnshelveConfirm(int count) {
    return '将这 $count 本书移出书架？';
  }

  @override
  String bookBatchProgress(int index, int total, String title) {
    return '$index / $total · $title';
  }

  @override
  String bookBatchSummary(
    int success,
    int failed,
    int unprocessed,
    int missing,
    int excluded,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      failed,
      locale: localeName,
      other: '\n失败 $failed 本',
      zero: '',
    );
    String _temp1 = intl.Intl.pluralLogic(
      unprocessed,
      locale: localeName,
      other: '\n未处理 $unprocessed 本',
      zero: '',
    );
    String _temp2 = intl.Intl.pluralLogic(
      missing,
      locale: localeName,
      other: '\n已不存在 $missing 本',
      zero: '',
    );
    String _temp3 = intl.Intl.pluralLogic(
      excluded,
      locale: localeName,
      other: '\n未参与 $excluded 本',
      zero: '',
    );
    return '已完成 $success 本$_temp0$_temp1$_temp2$_temp3';
  }

  @override
  String get bookBatchResults => '批量操作结果';

  @override
  String bookBatchSuccessDetails(int count) {
    return '查看已完成书籍（$count 本）';
  }

  @override
  String get bookBatchRemaining => '失败、未处理及未参与的书籍仍保留选中，可在关闭后继续操作。';

  @override
  String get bookBatchSucceeded => '已完成';

  @override
  String get bookBatchMissing => '已跳过：书籍已不存在';

  @override
  String get bookBatchUnprocessed => '停止后未处理';

  @override
  String get bookBatchInapplicable => '不适用，未重新解析';

  @override
  String bookToggleSelection(String title) {
    return '选择或取消选择《$title》';
  }

  @override
  String get bookReparseCleanupPending => '新内容已保存，残留旧资源将于下次启动时清理。';

  @override
  String get localShowIssues => '查看';

  @override
  String get localShowAll => '显示全部';

  @override
  String localAutoReparseUnfinished(int count) {
    return '$count 本书需要处理';
  }

  @override
  String get localAutoReparseApproximate => '更新后阅读位置可能有偏差';

  @override
  String get localAutoReparseEncoding => '文字编码需要确认';

  @override
  String get localAutoReparseOriginal => '导入的文件已损坏';

  @override
  String get localAutoReparseStorage => '存储空间不足，已暂停更新';

  @override
  String get localAutoReparseWrite => '文件读写失败，等待重试';

  @override
  String get localAutoReparseInterrupted => '上次更新中断，等待重试';

  @override
  String get localAutoReparseTimeout => '解析超时，等待重试';

  @override
  String get localAutoReparseOther => '更新失败，可尝试重新解析';

  @override
  String get readerSearchBook => '搜索本书';

  @override
  String get readerSearchHint => '输入词句';

  @override
  String get readerSearchSubmit => '搜索';

  @override
  String get readerSearchLoading => '正在搜索…';

  @override
  String get readerSearchPaused => '搜索已暂停，仍可查看已找到的结果。';

  @override
  String get readerSearchTooLong => '搜索内容过长，请缩短后重试。';

  @override
  String get readerSearchInvalid => '搜索词不可用，请换一个词句。';

  @override
  String get readerSearchExpired => '书籍已更新或移除，请重新搜索。';

  @override
  String get readerSearchFailed => '搜索未完成，请重新搜索。';

  @override
  String get readerSearchEmpty => '没有找到匹配的内容。';

  @override
  String readerSearchFound(int count) {
    return '已找到 $count 处';
  }

  @override
  String readerSearchTotal(int count) {
    return '共 $count 处';
  }

  @override
  String readerSearchDraft(String query) {
    return '当前结果来自“$query”';
  }

  @override
  String get readerSearchResume => '继续查找';

  @override
  String get readerSearchRetry => '重新搜索';

  @override
  String get readerSearchEnd => '已显示全部结果';

  @override
  String get readerSearchRebuilding => '恢复此处结果';

  @override
  String get readerSearchFootnote => '注释';

  @override
  String get readerSearchReturn => '返回搜索前位置';

  @override
  String get readerSearchDocument => '已打开匹配内容所在文档，此页暂不支持精确定位或高亮。';

  @override
  String get readerSearchClear => '清空搜索';

  @override
  String get readerBookmarkAdd => '添加书签';

  @override
  String get readerBookmarkRemove => '取消书签';

  @override
  String get readerBookmarks => '我的书签';

  @override
  String get bookmarkAdded => '已添加书签';

  @override
  String get bookmarkDeleted => '已删除书签';

  @override
  String get bookmarkRemoved => '已取消书签';

  @override
  String get bookmarkEmpty => '还没有书签，点按顶部工具栏的书签图标即可添加。';

  @override
  String get bookmarkDelete => '删除书签';

  @override
  String get bookmarkPositionUnavailable => '原位置已变化，暂时无法跳转。书签仍保留。';

  @override
  String get bookmarkUnsupported => '当前页面不支持添加书签。';

  @override
  String get bookmarkLoadFailed => '无法读取书签，请关闭后重试。';

  @override
  String get bookmarkSaveFailed => '书签未能保存，请重试。';

  @override
  String get bookmarkOpenFailed => '暂时无法打开书签，请稍后重试。';

  @override
  String get bookmarkChanged => '书签状态已更新，请重试。';

  @override
  String get readerBookmarkReturn => '返回跳转前位置';

  @override
  String get statisticsTitle => '阅读统计';

  @override
  String get statisticsTab => '统计';

  @override
  String get statisticsSettings => '阅读统计设置';

  @override
  String get statisticsManage => '管理记录';

  @override
  String get statisticsNoticeTitle => '已开启阅读统计';

  @override
  String get statisticsNoticeBody => '阅读时长仅保存在本机，可随时暂停或清空。';

  @override
  String get statisticsToday => '今日阅读';

  @override
  String get statisticsLifetime => '累计阅读';

  @override
  String get statisticsDuration => '阅读时长';

  @override
  String get statisticsSeven => '近7天';

  @override
  String get statisticsThirty => '近30天';

  @override
  String get statisticsYear => '近12个月';

  @override
  String statisticsPeriodRead(String range) {
    return '$range共读';
  }

  @override
  String get statisticsDaily => '每日阅读';

  @override
  String get statisticsMonthly => '每月阅读';

  @override
  String get statisticsUnread => '未阅读';

  @override
  String statisticsBookCount(int count) {
    return '$count 本';
  }

  @override
  String get statisticsBooks => '这段时间读过';

  @override
  String statisticsShowAllBooks(int count) {
    return '展开全部（$count 本）';
  }

  @override
  String get statisticsAnonymous => '已移除书籍';

  @override
  String get statisticsAnonymousHint => '仅保留合计时长';

  @override
  String get statisticsMissingBook => '书籍信息暂不可用';

  @override
  String get statisticsLocalOnly => '阅读记录仅保存在这台设备上。';

  @override
  String get statisticsEmpty => '开始阅读后，在这里查看今天的阅读时长。';

  @override
  String get statisticsPeriodEmpty => '这段时间还没有阅读记录。';

  @override
  String get statisticsPaused => '记录已暂停。';

  @override
  String get statisticsEnable => '开启记录';

  @override
  String get statisticsRecording => '记录阅读时长';

  @override
  String get statisticsPauseHint => '已暂停记录，已有统计会保留。';

  @override
  String get statisticsRetention => '移除书籍后，仅保留累计阅读时长。';

  @override
  String get statisticsClear => '清空阅读统计';

  @override
  String get statisticsClearConfirm => '清空阅读统计？';

  @override
  String get statisticsClearAction => '清空统计';

  @override
  String get statisticsClearBody => '将清空全部阅读时长和每本书的阅读统计。\n书架、阅读进度和书签不受影响。';

  @override
  String get statisticsClearEnabled => '清空后将继续记录新的阅读时长。';

  @override
  String get statisticsError => '阅读统计暂不可用，请重试。';

  @override
  String get statisticsUnderMinute => '少于1分钟';

  @override
  String get statisticsMinutesUnit => '分钟';

  @override
  String get statisticsHoursUnit => '小时';

  @override
  String get statisticsChart => '阅读时长图表，可左右调整查看日期和时长';

  @override
  String get statisticsUntilToday => '截至今天';

  @override
  String get statisticsTotal => '合计';

  @override
  String statisticsMinutes(String count) {
    return '$count分钟';
  }

  @override
  String statisticsHours(String count) {
    return '$count小时';
  }

  @override
  String statisticsHoursMinutes(String hours, String minutes) {
    return '$hours小时 $minutes分钟';
  }

  @override
  String get readerTxtBlankLines => 'TXT 空行处理';

  @override
  String get readerTxtBlankLinesMerge => '合并为段间距';

  @override
  String get readerTxtBlankLinesPreserve => '保留原文空行';

  @override
  String get statisticsStarted => '开始记录';

  @override
  String get readerLoadingNextChapter => '正在加载下一章…';

  @override
  String get readerLoadingPreviousChapter => '正在加载上一章…';
}
