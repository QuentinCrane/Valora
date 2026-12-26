part of '../main.dart';

class _ZoomableCover extends StatefulWidget {
  const _ZoomableCover({required this.asset, required this.child});
  final Asset asset;
  final Widget child;
  @override
  State<_ZoomableCover> createState() => _ZoomableCoverState();
}

class _ZoomableCoverState extends State<_ZoomableCover> {
  static const _channel = OptionalMethodChannel('valora/sharedview');
  final _source = GlobalKey();
  bool _opening = false;

  Future<bool> _nativePreview() async {
    if (!Platform.isAndroid) return false;
    try {
      if (await _channel.invokeMethod<bool>('supported') != true || !mounted)
        return false;
      final boundary = _source.currentContext?.findRenderObject();
      if (boundary is! RenderRepaintBoundary ||
          !boundary.attached ||
          !boundary.hasSize)
        return false;
      final image = await boundary.toImage(pixelRatio: 8);
      try {
        final bytes = await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        if (bytes == null ||
            !mounted ||
            !boundary.attached ||
            ModalRoute.isCurrentOf(context) != true)
          return false;
        final ratio = MediaQuery.devicePixelRatioOf(context);
        final origin = boundary.localToGlobal(Offset.zero) * ratio;
        return await _channel.invokeMethod<bool>('open', {
              'x': origin.dx.round(),
              'y': origin.dy.round(),
              'size': (boundary.size.width * ratio).round(),
              'side': image.width,
              'rgba': bytes.buffer.asUint8List(
                bytes.offsetInBytes,
                bytes.lengthInBytes,
              ),
            }) ==
            true;
      } finally {
        image.dispose();
      }
    } on Exception {
      return false;
    }
  }

  Future<void> _open() async {
    if (_opening || ModalRoute.isCurrentOf(context) != true) return;
    _opening = true;
    try {
      final tier = valoraMotionTier(context);
      if (tier == ValoraMotionTier.full && await _nativePreview()) return;
      if (!mounted || ModalRoute.isCurrentOf(context) != true) return;
      final box = _source.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.hasSize) return;
      final origin = box.localToGlobal(Offset.zero) & box.size;
      final asset = widget.asset;
      await showGeneralDialog<void>(
        context: context,
        barrierDismissible: true,
        barrierLabel: MaterialLocalizations.of(context)
            .modalBarrierDismissLabel,
        barrierColor: const Color(0xff101821),
        transitionDuration: valoraMotionDuration(
          context,
          _ValoraMotion.routeEnter,
        ),
        transitionBuilder: (_, animation, secondary, child) =>
            tier == ValoraMotionTier.reduced
            ? FadeTransition(opacity: animation, child: child)
            : child,
        pageBuilder: (panel, animation, secondary) {
          final screen = MediaQuery.sizeOf(panel);
          final side = math.min(screen.shortestSide * .86, 580.0);
          final destination = Rect.fromCenter(
            center: screen.center(Offset.zero),
            width: side,
            height: side,
          );
          return AnimatedBuilder(
            animation: animation,
            child: GestureDetector(
              key: const ValueKey('detail.coverPreview'),
              onTap: () => Navigator.pop(panel),
              child: Material(
                type: MaterialType.transparency,
                child: FittedBox(
                  child: AssetIcon(asset: asset, size: side),
                ),
              ),
            ),
            builder: (context, child) {
              final t = tier == ValoraMotionTier.full
                  ? _ValoraMotion.elastic.transform(animation.value)
                  : 1.0;
              return Stack(
                children: [
                  Positioned.fromRect(
                    rect: Rect.lerp(origin, destination, t)!,
                    child: child!,
                  ),
                ],
              );
            },
          );
        },
      );
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: widget.asset.name,
    child: GestureDetector(
      key: const ValueKey('detail.coverZoom'),
      onTap: _open,
      child: RepaintBoundary(key: _source, child: widget.child),
    ),
  );
}

/// One lazy sliver is laid out at a time. The visible card surfaces and covers
/// use their previous painted bounds until they reach the new layout.
class _HomeAssetLayout extends StatefulWidget {
  final HomeViewMode mode;
  final Widget Function(HomeViewMode mode) sliverBuilder;

  const _HomeAssetLayout({required this.mode, required this.sliverBuilder});

  @override
  State<_HomeAssetLayout> createState() => _HomeAssetLayoutState();
}

