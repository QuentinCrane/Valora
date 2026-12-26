part of '../main.dart';

abstract final class _ValoraMotion {
  static const ease = Cubic(.2, .8, .2, 1);
  static const spring = _ValoraSpringCurve();
  static const elastic = _ValoraSpringCurve(rebound: true);
  static const pressScale = .98;
  static const press = Duration(milliseconds: 110);
  static const control = Duration(milliseconds: 180);
  static const selection = Duration(milliseconds: 220);
  static const content = Duration(milliseconds: 220);
  static const layout = Duration(milliseconds: 250);
  static const peer = Duration(milliseconds: 220);
  static const onboarding = Duration(milliseconds: 280);
  static const routeEnter = Duration(milliseconds: 360);
  static const routeExit = Duration(milliseconds: 320);
  static const sheetEnter = Duration(milliseconds: 280);
  static const sheetExit = Duration(milliseconds: 220);
  static const metric = Duration(milliseconds: 240);
  static const reduced = Duration(milliseconds: 120);
  static const reducedMenu = Duration(milliseconds: 100);

  static const detailReveal = Interval(.69, .95, curve: Curves.easeInOutCubic);
  static const layoutReveal = Interval(.43, .88, curve: Curves.easeOut);
  static const sourceFade = Interval(.12, .48, curve: Curves.easeOut);
  static const surfaceFade = Interval(.65, .96, curve: Curves.easeOut);

  static const _chipFeedback = AnimationStyle(
    duration: press,
    reverseDuration: press,
    curve: ease,
  );
  static final _fullChip = _chip(
    _chipFeedback,
    const AnimationStyle(
      duration: control,
      reverseDuration: press,
      curve: ease,
    ),
  );
  static final _reducedChip = _chip(
    AnimationStyle.noAnimation,
    const AnimationStyle(duration: reduced, reverseDuration: reduced),
  );
  static final _offChip = _chip(
    AnimationStyle.noAnimation,
    AnimationStyle.noAnimation,
  );

  static ChipAnimationStyle _chip(
    AnimationStyle feedback,
    AnimationStyle select,
  ) => ChipAnimationStyle(
    enableAnimation: feedback,
    selectAnimation: select,
    avatarDrawerAnimation: feedback,
    deleteDrawerAnimation: feedback,
  );

  static ChipAnimationStyle chipStyle(BuildContext context) =>
      switch (valoraMotionTier(context)) {
        ValoraMotionTier.full => _fullChip,
        ValoraMotionTier.reduced => _reducedChip,
        ValoraMotionTier.off => _offChip,
      };

  static Duration spatial(BuildContext context, Duration duration) =>
      valoraMotionTier(context) == ValoraMotionTier.full
      ? duration
      : Duration.zero;

  static Animation<double> reveal(Animation<double> animation) =>
      animation.drive(CurveTween(curve: detailReveal));

  static Widget stageContent(BuildContext context, Widget child) {
    final route = ModalRoute.of(context);
    if (route is! _ValoraFocusedRoute<dynamic> || !route.stagedContent) {
      return child;
    }
    return FadeTransition(
      opacity: valoraMotionTier(context) == ValoraMotionTier.full
          ? reveal(route.animation ?? kAlwaysCompleteAnimation)
          : kAlwaysCompleteAnimation,
      child: child,
    );
  }

  static Tween<Rect?> bounds(Rect? begin, Rect? end) =>
      RectTween(begin: begin, end: end);
}

class _ValoraSpringCurve extends Curve {
  const _ValoraSpringCurve({this.rebound = false});
  final bool rebound;

  // Sampling a damped spring with route progress keeps the same path when
  // Android scrubs, cancels or completes a predictive back gesture.
  static final _simulation = SpringSimulation(
    SpringDescription.withDampingRatio(mass: 1, stiffness: 320, ratio: .86),
    0,
    1,
    0,
  );

  // Only spatial transforms may overshoot. Keep fades, clips and slider
  // fractions bounded, and normalize both paths to end exactly at rest.
  static final _rebound = SpringSimulation(
    SpringDescription.withDampingRatio(mass: 1, stiffness: 380, ratio: .76),
    0,
    1,
    0,
  );

  @override
  double transformInternal(double t) {
    if (rebound) return _rebound.x(t * .42) / _rebound.x(.42);
    return (_simulation.x(t * .36) / _simulation.x(.36)).clamp(0, 1).toDouble();
  }
}

class _ValoraPressFeedback extends StatelessWidget {
  final bool pressed;
  final Widget child;

  const _ValoraPressFeedback({required this.pressed, required this.child});

  @override
  Widget build(BuildContext context) {
    final motion = valoraMotionTier(context) == ValoraMotionTier.full;
    return AnimatedScale(
      duration: motion
          ? (pressed ? _ValoraMotion.press : _ValoraMotion.control)
          : Duration.zero,
      curve: pressed ? _ValoraMotion.ease : _ValoraMotion.elastic,
      scale: pressed && motion ? _ValoraMotion.pressScale : 1,
      child: Opacity(opacity: pressed && !motion ? .82 : 1, child: child),
    );
  }
}

class _ValoraBusyIndicator extends StatelessWidget {
  final double strokeWidth;
  final Color? color;
  final bool linear;

  const _ValoraBusyIndicator({this.strokeWidth = 4, this.color})
    : linear = false;

  const _ValoraBusyIndicator.linear()
    : strokeWidth = 4,
      color = null,
      linear = true;

