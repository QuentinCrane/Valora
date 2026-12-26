part of '../main.dart';

Color _iconCanvasColor(BuildContext context) =>
    context.isDark ? const Color(0xFF153A54) : const Color(0xFFCAE9FC);

enum _IconPhotoSource { gallery, camera }

enum _PhotoIconMode { original, crop, cutout }

enum _CutoutTool { move, erase, restore }

Future<String?> _openIconEditor(BuildContext context, String current) =>
    Navigator.of(context).push(
      _valoraFocusedRoute<String>(
        _IconEditor(initial: current),
        'valora:editor:Icon',
      ),
    );

class _IconEditor extends StatefulWidget {
  final String initial;
  const _IconEditor({required this.initial});

  @override
  State<_IconEditor> createState() => _IconEditorState();
}

class _IconEditorState extends State<_IconEditor> {
  final _ownedFiles = <String>{};
  final _cutoutOperations = <String>{};
  final _outline = <Offset>[];
  final _strokes = <_StickerBrushStroke>[];
  String? _photo;
  Size? _photoSize;
  String? _builtIn;
  String? _applied;
  int _photoRevision = 0;
  bool _picking = false;
  bool _saving = false;
  String? _error;
  _PhotoIconMode _mode = _PhotoIconMode.crop;

  Rect _crop = Rect.zero;
  bool _frame = false;
  double _frameWidth = .055;
  double _radius = .18;
  double _inset = .04;

  List<Map<String, dynamic>> _candidates = [];
  String? _cutout;
  String? _runningCutout;
  StreamSubscription<NativeOperationProgress>? _progress;
  bool _usingLocalOutline = false;
  bool _tracing = false;
  _CutoutTool _tool = _CutoutTool.move;
  _StickerBrushStroke? _activeStroke;
  bool _contain = true;
  double _scale = .92;
  double _dx = 0;
  double _dy = 0;
  double _brushSize = .042;
  double _edge = .22;
  double _outlineWidth = .02;
  double _tolerance = .15;
  String _cleanup = 'none';
  String _recognition = 'balanced';

  @override
  void initState() {
    super.initState();
    _progress = NativeBridge.operationProgress.listen((event) {
      if (event.operationId == _runningCutout &&
          event.message == 'local_outline') {
        setState(() => _usingLocalOutline = true);
      }
    });
    if (isValoraImageIcon(widget.initial)) {
      _mode = _PhotoIconMode.original;
      unawaited(_loadPhoto(widget.initial, owned: false));
    } else {
      _builtIn = widget.initial.trim().isEmpty ? '📦' : widget.initial;
    }
  }

  void _resetCutout(String? uri) {
    _cutout = uri;
    _strokes.clear();
    _activeStroke = null;
    _tool = _CutoutTool.move;
    _dx = _dy = 0;
    _scale = .92;
    _outlineWidth = .02;
  }

  Future<void> _loadPhoto(String uri, {required bool owned}) async {
    final revision = ++_photoRevision;
    if (owned) _ownedFiles.add(uri);
    try {
      final size = await _decodeImageSizeFromUri(uri);
      if (!mounted || revision != _photoRevision) return;
      unawaited(
        precacheImage(
          _iconImage(uri, _iconCacheSide(context, 78 * .52)),
          context,
          onError: (_, __) {},
        ),
      );
      _cancelCutout();
      _discardCompletedCutouts();
      setState(() {
        _photo = uri;
        _photoSize = size;
        _builtIn = null;
        _crop = _defaultSquareCropForImageSize(size);
        _candidates = [];
        _outline.clear();
        _tracing = false;
        _resetCutout(null);
        _error = null;
        _mode = owned ? _PhotoIconMode.crop : _PhotoIconMode.original;
      });
    } catch (_) {
      if (mounted && revision == _photoRevision) {
        setState(() => _error = tr('iconEditor.invalidPhoto'));
      }
    }
  }

