import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data' show Uint16List;
import 'dart:ui';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart' show SpringDescription, SpringSimulation;
import 'package:flutter/rendering.dart'
    show
        MatrixUtils,
        PaintingContext,
        PipelineOwner,
        RenderAbstractViewport,
        RenderRepaintBoundary,
        RenderProxyBox;
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:crypto/crypto.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart' as lge;

import 'domain/validators.dart';
import 'l10n/generated/valora_message_catalog.dart';
import 'l10n/generated/valora_localizations.dart';
import 'platform/native_bridge_contract.dart';
import 'ui/adaptive_layout.dart';

export 'domain/validators.dart';
export 'platform/native_bridge_contract.dart';
export 'ui/adaptive_layout.dart';

part 'src_parts/l10n.dart';
part 'src_parts/app_bootstrap.dart';
part 'src_parts/valora_motion.dart';
part 'src_parts/models.dart';
part 'src_parts/store.dart';
part 'src_parts/native_services.dart';
part 'src_parts/shell.dart';
part 'src_parts/features_asset_home.dart';
part 'src_parts/features_asset_motion.dart';
part 'src_parts/features_asset_detail.dart';
part 'src_parts/features_asset_editor.dart';
part 'src_parts/features_wishes.dart';
part 'src_parts/features_analytics.dart';
part 'src_parts/features_review.dart';
part 'src_parts/features_onboarding.dart';
part 'src_parts/features_settings.dart';
part 'src_parts/features_icon_editor.dart';
part 'src_parts/icon_catalog.dart';
part 'src_parts/common_widgets.dart';