class _HomeAssetLayoutState extends State<_HomeAssetLayout>
    with SingleTickerProviderStateMixin {
  final _parts = <_RenderAssetLayoutPart>{};
  late final _progress = AnimationController(vsync: this, value: 1)
    ..addStatusListener(_clearCompletedReflow);
  late final _textOpacity = _progress.drive(
    CurveTween(curve: _ValoraMotion.layoutReveal),
  );
  late HomeViewMode _visibleMode = widget.mode;
  Map<ValoraMotionTag, _AssetLayoutPose> _origins = const {};
  bool _moveGeometry = false;
  ModalRoute<dynamic>? _route;
  Animation<double>? _coveringRoute;
  ScrollPosition? _scroll;
  double _originScroll = 0;
  Size? _screenSize;
  ValoraMotionTier? _tier;

  double get _scrollPixels => _scroll?.hasPixels == true ? _scroll!.pixels : 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The selection is saved in the sort page. Reveal it when home is visible
    // again, including dismissal via the system Back gesture.
    _route = ModalRoute.of(context);
    final coveringRoute = _route?.secondaryAnimation;
    if (coveringRoute != _coveringRoute) {
      _coveringRoute?.removeStatusListener(_onCoveringRouteStatus);
      _coveringRoute = coveringRoute;
      _coveringRoute?.addStatusListener(_onCoveringRouteStatus);
    }
    _scroll = Scrollable.maybeOf(context, axis: Axis.vertical)?.position;
    final tier = valoraMotionTier(context);
    final size = MediaQuery.sizeOf(context);
    if (tier != _tier || (_screenSize != null && _screenSize != size)) {
      _progress.value = 1;
      _moveGeometry = false;
      _origins = const {};
    }
    _tier = tier;
    _screenSize = size;
    _syncLayout();
  }

  @override
  void didUpdateWidget(covariant _HomeAssetLayout oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncLayout();
  }

  void _onCoveringRouteStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && _visibleMode != widget.mode) {
      setState(_syncLayout);
    }
  }

  void _clearCompletedReflow(AnimationStatus status) {
    if (status == AnimationStatus.completed) _origins = const {};
  }

  void _syncLayout() {
    if (_visibleMode == widget.mode ||
        _route?.isCurrent == false ||
        (_coveringRoute?.value ?? 0) > 0) {
      return;
    }
    final origins = <ValoraMotionTag, _AssetLayoutPose>{};
    if (_tier == ValoraMotionTier.full) {
      for (final part in _parts) {
        final pose = part.visiblePose;
        if (pose != null) origins[part.tag] = pose;
      }
    }
    _visibleMode = widget.mode;
    _origins = origins;
    _originScroll = _scrollPixels;
    _moveGeometry = origins.isNotEmpty;
    if (_tier == ValoraMotionTier.off) {
      _progress.value = 1;
    } else {
      _progress.duration = _tier == ValoraMotionTier.full
          ? _ValoraMotion.layout
          : _ValoraMotion.reduced;
      _progress.forward(from: 0);
    }
  }

  _AssetLayoutPose poseFor(ValoraMotionTag tag, _AssetLayoutPose target) {
    if (!_moveGeometry || _progress.isCompleted) return target;
    final progress = _ValoraMotion.elastic.transform(_progress.value);
    final origin = _origins[tag];
    if (origin == null) {
      // An item coming into view has no old position in the viewport.
      return _AssetLayoutPose(
        target.rect.shift(Offset(0, 8 * (1 - progress))),
        target.tilt,
      );
    }
    final scrolled = _scrollPixels - _originScroll;
    return _AssetLayoutPose(
      Rect.lerp(
        origin.rect.shift(Offset(0, -scrolled)),
        target.rect,
        progress,
      )!,
      lerpDouble(origin.tilt, target.tilt, progress)!,
    );
  }

  @override
  void dispose() {
    _coveringRoute?.removeStatusListener(_onCoveringRouteStatus);
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _HomeAssetLayoutScope(
    layout: this,
    moveGeometry: _moveGeometry,
    child: SliverFadeTransition(
      opacity: _moveGeometry ? kAlwaysCompleteAnimation : _progress,
      sliver: widget.sliverBuilder(_visibleMode),
    ),
  );
}

class _HomeAssetLayoutScope extends InheritedWidget {
  final _HomeAssetLayoutState layout;
  final bool moveGeometry;

  const _HomeAssetLayoutScope({
    required this.layout,
    required this.moveGeometry,
    required super.child,
  });

  static _HomeAssetLayoutScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_HomeAssetLayoutScope>();

  @override
  bool updateShouldNotify(_HomeAssetLayoutScope oldWidget) =>
      layout != oldWidget.layout || moveGeometry != oldWidget.moveGeometry;
}

class _AssetLayoutText extends StatelessWidget {
  final Widget child;

  const _AssetLayoutText({required this.child});

  @override
  Widget build(BuildContext context) {
    final scope = _HomeAssetLayoutScope.maybeOf(context);
    if (scope == null) return child;
    return FadeTransition(
      opacity: scope.moveGeometry
          ? scope.layout._textOpacity
          : kAlwaysCompleteAnimation,
      alwaysIncludeSemantics: true,
      child: child,
    );
  }
}