  Future<void> _pickPhoto() async {
    if (_picking || _saving) return;
    setState(() => _picking = true);
    try {
      final source = await _showValoraBottomSheet<_IconPhotoSource>(
        context,
        title: tr('sticker.chooseCover'),
        builder: (sheet) => Column(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(tr('media.openGallery')),
              onTap: () => Navigator.pop(sheet, _IconPhotoSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(tr('media.takePhoto')),
              onTap: () => Navigator.pop(sheet, _IconPhotoSource.camera),
            ),
          ],
        ),
      );
      if (!mounted || source == null) return;
      final result = switch (source) {
        _IconPhotoSource.gallery => await NativeBridge.pickImageResult(),
        _IconPhotoSource.camera => await NativeBridge.capturePhotoResult(),
      };
      final uri = result.value;
      if (!mounted) {
        if (uri != null) unawaited(_deleteEditorFile(uri));
        return;
      }
      if (showNativeBridgeFailure(context, result)) return;
      if (uri != null && uri.isNotEmpty) await _loadPhoto(uri, owned: true);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _chooseBuiltIn() async {
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      sheetAnimationStyle: _valoraSheetAnimationStyle(context),
      builder: (_) => IconPickerSheet(initial: _builtIn ?? '📦'),
    );
    if (!mounted || result == null) return;
    setState(() {
      ++_photoRevision;
      _cancelCutout();
      _tracing = false;
      _builtIn = result;
      _error = null;
    });
  }

  void _selectPhotoMode(_PhotoIconMode mode) {
    setState(() {
      _cancelCutout();
      _tracing = false;
      _builtIn = null;
      _mode = mode;
      _error = null;
    });
  }

  Future<void> _autoCutout() async {
    final source = _photo;
    if (source == null || _runningCutout != null || _saving || _picking) {
      return;
    }
    final id = newId('sticker');
    setState(() {
      _runningCutout = id;
      _usingLocalOutline = false;
      _tracing = false;
      _error = null;
    });
    final result = await NativeBridge.cutoutImageDetailed(source, id);
    if (!mounted || _runningCutout != id) {
      unawaited(NativeBridge.discardStickerCutout(id));
      return;
    }
    if (result.isFailure) {
      unawaited(NativeBridge.cancelNativeOperation(id));
      unawaited(NativeBridge.discardStickerCutout(id));
    } else {
      _cutoutOperations.add(id);
    }
    final payload = result.value;
    final raw = payload?['candidates'];
    final candidates = raw is List
        ? raw
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .where(
                (item) =>
                    item['uri'] is String && (item['uri'] as String).isNotEmpty,
              )
              .toList()
        : <Map<String, dynamic>>[];
    setState(() {
      _runningCutout = null;
      if (candidates.isNotEmpty) {
        _candidates = candidates;
        _resetCutout(candidates.first['uri'] as String);
        _mode = _PhotoIconMode.cutout;
      } else if (!result.isCancelled) {
        _error = tr('iconEditor.noCutout');
      }
    });
  }

  void _cancelCutout() {
    final id = _runningCutout;
    _runningCutout = null;
    if (id != null) {
      unawaited(
        NativeBridge.cancelNativeOperation(id)
            .then((_) => NativeBridge.discardStickerCutout(id)),
      );
    }
  }

  void _discardCompletedCutouts() {
    for (final id in _cutoutOperations) {
      unawaited(NativeBridge.discardStickerCutout(id));
    }
    _cutoutOperations.clear();
  }

  void _startOutline() {
    setState(() {
      _cancelCutout();
      _outline.clear();
      _tracing = true;
      _error = null;
    });
  }

  void _cancelOutline() {
    setState(() {
      _outline.clear();
      _tracing = false;
      _error = null;
    });
  }

