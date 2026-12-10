import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import '../core/env.dart';
import '../core/models.dart';
import '../core/storage.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

/// 播放页：video_player 自绘控制条（倍速 / 全屏 / 选集 / 断点续播）
class PlayerPage extends StatefulWidget {
  const PlayerPage({
    super.key,
    required this.title,
    required this.episodes,
    this.vodId = 0,
    this.pic = '',
    this.sourceName = '',
    this.startIndex = 0,
    this.headers = const <String, String>{},
    this.siteApi = '',
  });

  final String title;
  final List<PlayEpisode> episodes;
  final int vodId;
  final String pic;
  final String sourceName;
  final int startIndex;
  final Map<String, String> headers;
  final String siteApi;

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  VideoPlayerController? _vc;
  int _index = 0;
  bool _ready = false;
  bool _full = false;
  bool _showCtrl = true;
  bool _seeking = false;
  double _seekPos = 0;
  String? _err;
  double _speed = 1.0;
  Timer? _hideTimer;
  int _savedPos = -99;

  @override
  void initState() {
    super.initState();
    _index = widget.episodes.isEmpty
        ? 0
        : widget.startIndex.clamp(0, widget.episodes.length - 1).toInt();
    _restoreSpeed();
    _init(_index);
    _armHideTimer();
  }