  @override
  Widget build(BuildContext context) {
    final animate = valoraMotionTier(context) == ValoraMotionTier.full;
    if (linear) {
      return TickerMode(
        enabled: animate,
        child: const LinearProgressIndicator(),
      );
    }
    if (animate) {
      return CircularProgressIndicator(strokeWidth: strokeWidth, color: color);
    }
    final scheme = Theme.of(context).colorScheme;
    // A static busy mark avoids implying that an unknown progress value is 100%.
    return SizedBox.square(
      dimension: 36,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Icon(
          Icons.more_horiz_rounded,
          size: 20,
          color: color ?? scheme.primary,
        ),
      ),
    );
  }
}

/// Swaps local content while keeping only the current child interactive.
class _ValoraContentSwitcher extends StatelessWidget {
  final Widget child;
  final bool resize;

  const _ValoraContentSwitcher({required this.child, this.resize = false});

  @override
  Widget build(BuildContext context) {
    final tier = valoraMotionTier(context);
    final switcher = AnimatedSwitcher(
      duration: valoraMotionDuration(
        context,
        _ValoraMotion.content,
        reduced: _ValoraMotion.reduced,
      ),
      switchInCurve: _ValoraMotion.ease,
      switchOutCurve: Curves.easeIn,
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topCenter,
        children: [
          if (tier != ValoraMotionTier.off)
            for (final outgoing in previous)
              IgnorePointer(
                child: ExcludeFocus(
                  child: ExcludeSemantics(
                    child: HeroMode(enabled: false, child: outgoing),
                  ),
                ),
              ),
          if (current != null) current,
        ],
      ),
      transitionBuilder: (child, progress) {
        if (tier == ValoraMotionTier.off) return child;
        return FadeTransition(
          opacity: progress,
          child: tier == ValoraMotionTier.reduced
              ? child
              : AnimatedBuilder(
                  animation: progress,
                  child: child,
                  builder: (context, child) => Transform.translate(
                    offset: Offset(0, 6 * (1 - progress.value)),
                    child: child,
                  ),
                ),
        );
      },
      child: child,
    );
    return resize && tier == ValoraMotionTier.full
        ? AnimatedSize(
            alignment: Alignment.topCenter,
            duration: _ValoraMotion.layout,
            curve: _ValoraMotion.ease,
            child: switcher,
          )
        : switcher;
  }
}

/// One indicator tracks selection, including when a new target interrupts it.
class _ValoraGlidingIndicator extends ImplicitlyAnimatedWidget {
  final Rect bounds;
  final Widget child;
  final bool fillHeight;

  const _ValoraGlidingIndicator({
    super.key,
    required this.bounds,
    required this.child,
    required super.duration,
    this.fillHeight = false,
  });

  @override
  AnimatedWidgetBaseState<_ValoraGlidingIndicator> createState() =>
      _ValoraGlidingIndicatorState();
}

class _ValoraGlidingIndicatorState
    extends AnimatedWidgetBaseState<_ValoraGlidingIndicator> {
  RectTween? _bounds;

  @override
  void forEachTween(TweenVisitor<dynamic> visitor) {
    _bounds = visitor(
      _bounds,
      widget.bounds,
      (value) => _ValoraGlideTween(value as Rect),
    ) as RectTween?;
  }

  @override
  Widget build(BuildContext context) {
    final rect = widget.duration == Duration.zero
        ? widget.bounds
        : _bounds!.evaluate(animation)!;
    final indicator = IgnorePointer(
      child: ExcludeSemantics(child: widget.child),
    );
    return widget.fillHeight
        ? Positioned(
            left: rect.left,
            width: rect.width,
            top: 0,
            bottom: 0,
            child: indicator,
          )
        : Positioned.fromRect(rect: rect, child: indicator);
  }
}

class _ValoraGlideTween extends RectTween {
  _ValoraGlideTween(Rect begin) : super(begin: begin);

  @override
  Rect? lerp(double t) {
    final from = begin!;
    final to = end ?? from;
    final lead = _ValoraMotion.spring.transform(t);
    final travel = to.center.dx - from.center.dx;
    final delayed = const Interval(
      .16,
      1,
      curve: _ValoraMotion.spring,
    ).transform(t);
    // Cap the edge lag in pixels so distant tabs don't stretch across the bar.
    final lag = travel == 0 ? 0.0 : math.min(lead - delayed, 10 / travel.abs());
    final trail = lead - lag;
    return Rect.fromLTRB(
      lerpDouble(from.left, to.left, travel > 0 ? trail : lead)!,
      lerpDouble(from.top, to.top, lead)!,
      lerpDouble(from.right, to.right, travel < 0 ? trail : lead)!,
      lerpDouble(from.bottom, to.bottom, lead)!,
    );
  }
}

class _ValoraSegmentHighlight extends StatelessWidget {
  final int index;
  final int count;
  final Decoration decoration;
  final Widget child;

  const _ValoraSegmentHighlight({
    required this.index,
    required this.count,
    required this.decoration,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (index < 0 || index >= count) return child;
      final width = constraints.maxWidth / count;
      final physicalIndex = Directionality.of(context) == TextDirection.rtl
          ? count - index - 1
          : index;
      return Stack(
        children: [
          _ValoraGlidingIndicator(
            bounds: Rect.fromLTWH(physicalIndex * width, 0, width, 0),
            fillHeight: true,
            duration: _ValoraMotion.spatial(context, _ValoraMotion.selection),
            child: DecoratedBox(decoration: decoration),
          ),
          child,
        ],
      );
    },
  );
}
