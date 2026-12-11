import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/http/video.dart';
import 'package:PiliPlus/models/common/rcmd_source.dart';
import 'package:PiliPlus/models/model_video.dart';
import 'package:PiliPlus/pages/common/common_controller.dart'
    show RefreshImplMixin;
import 'package:PiliPlus/pages/common/common_list_controller.dart';
import 'package:PiliPlus/utils/extension/scroll_controller_ext.dart';
import 'package:PiliPlus/utils/storage_pref.dart';

class RcmdController extends CommonListController with RefreshImplMixin {
  late bool enableSaveLastData = Pref.enableSaveLastData;

  /// 可在设置页切换后立即生效，无需重启
  RcmdSource rcmdSource = Pref.rcmdSource;

  /// 每一轮刷新内已经出现过的视频，用于跨页去重和旧内容去重
  final _seen = <Object>{};

  /// 去重标识：优先视频 aid，其次 bvid，最后标题
  static Object _dedupKey(BaseVideoItemModel item) =>
      item.aid ?? item.bvid ?? item.title;

  int? lastRefreshAt;
  late bool savedRcmdTip = Pref.savedRcmdTip;

  @override
  bool get isEnd => false;

  @override
  void onInit() {
    super.onInit();
    page = 0;
    queryData();
  }

  @override
  Future<LoadingState> customGetData() async {
    if (page == 0) {
      _seen.clear();
    }
    final res = await switch (rcmdSource) {
      RcmdSource.app => VideoHttp.rcmdVideoListApp(freshIdx: page),
      // 桌面端：与官方 Windows 客户端一致，每次请求 30 条
      RcmdSource.desktop => VideoHttp.rcmdVideoList(
        freshIdx: page,
        ps: 30,
        desktop: true,
      ),
      RcmdSource.web => VideoHttp.rcmdVideoList(freshIdx: page, ps: 20),
    };
    if (res case Success(:final response)) {
      return Success([
        for (final item in response)
          if (item is BaseVideoItemModel && _seen.add(_dedupKey(item))) item,
      ]);
    }
    return res;
  }

  @override
  bool handleError(String? errMsg) {
    return enableSaveLastData;
  }

  @override
  void handleListResponse(List dataList) {
    if (enableSaveLastData && page == 0) {
      if (loadingState.value case Success(:final response)) {
        if (response != null && response.isNotEmpty) {
          if (savedRcmdTip) {
            lastRefreshAt = dataList.length;
          }
          // 新内容里已经有的视频，不再从旧内容里重复追加
          final old = [
            for (final item in response)
              if (item is! BaseVideoItemModel || !_seen.contains(_dedupKey(item)))
                item,
          ];
          _seen.addAll(old.whereType<BaseVideoItemModel>().map(_dedupKey));
          if (old.length > 200) {
            dataList.addAll(old.take(50));
          } else {
            dataList.addAll(old);
          }
        }
      }
    }
  }

  @override
  Future<void> onRefresh() {
    page = 0;
    isEnd = false;
    return queryData();
  }

  void toTopAndRefresh() {
    scrollController.jumpToTop();
    showRefresh();
  }
}