  Future<void> _restoreSpeed() async {
    final double s = await Store.speed();
    if (!mounted) return;
    setState(() => _speed = s);
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    final int pos = _vc?.value.position.inSeconds ?? 0;
    if (pos > 8) _writeHistory(pos);
    _vc?.removeListener(_onTick);
    _vc?.dispose();
    SystemChrome.setPreferredOrientations(
        <DeviceOrientation>[DeviceOrientation.portraitUp]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  String _cleanErr(String raw) {
    var s = raw.replaceAll(RegExp(r'\r|\n'), ' ');
    if (s.length > 160) s = '${s.substring(0, 160)}…';
    return s;
  }

  Future<void> _init(int index, {bool restore = true}) async {
    final VideoPlayerController? old = _vc;
    _vc = null;
    _ready = false;
    if (mounted) {
      setState(() {
        _index = index;
        _err = null;
      });
    }
    if (old != null) {
      try {
        old.removeListener(_onTick);
        await old.pause();
        await old.dispose();
      } catch (_) {}
    }
    if (!mounted) return;

    final PlayEpisode ep = widget.episodes[index];
    final bool isHls = ep.url.toLowerCase().contains('.m3u8');
    final Map<String, String> hdrs = <String, String>{
      'User-Agent': Env.ua,
      ...widget.headers,
    };
    // m3u8 显式声明 HLS，避免 ExoPlayer 靠 URL 后缀猜错 → 一直加载不出来；
    // 非 m3u8 地址不传 formatHint，交给 ExoPlayer 自动推断
    final VideoPlayerController c = isHls
        ? VideoPlayerController.networkUrl(
            Uri.parse(ep.url),
            formatHint: VideoFormat.hls,
            httpHeaders: hdrs,
          )
        : VideoPlayerController.networkUrl(
            Uri.parse(ep.url),
            httpHeaders: hdrs,
          );
    _vc = c;
    try {
      await c.initialize().timeout(const Duration(seconds: 25));
      if (!mounted || _vc != c) return;
      c.addListener(_onTick);
      await c.setPlaybackSpeed(_speed);
      setState(() => _ready = true);
      if (restore) await _restorePos(ep.url);
      await c.play();
    } on TimeoutException {
      if (!mounted || _vc != c) return;
      setState(() {
        _err = '视频加载超时（25 秒无响应）\n'
            '大概率是这个播放域名你当前网络连不上，点「复制地址」用别的播放器试一下，或换一集/换资源站';
        _ready = false;
      });
    } catch (e) {
      if (!mounted || _vc != c) return;
      setState(() {
        _err = '播放失败：${_cleanErr('$e')}';
        _ready = false;
      });
    }
  }

  Future<void> _copyUrl() async {
    if (widget.episodes.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: widget.episodes[_index].url));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('播放地址已复制，可用外部播放器打开验证'),
        duration: Duration(milliseconds: 1800),
      ),
    );
  }

  Future<void> _restorePos(String url) async {
    final hist = await Store.history();
    final idx = hist.indexWhere(
        (HistoryEntry e) => e.id == widget.vodId && e.url == url);
    if (idx < 0 || !mounted) return;
    final int pos = hist[idx].position;
    final VideoPlayerController? c = _vc;
    if (c == null || pos < 10) return;
    final int total = c.value.duration.inSeconds;
    if (total > 0 && pos >= total - 15) return;
    await c.seekTo(Duration(seconds: pos));
  }

  void _onTick() {
    final VideoPlayerController? c = _vc;
    if (c == null || !mounted) return;
    final VideoPlayerValue v = c.value;
    if (v.hasError && _err == null) {
      setState(() => _err = '播放出错：${_cleanErr(v.errorDescription ?? '未知错误')}');
      return;
    }
    setState(() {});
    _maybeSave();
  }

  void _maybeSave() {
    final VideoPlayerController? c = _vc;
    if (c == null || !_ready || widget.vodId <= 0) return;
    final int pos = c.value.position.inSeconds;
    if ((pos - _savedPos).abs() < 8) return;
    _savedPos = pos;
    _writeHistory(pos);
  }

  void _writeHistory(int pos) {
    if (widget.vodId <= 0 || !_ready) return;
    final PlayEpisode ep = widget.episodes[_index];
    Store.saveHistory(HistoryEntry(
      id: widget.vodId,
      name: widget.title,
      pic: widget.pic,
      episode: ep.name,
      url: ep.url,
      siteApi: widget.siteApi,
      position: pos,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    ));
  }

  void _armHideTimer() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && _showCtrl) setState(() => _showCtrl = false);
    });
  }

  void _toggleCtrl() {
    setState(() => _showCtrl = !_showCtrl);
    if (_showCtrl) _armHideTimer();
  }

  Future<void> _toggleFull() async {
    final bool full = !_full;
    setState(() => _full = full);
    if (full) {
      await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      await SystemChrome.setPreferredOrientations(
          <DeviceOrientation>[DeviceOrientation.portraitUp]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    _armHideTimer();
  }

  Future<void> _togglePlay() async {
    final VideoPlayerController? c = _vc;
    if (c == null || !c.value.isInitialized) return;
    if (c.value.isPlaying) {
      await c.pause();
      setState(() => _showCtrl = true);
      _hideTimer?.cancel();
    } else {
      await c.play();
      _armHideTimer();
    }
    setState(() {});
  }

  Future<void> _pickSpeed() async {
    const List<double> options = <double>[0.5, 0.75, 1.0, 1.25, 1.5, 2.0];
    final double? picked = await showModalBottomSheet<double>(
      context: context,
      backgroundColor: const Color(0xFF15171E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (BuildContext ctx) => SafeArea(
        child: Wrap(
          children: <Widget>[
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 16, 18, 4),
              child: Text('播放速度',
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Colors.white)),
            ),
            for (final double s in options)
              ListTile(
                dense: true,
                title: Text(
                  s == 1.0 ? '正常（1.0x）' : '${s}x',
                  style: TextStyle(
                    fontSize: 13,
                    color: s == _speed ? kAccent : Colors.white70,
                  ),
                ),
                trailing: s == _speed
                    ? const Icon(Icons.check, size: 18, color: kAccent)
                    : null,
                onTap: () => Navigator.of(ctx).pop(s),
              ),
          ],
        ),
      ),
    );
    if (picked != null) {
      setState(() => _speed = picked);
      await Store.setSpeed(picked);
      await _vc?.setPlaybackSpeed(picked);
    }
  }

  Future<void> _pickEpisode() async {
    final int? picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: const Color(0xFF15171E),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (BuildContext ctx) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.55,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
                child: Text(
                  '选集 · ${widget.sourceName}',
                  style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Colors.white),
                ),
              ),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 2.4,
                  ),
                  itemCount: widget.episodes.length,
                  itemBuilder: (BuildContext c2, int i) {
                    final bool sel = i == _index;
                    return GestureDetector(
                      onTap: () => Navigator.of(ctx).pop(i),
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: sel
                              ? kAccent
                              : Colors.white.withOpacity(0.06),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Text(
                          widget.episodes[i].name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: sel ? Colors.white : Colors.white60,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked != null && picked != _index) {
      _savedPos = -99;
      await _init(picked, restore: true);
    }
  }

  String _fmt(Duration d) {
    final int s = d.inSeconds;
    if (s <= 0) return '00:00';
    final int h = s ~/ 3600;
    final int m = (s % 3600) ~/ 60;
    final int sec = s % 60;
    String two(int v) => v.toString().padLeft(2, '0');
    return h > 0 ? '$h:${two(m)}:${two(sec)}' : '${two(m)}:${two(sec)}';
  }

  @override
  Widget build(BuildContext context) {
    if (widget.episodes.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(title: Text(widget.title)),
        body: const EmptyView(text: '这一集没有可用的播放地址，换条线路试试'),
      );
    }
    if (_full) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: _playerArea(context, full: true),
      );
    }
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: const Color(0xFF0E0F13),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(widget.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15, color: Colors.white)),
            Text(
              '${widget.episodes[_index].name} · ${widget.sourceName}',
              style: const TextStyle(fontSize: 11, color: Colors.white38),
            ),
          ],
        ),
      ),
      body: Column(
        children: <Widget>[
          AspectRatio(aspectRatio: 16 / 9, child: _playerArea(context)),
          Expanded(
            child: Container(
              color: const Color(0xFF0E0F13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                    child: Row(
                      children: <Widget>[
                        const Text('选集',
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Colors.white)),
                        const SizedBox(width: 8),
                        Text('共 ${widget.episodes.length} 集',
                            style: const TextStyle(
                                fontSize: 11, color: Colors.white30)),
                      ],
                    ),
                  ),
                  Expanded(
                    child: GridView.builder(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 4,
                        mainAxisSpacing: 9,
                        crossAxisSpacing: 9,
                        childAspectRatio: 2.3,
                      ),
                      itemCount: widget.episodes.length,
                      itemBuilder: (BuildContext c, int i) {
                        final bool sel = i == _index;
                        return GestureDetector(
                          onTap: () {
                            if (i == _index) return;
                            _savedPos = -99;
                            _init(i, restore: true);
                          },
                          child: Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: sel
                                  ? kAccent
                                  : Colors.white.withOpacity(0.06),
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Text(
                              widget.episodes[i].name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: sel ? Colors.white : Colors.white60,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _playerArea(BuildContext context, {bool full = false}) {
    final VideoPlayerController? c = _vc;
    Widget inner;
    if (_err != null) {
      inner = Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.error_outline, color: Colors.white38, size: 34),
              const SizedBox(height: 10),
              Text(
                _err!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: Colors.white54),
              ),
              const SizedBox(height: 14),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 10,
                runSpacing: 8,
                children: <Widget>[
                  OutlinedButton(
                    onPressed: () => _init(_index, restore: true),
                    child: const Text('重试'),
                  ),
                  OutlinedButton(
                    onPressed: _pickEpisode,
                    child: const Text('换一集'),
                  ),
                  OutlinedButton(
                    onPressed: _copyUrl,
                    child: const Text('复制地址'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    } else if (!_ready || c == null) {
      inner = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const SizedBox(
              width: 30,
              height: 30,
              child: CircularProgressIndicator(
                  strokeWidth: 2.4, color: Colors.white54),
            ),
            const SizedBox(height: 12),
            Text(
              widget.episodes[_index].url.toLowerCase().contains('.m3u8')
                  ? '正在加载 HLS 视频…'
                  : '正在加载视频…',
              style: TextStyle(
                  fontSize: 12, color: Colors.white.withOpacity(0.5)),
            ),
          ],
        ),
      );
    } else {
      final double ar = c.value.aspectRatio <= 0 ? 16 / 9 : c.value.aspectRatio;
      inner = Center(
        child: AspectRatio(
          aspectRatio: ar,
          child: VideoPlayer(c),
        ),
      );
    }

    final double durMs = (c?.value.duration.inMilliseconds ?? 0).toDouble();
    final double maxMs = durMs <= 0 ? 1.0 : durMs;
    final double rawPos = _seeking
        ? _seekPos
        : (c?.value.position.inMilliseconds ?? 0).toDouble();
    final double curMs = rawPos.clamp(0.0, maxMs).toDouble();

    return GestureDetector(
      onTap: _toggleCtrl,
      behavior: HitTestBehavior.opaque,
      child: ColoredBox(
        color: Colors.black,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            inner,
            if (_showCtrl && _err == null) ...<Widget>[
              // 中间大播放键
              Center(
                child: GestureDetector(
                  onTap: _togglePlay,
                  child: Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.42),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      (c?.value.isPlaying ?? false)
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 32,
                    ),
                  ),
                ),
              ),
              // 底部控制条
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding: EdgeInsets.fromLTRB(10, 26, 10, full ? 14 : 4),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[
                        Colors.transparent,
                        Colors.black.withOpacity(0.8),
                      ],
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Text(_fmt(c?.value.position ?? Duration.zero),
                              style: const TextStyle(
                                  fontSize: 10.5, color: Colors.white70)),
                          Expanded(
                            child: SliderTheme(
                              data: SliderTheme.of(context).copyWith(
                                trackHeight: 2.4,
                                thumbShape: const RoundSliderThumbShape(
                                    enabledThumbRadius: 6),
                                overlayShape: const RoundSliderOverlayShape(
                                    overlayRadius: 14),
                                activeTrackColor: kAccent,
                                inactiveTrackColor: Colors.white24,
                                thumbColor: Colors.white,
                              ),
                              child: Slider(
                                value: curMs,
                                max: maxMs,
                                onChanged: (double v) {
                                  setState(() {
                                    _seeking = true;
                                    _seekPos = v;
                                  });
                                  _hideTimer?.cancel();
                                },
                                onChangeEnd: (double v) async {
                                  final VideoPlayerController? cc = _vc;
                                  if (cc != null) {
                                    await cc.seekTo(
                                        Duration(milliseconds: v.round()));
                                  }
                                  if (mounted) setState(() => _seeking = false);
                                  _armHideTimer();
                                },
                              ),
                            ),
                          ),
                          Text(_fmt(c?.value.duration ?? Duration.zero),
                              style: const TextStyle(
                                  fontSize: 10.5, color: Colors.white70)),
                        ],
                      ),
                      Row(
                        children: <Widget>[
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              (c?.value.isPlaying ?? false)
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                            onPressed: _togglePlay,
                          ),
                          GestureDetector(
                            onTap: _pickSpeed,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                '${_speed}x',
                                style: const TextStyle(
                                    fontSize: 11, color: Colors.white),
                              ),
                            ),
                          ),
                          const Spacer(),
                          if (c != null &&
                              (c.value.isBuffering ||
                                  c.value.isInitialized == false))
                            const Padding(
                              padding: EdgeInsets.only(right: 8),
                              child: SizedBox(
                                width: 13,
                                height: 13,
                                child: CircularProgressIndicator(
                                    strokeWidth: 1.6, color: Colors.white54),
                              ),
                            ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.list_rounded,
                                color: Colors.white70, size: 20),
                            onPressed: _pickEpisode,
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              _full
                                  ? Icons.fullscreen_exit_rounded
                                  : Icons.fullscreen_rounded,
                              color: Colors.white70,
                              size: 22,
                            ),
                            onPressed: _toggleFull,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              // 顶部返回 + 标题（全屏时）
              if (full)
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  child: SafeArea(
                    bottom: false,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 4),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: <Color>[
                            Colors.transparent,
                            Colors.black.withOpacity(0.6),
                          ],
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          IconButton(
                            icon: const Icon(Icons.arrow_back_ios_new_rounded,
                                color: Colors.white, size: 18),
                            onPressed: _toggleFull,
                          ),
                          Expanded(
                            child: Text(
                              '${widget.title} · ${widget.episodes[_index].name}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 12.5, color: Colors.white70),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
