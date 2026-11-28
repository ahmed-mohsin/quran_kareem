import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../responsive/screen_type.dart';
import '../../theme/mushaf_theme_colors.dart';

/// باني الصفحة الواحدة داخل المصحف
typedef MushafPageWidgetBuilder =
    Widget Function(
      BuildContext context,
      int pageNumber, {
      required bool isRightPage,
    });

/// متحكم برمجي لتقليب صفحات المصحف (بالأزرار أو اختصارات الكيبورد أو شريط التنقل)
class MushafBookController {
  _MushafBookViewState? _state;

  void _attach(_MushafBookViewState state) => _state = state;
  void _detach(_MushafBookViewState state) {
    if (_state == state) _state = null;
  }

  Future<void> next() async => _state?.animateNext();
  Future<void> previous() async => _state?.animatePrevious();
}

enum _FlipDirection { none, next, previous }

enum _ActiveGestureMode {
  undecided,
  pageFlip,
  pinchZoom,
  diagonalCenterZoom,
  ignoredVertical,
}

/// عارض المصحف التفاعلي المتكيف:
/// - يدعم تقليب الورق ثلاثي الأبعاد (صفحة واحدة أو صفحتين متقابلتين).
/// - يدعم تكبير وتصغير الخط بعجلة الماوس (Mouse Wheel Scroll).
/// - يدعم تكبير وتصغير الخط باللمس: القرص بإصبعين (Pinch) أو السحب من منتصف الشاشة للخارج بالوراب (قطرياً).
class MushafBookView extends StatefulWidget {
  const MushafBookView({
    super.key,
    required this.totalPages,
    required this.currentPage,
    required this.spreadMode,
    required this.onPageChanged,
    required this.pageBuilder,
    this.controller,
    this.spineGap = 2.0,
    this.onCenterTap,
    this.currentFontScale = 1.0,
    this.onFontScaleChanged,
    this.fillAvailableSpace = false,
  });

  final int totalPages;
  final int currentPage;
  final MushafSpreadMode spreadMode;
  final ValueChanged<int> onPageChanged;
  final MushafPageWidgetBuilder pageBuilder;
  final MushafBookController? controller;
  final double spineGap;
  final VoidCallback? onCenterTap;
  final double currentFontScale;
  final ValueChanged<double>? onFontScaleChanged;

  /// ملء كامل المساحة المتاحة بدلاً من الالتزام بنسبة أبعاد الصفحة (وضع ملء الشاشة)
  final bool fillAvailableSpace;

  @override
  State<MushafBookView> createState() => _MushafBookViewState();
}