class _AssetLayoutPose {
  final Rect rect;
  final double tilt;

  const _AssetLayoutPose(this.rect, this.tilt);
}

class _AssetLayoutPart extends SingleChildRenderObjectWidget {
  final _HomeAssetLayoutState layout;
  final ValoraMotionTag tag;
  final double tilt;

  const _AssetLayoutPart({
    required this.layout,
    required this.tag,
    required this.tilt,
    required super.child,
  });

  static Widget wrap(
    BuildContext context,
    ValoraMotionTag tag,
    Widget child, {
    double tilt = 0,
  }) {
    final scope = _HomeAssetLayoutScope.maybeOf(context);
    return scope == null
        ? child
        : _AssetLayoutPart(
            layout: scope.layout,
            tag: tag,
            tilt: tilt,
            child: child,
          );
  }

  @override
  _RenderAssetLayoutPart createRenderObject(BuildContext context) =>
      _RenderAssetLayoutPart(layout, tag, tilt);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderAssetLayoutPart renderObject,
  ) {
    renderObject.update(layout, tag, tilt);
  }
}

class _RenderAssetLayoutPart extends RenderProxyBox {
  _HomeAssetLayoutState _layout;
  ValoraMotionTag tag;
  double _tilt;

  _RenderAssetLayoutPart(this._layout, this.tag, this._tilt);

  void update(
    _HomeAssetLayoutState layout,
    ValoraMotionTag nextTag,
    double tilt,
  ) {
    if (layout != _layout) {
      if (attached) _unregister();
      _layout = layout;
      if (attached) _register();
    }
    if (nextTag != tag || tilt != _tilt) {
      tag = nextTag;
      _tilt = tilt;
      markNeedsPaint();
    }
  }

  void _register() {
    _layout._parts.add(this);
    _layout._progress.addListener(markNeedsPaint);
  }

  void _unregister() {
    _layout._parts.remove(this);
    _layout._progress.removeListener(markNeedsPaint);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _register();
  }

  @override
  void detach() {
    _unregister();
    super.detach();
  }

  Rect? _rectIn(RenderAbstractViewport viewport) {
    if (!attached || !hasSize || size.isEmpty) return null;
    final rect = MatrixUtils.transformRect(
      getTransformTo(viewport),
      Offset.zero & size,
    );
    return rect.isFinite && !rect.isEmpty ? rect : null;
  }

  _AssetLayoutPose? get visiblePose {
    final viewport = RenderAbstractViewport.maybeOf(this);
    if (viewport == null) return null;
    final rect = _rectIn(viewport);
    if (rect == null) return null;
    final pose = _layout.poseFor(tag, _AssetLayoutPose(rect, _tilt));
    return viewport.paintBounds.overlaps(pose.rect) ? pose : null;
  }

  Matrix4? _reflowTransform() {
    if (!_layout._moveGeometry || _layout._progress.isCompleted) return null;
    final viewport = RenderAbstractViewport.maybeOf(this);
    if (viewport == null) return null;
    final rect = _rectIn(viewport);
    if (rect == null) return null;
    final pose = _layout.poseFor(tag, _AssetLayoutPose(rect, _tilt));
    final center = size.center(Offset.zero);
    final translatedCenter = pose.rect.center - rect.topLeft;
    return Matrix4.translationValues(
        translatedCenter.dx,
        translatedCenter.dy,
        0,
      )
      ..rotateZ(pose.tilt)
      ..scaleByDouble(
        pose.rect.width / rect.width,
        pose.rect.height / rect.height,
        1,
        1,
      )
      ..rotateZ(-_tilt)
      ..translateByDouble(-center.dx, -center.dy, 0, 1);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final transform = _reflowTransform();
    if (transform == null) {
      super.paint(context, offset);
      return;
    }
    context.pushTransform(needsCompositing, offset, transform, super.paint);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    super.applyPaintTransform(child, transform);
    final reflow = _reflowTransform();
    if (reflow != null) transform.multiply(reflow);
  }
}

/// The surface and image fly as siblings so text and imagery retain their
/// proportions when a wide list row expands into the detail card.
class _AssetCardSurface extends StatelessWidget {
  final String assetId;
  final BoxDecoration decoration;
  final double tilt;
  final bool destination;

  const _AssetCardSurface({
    required this.assetId,
    required this.decoration,
    this.tilt = 0,
    this.destination = false,
  });

  @override
  Widget build(BuildContext context) {
    final tag = ValoraMotionTag('asset-surface', assetId);
    final surface = _AssetSurfaceVisual(decoration, tilt);
    return _AssetLayoutPart.wrap(
      context,
      tag,
      _AssetViewportHero(
        hero: Hero(
          tag: tag,
          transitionOnUserGestures: true,
          curve: _ValoraMotion.spring,
          reverseCurve: Curves.linear,
          createRectTween: _ValoraMotion.bounds,
          flightShuttleBuilder: _flight,
          placeholderBuilder: destination ? _detailPlaceholder : null,
          child: surface,
        ),
      ),
      tilt: tilt,
    );
  }