  Future<void> _finishOutline() async {
    final source = _photo;
    if (_outline.length < 4 || source == null || _saving) return;
    setState(() => _saving = true);
    try {
      final uri = await saveTracedStickerImage(source, List.of(_outline));
      if (!mounted || ModalRoute.isCurrentOf(context) != true) {
        await _deleteEditorFile(uri);
        return;
      }
      _ownedFiles.add(uri);
      setState(() {
        _tracing = false;
        _mode = _PhotoIconMode.cutout;
        _resetCutout(uri);
        _error = null;
      });
    } catch (_) {
      if (mounted) setState(() => _error = tr('iconEditor.saveFailed'));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _apply() async {
    if (_saving ||
        _picking ||
        _tracing ||
        _applied != null ||
        ModalRoute.isCurrentOf(context) != true)
      return;
    final source = _photo;
    if (_builtIn == null && source == null) return;
    setState(() {
      _saving = true;
      _cancelCutout();
      _error = null;
    });
    try {
      final value =
          _builtIn ??
          (switch (_mode) {
            _PhotoIconMode.original => source!,
            _PhotoIconMode.crop => await saveFramedCoverImage(
              source!,
              cropRect: _crop,
              frameWidthFactor: _frameWidth,
              cornerRadiusFactor: _radius,
              cardInsetFactor: _inset,
              addFrame: _frame,
            ),
            _PhotoIconMode.cutout => await saveAdjustedStickerImage(
              _cutout!,
              contain: _contain,
              scale: _scale,
              offsetXFactor: _dx,
              offsetYFactor: _dy,
              edgeTune: _edge,
              cleanupMode: _cleanup,
              colorTolerance: _tolerance,
              recognitionMode: _recognition,
              outlineWidth: _outlineWidth,
              brushStrokes: List.of(_strokes),
              destinationSource: source,
            ),
          });
      if (mounted && value != source && isValoraImageIcon(value)) {
        // Populate the same bounded image cache used by the home/detail Hero
        // before releasing the editor's temporary files and popping the route.
        _ownedFiles.add(value);
        Object? failure;
        await precacheImage(
          _iconImage(value, _iconCacheSide(context, 78 * .52)),
          context,
          onError: (error, _) => failure = error,
        );
        if (failure != null) throw failure!;
      }
      if (!mounted || ModalRoute.isCurrentOf(context) != true) {
        if (value != source && isValoraImageIcon(value))
          await _deleteEditorFile(value);
        return;
      }
      _applied = value;
      Navigator.pop(context, value);
    } catch (_) {
      if (mounted) setState(() => _error = tr('iconEditor.saveFailed'));
    } finally {
      if (mounted && _applied == null) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    unawaited(_progress?.cancel());
    _cancelCutout();
    _discardCompletedCutouts();
    for (final uri in _ownedFiles) {
      if (uri != _applied) unawaited(_deleteEditorFile(uri));
    }
    super.dispose();
  }

  Widget _preview(BuildContext context, String photo, Size size) {
    if (_builtIn != null) {
      return Center(
        child: SizedBox.square(
          dimension: 124,
          child: valoraIconVisual(context, _builtIn!, emojiSize: 72),
        ),
      );
    }
    if (_tracing) {
      return _ManualTracePreview(
        uri: photo,
        imageSize: size,
        points: List.of(_outline),
        onPointStart: (point) => setState(
          () => _outline
            ..clear()
            ..add(point),
        ),
        onPointAppend: (point) => setState(() => _outline.add(point)),
      );
    }
    switch (_mode) {
      case _PhotoIconMode.original:
        return Image.file(
          File(filePathFromUriText(photo)),
          fit: BoxFit.contain,
          cacheWidth: _coverPreviewWidth(size),
        );
      case _PhotoIconMode.crop:
        return _DirectCropSelectionPreview(
          uri: photo,
          imageSize: size,
          cropRect: _crop,
          borderRadius: _frame ? 12 : 0,
          onCropRectChanged: (value) => setState(() => _crop = value),
        );
      case _PhotoIconMode.cutout:
        final cutout = _cutout;
        if (cutout == null) {
          return Image.file(
            File(filePathFromUriText(photo)),
            fit: BoxFit.contain,
            cacheWidth: _coverPreviewWidth(size),
          );
        }
        return Center(
          child: AspectRatio(
            aspectRatio: 1,
            child: _StickerAdjustPreview(
              key: ValueKey(cutout),
              uri: cutout,
              outlineWidth: _outlineWidth,
              contain: _contain,
              scale: _scale,
              offsetXFactor: _dx,
              offsetYFactor: _dy,
              edgeTune: _edge,
              cleanupMode: _cleanup,
              colorTolerance: _tolerance,
              recognitionMode: _recognition,
              strokes: List.of(_strokes),
              activeStroke: _activeStroke,
              toolMode: _tool.name,
              brushRadiusFactor: _brushSize,
              onPanMove: (delta) => setState(() {
                _dx = (_dx + delta.dx / .42).clamp(-1.0, 1.0);
                _dy = (_dy + delta.dy / .42).clamp(-1.0, 1.0);
              }),
              onStrokeStart: (point) => setState(() {
                _activeStroke = _StickerBrushStroke(
                  points: [point],
                  radiusFactor: _brushSize,
                  mode: _tool.name,
                  contain: _contain,
                  scale: _scale,
                  dx: _dx,
                  dy: _dy,
                );
              }),
              onStrokeAppend: (point) {
                final stroke = _activeStroke;
                if (stroke == null) return;
                setState(() {
                  _activeStroke = _StickerBrushStroke(
                    points: [...stroke.points, point],
                    radiusFactor: stroke.radiusFactor,
                    contain: stroke.contain,
                    scale: stroke.scale,
                    dx: stroke.dx,
                    dy: stroke.dy,
                    mode: stroke.mode,
                  );
                });
              },
              onStrokeEnd: () => setState(() {
                if (_activeStroke case final stroke?) _strokes.add(stroke);
                _activeStroke = null;
              }),
            ),
          ),
        );
    }
  }

  Widget _slider(
    String key,
    double value,
    ValueChanged<double> update, {
    double min = 0,
    double max = 1,
  }) {
    String percent(double v) => '${(v * 100).round()}%';
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: Text(tr(key))),
            Text(
              percent(value),
              style: TextStyle(
                color: _settingsControlAccent(context),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        Slider(
          semanticFormatterCallback: percent,
          min: min,
          max: max,
          value: value,
          onChanged: _saving ? null : (next) => setState(() => update(next)),
        ),
      ],
    );
  }

  Widget _cropTools(String photo, Size size) => Column(
    children: [
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        secondary: _frame
            ? DecoratedBox(
                decoration: BoxDecoration(
                  color: _iconCanvasColor(context),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: FittedBox(
                    child: _FramedCoverThumbnail(
                      uri: photo,
                      imageSize: size,
                      crop: _crop,
                      frameWidth: _frameWidth,
                      radius: _radius,
                      inset: _inset,
                    ),
                  ),
                ),
              )
            : null,
        title: Text(tr('iconEditor.addFrame')),
        value: _frame,
        onChanged: (value) => setState(() => _frame = value),
      ),
      if (_frame) ...[
        _slider(
          'sticker.frameThickness',
          _frameWidth,
          (v) => _frameWidth = v,
          max: .18,
        ),
        _slider('sticker.cornerRadius', _radius, (v) => _radius = v, max: .42),
        _slider('sticker.outerMargin', _inset, (v) => _inset = v, max: .18),
      ],
    ],
  );

  Widget _photoTools(String photo, Size size) {
    final busy = _saving || _picking;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_runningCutout != null) ...[
          const _ValoraBusyIndicator.linear(),
          ListTile(
            title: Text(
              tr(
                _usingLocalOutline
                    ? 'iconEditor.localProcessing'
                    : 'iconEditor.processing',
              ),
            ),
            trailing: TextButton(
              onPressed: () => setState(_cancelCutout),
              child: Text(tr('common.cancel')),
            ),
          ),
        ],
        if (_tracing)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('iconEditor.traceHelp')),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  OutlinedButton(
                    onPressed: busy ? null : _cancelOutline,
                    child: Text(tr('common.cancel')),
                  ),
                  FilledButton.tonal(
                    onPressed: busy || _outline.length < 4
                        ? null
                        : _finishOutline,
                    child: Text(tr('iconEditor.useOutline')),
                  ),
                ],
              ),
            ],
          )
        else ...[
          switch (_mode) {
            _PhotoIconMode.original => const SizedBox.shrink(),
            _PhotoIconMode.crop => _cropTools(photo, size),
            _PhotoIconMode.cutout => _cutoutTools(),
          },
        ],
      ],
    );
  }

  Widget _cutoutTools() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (_candidates.isNotEmpty)
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final item in _candidates)
              ChoiceChip(
                chipAnimationStyle: _ValoraMotion.chipStyle(context),
                avatar: Image.file(
                  File(filePathFromUriText(item['uri'] as String)),
                  cacheWidth: 64,
                ),
                label: Text(
                  item['engine'] == 'Heuristic'
                      ? tr('iconEditor.localOutline')
                      : item['label']?.toString() ?? tr('sticker.candidate'),
                ),
                selected: _cutout == item['uri'],
                onSelected: _saving
                    ? null
                    : (_) => setState(() {
                        if (_cutout != item['uri'])
                          _resetCutout(item['uri'] as String);
                      }),
              ),
          ],
        ),
      Wrap(
        spacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final (tool, icon, label) in [
            (_CutoutTool.move, Icons.open_with_rounded, 'sticker.move'),
            (
              _CutoutTool.erase,
              Icons.auto_fix_normal_rounded,
              'sticker.eraser',
            ),
            (_CutoutTool.restore, Icons.brush_outlined, 'sticker.restore'),
          ])
            ChoiceChip(
              avatar: Icon(icon, size: 17),
              showCheckmark: false,
              chipAnimationStyle: _ValoraMotion.chipStyle(context),
              label: Text(tr(label)),
              selected: _tool == tool,
              onSelected: (_) => setState(() => _tool = tool),
            ),
          if (_strokes.isNotEmpty)
            IconButton(
              tooltip: tr('sticker.undoTrim'),
              onPressed: () => setState(_strokes.removeLast),
              icon: const Icon(Icons.undo_rounded),
            ),
        ],
      ),
      const SizedBox(height: 10),
      if (_tool == _CutoutTool.move) ...[
        _slider('sticker.zoom', _scale, (v) => _scale = v, min: .55, max: 2),
        _slider(
          'sticker.frameThickness',
          _outlineWidth,
          (v) => _outlineWidth = v,
          max: .06,
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(tr('sticker.contain')),
          value: _contain,
          onChanged: (v) => setState(() => _contain = v),
        ),
      ] else
        _slider(
          'sticker.brushSize',
          _brushSize,
          (v) => _brushSize = v,
          min: .02,
          max: .1,
        ),
      ExpansionTile(
        tilePadding: EdgeInsets.zero,
        expansionAnimationStyle: _valoraAnimationStyle(
          context,
          enter: _ValoraMotion.content,
          exit: _ValoraMotion.control,
          spatial: true,
        ),
        title: Text(tr('sticker.edgeOptimization')),
        children: [
          _choiceTools('sticker.repairTitle', _recognition, const {
            'balanced': 'sticker.modeBalanced',
            'subject': 'sticker.modeSubject',
            'edge': 'sticker.modeEdge',
            'aggressive': 'sticker.modeAggressive',
          }, (v) => _recognition = v),
          _slider('sticker.edgePreserve', _edge, (v) => _edge = v, min: -1),
          _choiceTools('sticker.tools', _cleanup, const {
            'none': 'sticker.cleanupNone',
            'white': 'sticker.cleanupWhite',
            'black': 'sticker.cleanupBlack',
            'corner': 'sticker.cleanupCorner',
          }, (v) => _cleanup = v),
          if (_cleanup != 'none')
            _slider(
              'sticker.colorTolerance',
              _tolerance,
              (v) => _tolerance = v,
            ),
        ],
      ),
      Wrap(
        spacing: 8,
        children: [
          TextButton.icon(
            onPressed: _runningCutout != null ? null : _autoCutout,
            icon: const Icon(Icons.auto_fix_high_rounded),
            label: Text(tr('compose.aiSticker')),
          ),
          TextButton.icon(
            onPressed: _startOutline,
            icon: const Icon(Icons.gesture_rounded),
            label: Text(tr('compose.manualTrace')),
          ),
        ],
      ),
    ],
  );

  Widget _choiceTools(
    String label,
    String value,
    Map<String, String> options,
    ValueChanged<String> select,
  ) => ListTile(
    title: Text(tr(label)),
    subtitle: Wrap(
      spacing: 8,
      children: [
        for (final option in options.entries)
          ChoiceChip(
            chipAnimationStyle: _ValoraMotion.chipStyle(context),
            selected: value == option.key,
            label: Text(tr(option.value)),
            onSelected: (_) => setState(() => select(option.key)),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final photo = _photo;
    final size = _photoSize;
    final busy = _saving || _picking;
    final canApply = !_tracing && (_builtIn != null || photo != null);
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(title: Text(tr('iconEditor.title'))),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ValoraAdaptiveContent(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: ValoraMinimumTouchTarget(
                    child: FilledButton(
                      onPressed: canApply && !busy ? _apply : null,
                      child: Text(
                        tr(_saving ? 'sticker.updating' : 'iconEditor.apply'),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        body: SafeArea(
          top: false,
          bottom: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final sources = Wrap(
                spacing: 10,
                runSpacing: 4,
                children: [
                  OutlinedButton.icon(
                    onPressed: busy ? null : _pickPhoto,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: Text(
                      tr(
                        photo == null
                            ? 'sticker.chooseCover'
                            : 'iconEditor.changePhoto',
                      ),
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: _settingsControlAccent(context),
                    ),
                    onPressed: busy ? null : _chooseBuiltIn,
                    child: Text(tr('iconEditor.builtIn')),
                  ),
                ],
              );
              final modes = Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  if (photo != null) ...[
                    for (final (mode, label) in [
                      (_PhotoIconMode.original, 'iconEditor.original'),
                      (_PhotoIconMode.crop, 'iconEditor.crop'),
                      if (_cutout != null)
                        (_PhotoIconMode.cutout, 'iconEditor.cutout'),
                    ])
                      ChoiceChip(
                        chipAnimationStyle: _ValoraMotion.chipStyle(context),
                        label: Text(tr(label)),
                        selected:
                            _builtIn == null && !_tracing && _mode == mode,
                        onSelected: busy ? null : (_) => _selectPhotoMode(mode),
                      ),
                    if (_builtIn == null && _cutout == null && !_tracing)
                      ActionChip(
                        chipAnimationStyle: _ValoraMotion.chipStyle(context),
                        avatar: const Icon(
                          Icons.auto_fix_high_rounded,
                          size: 18,
                        ),
                        materialTapTargetSize: MaterialTapTargetSize.padded,
                        onPressed: busy || _runningCutout != null
                            ? null
                            : _autoCutout,
                        label: Text(tr('compose.aiSticker')),
                      ),
                    if (_builtIn == null &&
                        _mode != _PhotoIconMode.cutout &&
                        !_tracing)
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: _settingsControlAccent(context),
                        ),
                        onPressed: busy ? null : _startOutline,
                        child: Text(tr('compose.manualTrace')),
                      ),
                  ],
                ],
              );
              final canvas = Container(
                margin: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: _iconCanvasColor(context),
                  borderRadius: BorderRadius.circular(26),
                ),
                clipBehavior: Clip.antiAlias,
                child: RepaintBoundary(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (photo != null && size != null || _builtIn != null)
                        _preview(context, photo ?? '', size ?? const Size(1, 1))
                      else
                        Center(
                          child: _error == null
                              ? const _ValoraBusyIndicator()
                              : const Icon(Icons.broken_image_outlined),
                        ),
                    ],
                  ),
                ),
              );
              final tools = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_error != null)
                    Semantics(
                      liveRegion: true,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          _error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    ),
                  if (_builtIn == null &&
                      photo != null &&
                      size != null &&
                      (_mode != _PhotoIconMode.original ||
                          _tracing ||
                          _runningCutout != null))
                    AppCard(
                      child: Material(
                        type: MaterialType.transparency,
                        child: IgnorePointer(
                          ignoring: busy,
                          child: _photoTools(photo, size),
                        ),
                      ),
                    ),
                ],
              );
              final roomy =
                  constraints.maxHeight >= 550 &&
                  constraints.maxWidth >= 350 &&
                  MediaQuery.textScalerOf(context).scale(14) <= 18;
              final previewHeight = math.min(
                320.0,
                constraints.maxHeight * .44,
              );
              final content = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  sources,
                  modes,
                  SizedBox(height: previewHeight, child: canvas),
                  if (roomy)
                    Expanded(child: SingleChildScrollView(child: tools))
                  else
                    tools,
                ],
              );
              return ValoraAdaptiveContent(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: roomy
                      ? content
                      : SingleChildScrollView(child: content),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

Future<void> _deleteEditorFile(String uri) async {
  try {
    await File(filePathFromUriText(uri)).delete();
  } on FileSystemException {
    // A cancelled native request may already have cleaned the same file.
  }
}

int _coverPreviewWidth(Size size) => math.max(
  1,
  (math.min(1.0, 1024 / math.max(size.width, size.height)) * size.width)
      .round(),
);