class _MushafBookViewState extends State<MushafBookView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  _FlipDirection _direction = _FlipDirection.none;
  double _bookWidth = 360.0;
  double _bookHeight = 640.0;

  // حالة الإيماءة الموحدة (تقليب الصفحات مقابل تكبير الخط بالوراب أو القرص)
  _ActiveGestureMode _gestureMode = _ActiveGestureMode.undecided;
  Offset _gestureStartLocal = Offset.zero;
  Offset _lastFocalLocal = Offset.zero;
  double _gestureInitialFontScale = 1.0;
  double _initialDistanceFromCenter = 0.0;
  bool _startedNearCenter = false;

  bool get _isDual => widget.spreadMode == MushafSpreadMode.dualPage;

  int get _currentSpread => (widget.currentPage - 1) ~/ 2;
  int get _maxSpread => (widget.totalPages - 1) ~/ 2;

  bool get _canGoNext => _isDual
      ? _currentSpread < _maxSpread
      : widget.currentPage < widget.totalPages;

  bool get _canGoPrevious =>
      _isDual ? _currentSpread > 0 : widget.currentPage > 1;

  @override
  void initState() {
    super.initState();
    widget.controller?._attach(this);
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
  }

  @override
  void didUpdateWidget(covariant MushafBookView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?._detach(this);
      widget.controller?._attach(this);
    }
    if (oldWidget.spreadMode != widget.spreadMode &&
        _direction != _FlipDirection.none) {
      _animController.stop();
      _animController.value = 0.0;
      _direction = _FlipDirection.none;
    }
  }

  @override
  void dispose() {
    widget.controller?._detach(this);
    _animController.dispose();
    super.dispose();
  }

  Future<void> animateNext() async {
    if (_animController.isAnimating || !_canGoNext) return;
    setState(() => _direction = _FlipDirection.next);
    await _animController.animateTo(
      1.0,
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeInOutCubic,
    );
    _commitFlip(_FlipDirection.next);
  }

  Future<void> animatePrevious() async {
    if (_animController.isAnimating || !_canGoPrevious) return;
    setState(() => _direction = _FlipDirection.previous);
    await _animController.animateTo(
      1.0,
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeInOutCubic,
    );
    _commitFlip(_FlipDirection.previous);
  }

  void _commitFlip(_FlipDirection completedDirection) {
    if (!mounted) return;
    final int targetPage;
    if (_isDual) {
      final targetSpread = completedDirection == _FlipDirection.next
          ? _currentSpread + 1
          : _currentSpread - 1;
      targetPage = (targetSpread * 2 + 1).clamp(1, widget.totalPages);
    } else {
      targetPage = completedDirection == _FlipDirection.next
          ? (widget.currentPage + 1).clamp(1, widget.totalPages)
          : (widget.currentPage - 1).clamp(1, widget.totalPages);
    }

    setState(() {
      _direction = _FlipDirection.none;
      _animController.value = 0.0;
    });
    widget.onPageChanged(targetPage);
  }

  void _cancelFlip() {
    if (!mounted) return;
    setState(() {
      _direction = _FlipDirection.none;
      _animController.value = 0.0;
    });
  }

  // ---------------------------------------------------------------------------
  // التحكم في حجم الخط عبر عجلة الماوس (Mouse Scroll Wheel)
  // ---------------------------------------------------------------------------
  void _handlePointerSignal(PointerSignalEvent event) {
    if (widget.onFontScaleChanged == null) return;

    if (event is PointerScrollEvent) {
      GestureBinding.instance.pointerSignalResolver.register(event, (
        resolvedEvent,
      ) {
        final scrollEvent = resolvedEvent as PointerScrollEvent;
        if (scrollEvent.scrollDelta.dy == 0) return;
        // التمرير للأعلى (dy < 0) يكبّر الخط، وللأسفل (dy > 0) يصغّر الخط
        final stepDelta = scrollEvent.scrollDelta.dy < 0 ? 0.05 : -0.05;
        widget.onFontScaleChanged!(widget.currentFontScale + stepDelta);
      });
    } else if (event is PointerScaleEvent) {
      // دعم القرص على التراك باد في الماك بوك والويب
      widget.onFontScaleChanged!(widget.currentFontScale * event.scale);
    }
  }

  // ---------------------------------------------------------------------------
  // مصنف الإيماءات الذكي:
  // 1) إصبعان (Pinch/Spread) -> تكبير/تصغير الخط
  // 2) سحب من منتصف الشاشة للخارج/الداخل بالوراب (زاوية قطرية) -> تكبير/تصغير الخط
  // 3) سحب أفقي -> تقليب ورق المصحف ثلاثي الأبعاد
  // ---------------------------------------------------------------------------
  void _onScaleStart(ScaleStartDetails details) {
    if (_animController.isAnimating) return;

    _gestureMode = details.pointerCount >= 2
        ? _ActiveGestureMode.pinchZoom
        : _ActiveGestureMode.undecided;
    _gestureStartLocal = details.localFocalPoint;
    _lastFocalLocal = details.localFocalPoint;
    _gestureInitialFontScale = widget.currentFontScale;

    final center = Offset(_bookWidth / 2, _bookHeight / 2);
    _initialDistanceFromCenter = (_gestureStartLocal - center).distance;

    // التحقق مما إذا كانت البداية في المنطقة الوسطى من الشاشة (٢٠٪ إلى ٨٠٪ أفقياً وعمودياً)
    final relX = _bookWidth > 0 ? _gestureStartLocal.dx / _bookWidth : 0.5;
    final relY = _bookHeight > 0 ? _gestureStartLocal.dy / _bookHeight : 0.5;
    _startedNearCenter =
        relX >= 0.20 && relX <= 0.80 && relY >= 0.20 && relY <= 0.80;
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    if (_animController.isAnimating) return;

    // في حال وضع المستخدم إصبعاً ثانياً في أي لحظة -> القرص لتكبير/تصغير الخط
    if (details.pointerCount >= 2 || (details.scale - 1.0).abs() > 0.02) {
      if (_gestureMode == _ActiveGestureMode.pageFlip) {
        _cancelFlip();
      }
      _gestureMode = _ActiveGestureMode.pinchZoom;
      widget.onFontScaleChanged?.call(_gestureInitialFontScale * details.scale);
      _lastFocalLocal = details.localFocalPoint;
      return;
    }

    final totalDelta = details.localFocalPoint - _gestureStartLocal;
    final stepDelta = details.localFocalPoint - _lastFocalLocal;
    _lastFocalLocal = details.localFocalPoint;

    if (_gestureMode == _ActiveGestureMode.undecided) {
      if (totalDelta.distance < 8.0) return;

      final absDx = totalDelta.dx.abs();
      final absDy = totalDelta.dy.abs();

      // السحب بالوراب (قطرياً) من منتصف الشاشة: كلا المركبتين الأفقية والرأسية واضحتان (زاوية ~٢٢° إلى ٦٨°)
      final isDiagonal =
          absDx > 3.0 &&
          absDy > 3.0 &&
          (absDy / absDx) >= 0.40 &&
          (absDy / absDx) <= 2.50;

      if (_startedNearCenter &&
          isDiagonal &&
          widget.onFontScaleChanged != null) {
        _gestureMode = _ActiveGestureMode.diagonalCenterZoom;
      } else if (absDx >= absDy * 1.1) {
        _gestureMode = _ActiveGestureMode.pageFlip;
      } else {
        _gestureMode = _ActiveGestureMode.ignoredVertical;
      }
    }

    if (_gestureMode == _ActiveGestureMode.diagonalCenterZoom) {
      final center = Offset(_bookWidth / 2, _bookHeight / 2);
      final currentDist = (details.localFocalPoint - center).distance;
      final radialDelta = currentDist - _initialDistanceFromCenter;
      final referenceRadius = math.max(
        140.0,
        math.min(_bookWidth, _bookHeight) * 0.42,
      );
      // السحب من المنتصف للخارج (radialDelta > 0) يزيد حجم الخط، وللداخل ينقصه
      final newScale =
          _gestureInitialFontScale + (radialDelta / referenceRadius) * 0.65;
      widget.onFontScaleChanged?.call(newScale);
      return;
    }

    if (_gestureMode == _ActiveGestureMode.pageFlip) {
      final dx = stepDelta.dx;
      if (dx == 0) return;

      if (_direction == _FlipDirection.none) {
        if (dx > 0 && _canGoNext) {
          setState(() => _direction = _FlipDirection.next);
        } else if (dx < 0 && _canGoPrevious) {
          setState(() => _direction = _FlipDirection.previous);
        } else {
          return;
        }
      }

      final dragSpan = (_bookWidth * (_isDual ? 0.72 : 0.82)).clamp(
        180.0,
        900.0,
      );
      final signedDelta = _direction == _FlipDirection.next ? dx : -dx;
      final nextValue = (_animController.value + signedDelta / dragSpan).clamp(
        0.0,
        1.0,
      );
      _animController.value = nextValue;
    }
  }

  Future<void> _onScaleEnd(ScaleEndDetails details) async {
    final endedMode = _gestureMode;
    _gestureMode = _ActiveGestureMode.undecided;

    if (endedMode != _ActiveGestureMode.pageFlip ||
        _direction == _FlipDirection.none) {
      return;
    }

    final velocityX = details.velocity.pixelsPerSecond.dx;
    final progress = _animController.value;

    final bool shouldComplete;
    if (_direction == _FlipDirection.next) {
      shouldComplete = velocityX > 360 || (velocityX > -220 && progress > 0.28);
    } else {
      shouldComplete = velocityX < -360 || (velocityX < 220 && progress > 0.28);
    }

    final activeDirection = _direction;
    if (shouldComplete) {
      final remainingMs = ((1.0 - progress) * 420).round().clamp(140, 420);
      await _animController.animateTo(
        1.0,
        duration: Duration(milliseconds: remainingMs),
        curve: Curves.easeOutCubic,
      );
      _commitFlip(activeDirection);
    } else {
      final remainingMs = (progress * 320).round().clamp(120, 320);
      await _animController.animateTo(
        0.0,
        duration: Duration(milliseconds: remainingMs),
        curve: Curves.easeOutCubic,
      );
      _cancelFlip();
    }
  }

  void _handleTapUp(TapUpDetails details, double totalWidth) {
    if (_animController.isAnimating || _direction != _FlipDirection.none) {
      return;
    }
    final localX = details.localPosition.dx;
    final edgeZone = (totalWidth * 0.16).clamp(44.0, 110.0);

    if (localX <= edgeZone) {
      animateNext();
    } else if (localX >= totalWidth - edgeZone) {
      animatePrevious();
    } else {
      widget.onCenterTap?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableW = constraints.maxWidth;
        final availableH = constraints.maxHeight;

        const singlePageAspect = 0.69;
        final targetAspect = _isDual
            ? (singlePageAspect * 2) +
                  (widget.spineGap / math.max(availableH, 1))
            : singlePageAspect;

        double bookW = availableW;
        double bookH = bookW / targetAspect;
        if (bookH > availableH) {
          bookH = availableH;
          bookW = bookH * targetAspect;
        }
        if (widget.fillAvailableSpace || (!_isDual && availableW < 600)) {
          bookW = availableW;
          bookH = availableH;
        }

        _bookWidth = bookW;
        _bookHeight = bookH;

        return Center(
          child: Listener(
            onPointerSignal: _handlePointerSignal,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onScaleStart: _onScaleStart,
              onScaleUpdate: _onScaleUpdate,
              onScaleEnd: _onScaleEnd,
              onTapUp: (details) => _handleTapUp(details, bookW),
              child: SizedBox(
                width: bookW,
                height: bookH,
                child: AnimatedBuilder(
                  animation: _animController,
                  builder: (context, _) {
                    return _isDual
                        ? _buildDualPageBook(context, bookW, bookH)
                        : _buildSinglePageBook(context, bookW, bookH);
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // ===========================================================================
  // 1. وضع الصفحة الواحدة (الموبايل والشاشات الصغيرة) - تقليب ثلاثي الأبعاد
  // ===========================================================================
  Widget _buildSinglePageBook(
    BuildContext context,
    double width,
    double height,
  ) {
    final mushafColors = MushafThemeColors.of(context);
    final progress = _animController.value;

    if (_direction == _FlipDirection.none || progress == 0.0) {
      return _BookShellDecoration(
        isDual: false,
        child: _SinglePageSpineOverlay(
          child: widget.pageBuilder(
            context,
            widget.currentPage,
            isRightPage: widget.currentPage.isOdd,
          ),
        ),
      );
    }

    final bool isNext = _direction == _FlipDirection.next;
    final int bottomPage = isNext ? widget.currentPage + 1 : widget.currentPage;
    final int turningPage = isNext
        ? widget.currentPage
        : widget.currentPage - 1;

    final double liftT = isNext ? progress : (1.0 - progress);
    final double angle = -liftT * (math.pi * 0.54);

    final transform = Matrix4.identity()
      ..setEntry(3, 2, 0.0011)
      ..rotateY(angle);

    return _BookShellDecoration(
      isDual: false,
      child: Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          _SinglePageSpineOverlay(
            child: widget.pageBuilder(
              context,
              bottomPage,
              isRightPage: bottomPage.isOdd,
            ),
          ),
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerRight,
                  end: Alignment.centerLeft,
                  colors: [
                    mushafColors.spineShadowColor.withValues(
                      alpha: (1.0 - liftT) * 0.42,
                    ),
                    Colors.black.withValues(alpha: (1.0 - liftT) * 0.16),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.45, 1.0],
                ),
              ),
            ),
          ),
          Transform(
            alignment: Alignment.centerRight,
            transform: transform,
            child: DecoratedBox(
              decoration: BoxDecoration(
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: (math.sin(liftT * math.pi) * 0.32).clamp(
                        0.0,
                        0.35,
                      ),
                    ),
                    blurRadius: 24,
                    offset: Offset(-12 * liftT, 4),
                  ),
                ],
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _SinglePageSpineOverlay(
                    child: widget.pageBuilder(
                      context,
                      turningPage,
                      isRightPage: turningPage.isOdd,
                    ),
                  ),
                  IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [
                            Colors.white.withValues(alpha: liftT * 0.10),
                            Colors.transparent,
                            Colors.black.withValues(alpha: liftT * 0.22),
                          ],
                          stops: const [0.0, 0.45, 1.0],
                        ),
                      ),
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

  // ===========================================================================
  // 2. وضع الصفحتين المتقابلتين (الماك بوك، التابلت، الويب، والقابل للطي)
  // ===========================================================================
  Widget _buildDualPageBook(BuildContext context, double width, double height) {
    final gap = widget.spineGap;
    final shellInset = gap > 6 ? 0.0 : 4.0;
    final innerWidth = math.max(0.0, width - (shellInset * 2));
    final innerHeight = math.max(0.0, height - (shellInset * 2));
    final pageWidth = math.max(0.0, (innerWidth - gap) / 2);

    final int rightPageCurrent = _currentSpread * 2 + 1;
    final int leftPageCurrent = _currentSpread * 2 + 2;

    if (_direction == _FlipDirection.none || _animController.value == 0.0) {
      return _BookShellDecoration(
        isDual: true,
        spineGap: gap,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            children: [
              Expanded(
                child: _SpreadPageSlot(
                  isRightSide: false,
                  child: _buildSafePage(
                    context,
                    leftPageCurrent,
                    isRightPage: false,
                  ),
                ),
              ),
              SizedBox(
                width: gap,
                height: innerHeight,
                child: const _CenterSpineBar(),
              ),
              Expanded(
                child: _SpreadPageSlot(
                  isRightSide: true,
                  child: _buildSafePage(
                    context,
                    rightPageCurrent,
                    isRightPage: true,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final int fromSpread = _direction == _FlipDirection.next
        ? _currentSpread
        : _currentSpread - 1;
    final double t = _direction == _FlipDirection.next
        ? _animController.value
        : (1.0 - _animController.value);

    final int baseRightPage = fromSpread * 2 + 1;
    final int leafFrontLeftPage = fromSpread * 2 + 2;
    final int leafBackRightPage = (fromSpread + 1) * 2 + 1;
    final int baseLeftPage = (fromSpread + 1) * 2 + 2;

    final bool inFirstHalf = t <= 0.5;
    final double shadowIntensity = math.sin(t * math.pi);

    return _BookShellDecoration(
      isDual: true,
      spineGap: gap,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Row(
              children: [
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _SpreadPageSlot(
                        isRightSide: false,
                        child: _buildSafePage(
                          context,
                          baseLeftPage,
                          isRightPage: false,
                        ),
                      ),
                      if (inFirstHalf)
                        IgnorePointer(
                          child: ColoredBox(
                            color: Colors.black.withValues(
                              alpha: (1.0 - (t * 2)) * 0.24,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                SizedBox(
                  width: gap,
                  height: innerHeight,
                  child: const _CenterSpineBar(),
                ),
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _SpreadPageSlot(
                        isRightSide: true,
                        child: _buildSafePage(
                          context,
                          baseRightPage,
                          isRightPage: true,
                        ),
                      ),
                      if (!inFirstHalf)
                        IgnorePointer(
                          child: ColoredBox(
                            color: Colors.black.withValues(
                              alpha: ((t - 0.5) * 2) * 0.24,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            if (inFirstHalf)
              Positioned(
                left: 0,
                top: 0,
                width: pageWidth,
                height: innerHeight,
                child: Transform(
                  alignment: Alignment.centerRight,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.00095)
                    ..rotateY(-t * math.pi),
                  child: _TurningLeafSurface(
                    shadowIntensity: shadowIntensity,
                    isLeftHalf: true,
                    child: _SpreadPageSlot(
                      isRightSide: false,
                      child: _buildSafePage(
                        context,
                        leafFrontLeftPage,
                        isRightPage: false,
                      ),
                    ),
                  ),
                ),
              )
            else
              Positioned(
                left: pageWidth + gap,
                top: 0,
                width: pageWidth,
                height: innerHeight,
                child: Transform(
                  alignment: Alignment.centerLeft,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.00095)
                    ..rotateY((1.0 - t) * math.pi),
                  child: _TurningLeafSurface(
                    shadowIntensity: shadowIntensity,
                    isLeftHalf: false,
                    child: _SpreadPageSlot(
                      isRightSide: true,
                      child: _buildSafePage(
                        context,
                        leafBackRightPage,
                        isRightPage: true,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSafePage(
    BuildContext context,
    int pageNumber, {
    required bool isRightPage,
  }) {
    if (pageNumber < 1 || pageNumber > widget.totalPages) {
      final colors = MushafThemeColors.of(context);
      return ColoredBox(color: colors.paperSecondaryBackground);
    }
    return Directionality(
      textDirection: TextDirection.rtl,
      child: widget.pageBuilder(context, pageNumber, isRightPage: isRightPage),
    );
  }
}

class _BookShellDecoration extends StatelessWidget {
  const _BookShellDecoration({
    required this.isDual,
    required this.child,
    this.spineGap = 0,
  });

  final bool isDual;
  final double spineGap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mushafColors = MushafThemeColors.of(context);
    final isWideHinge = spineGap > 6;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: isWideHinge ? Colors.transparent : mushafColors.frameBorder,
        borderRadius: BorderRadius.circular(isDual ? 14 : 10),
        boxShadow: isWideHinge
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.22),
                  blurRadius: 28,
                  offset: const Offset(0, 12),
                ),
                BoxShadow(
                  color: mushafColors.ornamentGold.withValues(alpha: 0.08),
                  blurRadius: 6,
                  spreadRadius: 1,
                ),
              ],
      ),
      child: Padding(
        padding: EdgeInsets.all(isWideHinge ? 0 : (isDual ? 4.0 : 2.0)),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(isDual ? 10 : 8),
          clipBehavior: Clip.none,
          child: child,
        ),
      ),
    );
  }
}

class _SinglePageSpineOverlay extends StatelessWidget {
  const _SinglePageSpineOverlay({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mushafColors = MushafThemeColors.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerRight,
                end: Alignment.centerLeft,
                colors: [
                  mushafColors.spineShadowColor.withValues(alpha: 0.26),
                  Colors.transparent,
                ],
                stops: const [0.0, 0.06],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SpreadPageSlot extends StatelessWidget {
  const _SpreadPageSlot({required this.isRightSide, required this.child});

  final bool isRightSide;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mushafColors = MushafThemeColors.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.horizontal(
        right: isRightSide ? const Radius.circular(8) : Radius.zero,
        left: !isRightSide ? const Radius.circular(8) : Radius.zero,
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          child,
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: isRightSide
                      ? Alignment.centerLeft
                      : Alignment.centerRight,
                  end: isRightSide
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  colors: [
                    mushafColors.spineShadowColor.withValues(alpha: 0.34),
                    mushafColors.spineShadowColor.withValues(alpha: 0.08),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.04, 0.14],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CenterSpineBar extends StatelessWidget {
  const _CenterSpineBar();

  @override
  Widget build(BuildContext context) {
    final mushafColors = MushafThemeColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            mushafColors.spineShadowColor,
            mushafColors.frameBorder.withValues(alpha: 0.5),
            mushafColors.spineShadowColor,
          ],
        ),
      ),
    );
  }
}

class _TurningLeafSurface extends StatelessWidget {
  const _TurningLeafSurface({
    required this.shadowIntensity,
    required this.isLeftHalf,
    required this.child,
  });

  final double shadowIntensity;
  final bool isLeftHalf;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: (shadowIntensity * 0.34).clamp(0.0, 0.36),
            ),
            blurRadius: 26,
            offset: Offset(isLeftHalf ? -10 : 10, 6),
          ),
        ],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          child,
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: isLeftHalf
                      ? Alignment.centerLeft
                      : Alignment.centerRight,
                  end: isLeftHalf
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  colors: [
                    Colors.white.withValues(alpha: shadowIntensity * 0.09),
                    Colors.transparent,
                    Colors.black.withValues(alpha: shadowIntensity * 0.18),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