  static Widget _detailPlaceholder(
    BuildContext context,
    Size size,
    Widget child,
  ) => SizedBox.fromSize(size: size, child: child);

  static Widget _flight(
    BuildContext context,
    Animation<double> animation,
    HeroFlightDirection direction,
    BuildContext from,
    BuildContext to,
  ) {
    final home =
        (direction == HeroFlightDirection.push ? from : to).widget as Hero;
    final detailContext = direction == HeroFlightDirection.push ? to : from;
    final detail = detailContext.widget as Hero;
    final start = home.child as _AssetSurfaceVisual;
    final end = detail.child as _AssetSurfaceVisual;
    final routeProgress = ModalRoute.of(detailContext)?.animation ?? animation;
    return IgnorePointer(
      child: ExcludeSemantics(
        key: ValueKey(home.tag as ValoraMotionTag),
        child: FadeTransition(
          opacity: routeProgress
              .drive(CurveTween(curve: _ValoraMotion.surfaceFade))
              .drive(Tween<double>(begin: 1, end: 0)),
          child: AnimatedBuilder(
            animation: animation,
            builder: (context, _) {
              final progress = animation.value.clamp(0.0, 1.0).toDouble();
              return _AssetSurfaceVisual(
                BoxDecoration.lerp(start.decoration, end.decoration, progress)!,
                lerpDouble(start.tilt, end.tilt, progress)!,
              );
            },
          ),
        ),
      ),
    );
  }
}

class _AssetSurfaceVisual extends StatelessWidget {
  final BoxDecoration decoration;
  final double tilt;

  const _AssetSurfaceVisual(this.decoration, this.tilt);

  @override
  Widget build(BuildContext context) {
    final surface = DecoratedBox(decoration: decoration);
    return tilt == 0 ? surface : Transform.rotate(angle: tilt, child: surface);
  }
}

class _AssetCoverHero extends StatelessWidget {
  final Asset asset;
  final double size;

  const _AssetCoverHero({required this.asset, required this.size});

  @override
  Widget build(BuildContext context) {
    final tag = ValoraMotionTag('asset', asset.id);
    return SizedBox.square(
      dimension: size,
      child: _AssetLayoutPart.wrap(
        context,
        tag,
        _AssetViewportHero(
          hero: Hero(
            // A replaced cover must not inherit an interrupted flight's
            // offstage placeholder when returning through the detail page.
            key: ValueKey(asset.iconValue),
            tag: tag,
            transitionOnUserGestures: true,
            curve: _ValoraMotion.spring,
            reverseCurve: Curves.linear,
            createRectTween: _ValoraMotion.bounds,
            flightShuttleBuilder: (_, __, ___, from, ____) => DefaultTextStyle(
              style: DefaultTextStyle.of(from).style,
              child: ExcludeSemantics(child: (from.widget as Hero).child),
            ),
            child: FittedBox(
              fit: BoxFit.contain,
              child: AssetIcon(asset: asset, size: 78),
            ),
          ),
        ),
      ),
    );
  }
}

class _AssetViewportHero extends StatefulWidget {
  final Hero hero;

  const _AssetViewportHero({required this.hero});

  @override
  State<_AssetViewportHero> createState() => _AssetViewportHeroState();
}

class _AssetViewportHeroState extends State<_AssetViewportHero> {
  ScrollPosition? _position;
  bool _visible = true;
  bool _checkScheduled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final position = Scrollable.maybeOf(context, axis: Axis.vertical)?.position;
    if (_position != position) {
      _position?.removeListener(_scheduleVisibilityCheck);
      _position = position;
      _position?.addListener(_scheduleVisibilityCheck);
    }
    _scheduleVisibilityCheck();
  }

  void _scheduleVisibilityCheck() {
    if (_checkScheduled) return;
    _checkScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkScheduled = false;
      if (!mounted) return;
      final anchor = context.findRenderObject();
      if (anchor is! RenderBox || !anchor.attached || !anchor.hasSize) return;
      final viewport = RenderAbstractViewport.maybeOf(anchor);
      final visible =
          viewport == null ||
          viewport.paintBounds.overlaps(
            MatrixUtils.transformRect(
              anchor.getTransformTo(viewport),
              Offset.zero & anchor.size,
            ),
          );
      if (visible != _visible) setState(() => _visible = visible);
    });
  }

  @override
  void dispose() {
    _position?.removeListener(_scheduleVisibilityCheck);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    MediaQuery.sizeOf(context);
    _scheduleVisibilityCheck();
    return _visible && valoraMotionTier(context) == ValoraMotionTier.full
        ? widget.hero
        : widget.hero.child;
  }
}
