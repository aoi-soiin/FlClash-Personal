part of 'theme_preview.dart';

/// One page of a [MiniScreen] after the app's own, laid out in units of a
/// twentieth of the screen's width from the top left of [content].
class _PageSketch {
  _PageSketch(
    this.canvas,
    this.colorScheme,
    this.unit,
    this.content, {
    required this.dashboardWidgets,
    required this.filledIcons,
    this.blur,
  }) : width = content.width / unit,
       card = SurfaceLevel.card.colorOf(colorScheme),
       inset = SurfaceLevel.inset.colorOf(colorScheme),
       text = colorScheme.onSurface.withValues(alpha: 0.72),
       line = colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
       faint = colorScheme.onSurfaceVariant.withValues(alpha: 0.16);

  static const double _gap = 0.6;

  final Canvas canvas;
  final ColorScheme colorScheme;
  final double unit;
  final Rect content;
  final List<DashboardWidget> dashboardWidgets;
  final bool filledIcons;
  final MaskFilter? blur;
  final double width;
  final Color card;
  final Color inset;
  final Color text;
  final Color line;
  final Color faint;

  void paint(_MiniPage page) {
    switch (page) {
      case _MiniPage.dashboard:
        _dashboard(_header(actions: 1));
      case _MiniPage.proxies:
        _proxies(_header(actions: 2));
      case _MiniPage.profiles:
        _profiles(_header(actions: 2));
      case _MiniPage.tools:
        _tools(_header(actions: 0));
    }
  }

  Rect _rect(double x, double y, double w, double h) => Rect.fromLTWH(
    content.left + x * unit,
    content.top + y * unit,
    w * unit,
    h * unit,
  );

  ShapeBorder _shape(double extent) =>
      AppShape.all(AppCorner.fit(unit * extent));

  void _block(Rect rect, Color color, {double extent = 5}) {
    _MiniScreenPainter._fill(canvas, rect, color, _shape(extent), blur: blur);
  }

  void _pill(double x, double y, double w, double h, Color color) {
    _MiniScreenPainter._fill(
      canvas,
      _rect(x, y, w, h),
      color,
      AppShape.full,
      blur: blur,
    );
  }

  void _dot(double x, double y, double radius, Color color) {
    _MiniScreenPainter._fill(
      canvas,
      _rect(x - radius, y - radius, radius * 2, radius * 2),
      color,
      AppShape.circle,
      blur: blur,
    );
  }

  /// The title and the bar's round buttons; returns where the body starts.
  double _header({required int actions}) {
    _pill(0, 0.45, 7, 1.1, text);
    for (var i = 0; i < actions; i++) {
      final x = width - 1 - i * 2.4;
      _dot(x, 1, 1, card);
      _dot(x, 1, 0.3, line);
    }
    return 2.8;
  }

  void _dashboard(double top) {
    final widgets = dashboardWidgets.isEmpty
        ? androidDefaultDashboardWidgets
        : dashboardWidgets;
    final limit = content.height / unit + 1;
    var y = top;
    for (final widget in widgets) {
      if (y >= limit) break;
      y += _dashboardCard(widget, y) + _gap;
    }
  }

  double _dashboardCard(DashboardWidget widget, double y) => switch (widget) {
    DashboardWidget.currentOutbound => _statusCard(y),
    DashboardWidget.outboundMode => _outboundModeCard(y),
    DashboardWidget.routing => _routingCard(y),
    DashboardWidget.memoryInfo => _memoryCard(y),
    DashboardWidget.usageToday => _usageTodayCard(y),
    DashboardWidget.networkSpeed => _networkSpeedCard(y),
    DashboardWidget.vpnButton => _vpnCard(y),
    DashboardWidget.profiles ||
    DashboardWidget.proxyGroups => _compactListCard(y),
    DashboardWidget.serviceStatus ||
    DashboardWidget.connectionStats ||
    DashboardWidget.intranetIp ||
    DashboardWidget.networkTakeover => _metricCard(y),
  };

  double _statusCard(double y) {
    const height = 6.6;
    final status = _rect(0, y, width, height);
    final buttonX = width - 3;
    final buttonY = y + height / 2;
    _block(status, card);
    canvas
      ..save()
      ..clipPath(_shape(5).getOuterPath(status))
      ..drawCircle(
        _rect(buttonX, buttonY, 0, 0).topLeft,
        unit * 4.7,
        Paint()
          ..color = colorScheme.primary.withValues(alpha: 0.1)
          ..maskFilter = blur,
      )
      ..restore();
    _dot(buttonX, buttonY, 1.8, colorScheme.primary);
    for (final dx in [-0.675, 0.325]) {
      _pill(buttonX + dx, buttonY - 0.6, 0.35, 1.2, colorScheme.onPrimary);
    }
    _pill(1, y + 0.85, 2.3, 0.65, line);
    _pill(3.8, y + 0.82, 2.2, 0.72, colorScheme.successContainer);
    final flagRect = _rect(1, y + 2.2, 2.35, 1.6);
    _block(flagRect, inset, extent: 1.4);
    _MiniScreenPainter._fill(
      canvas,
      _rect(1.3, y + 2.5, 0.9, 0.55),
      colorScheme.primary.withValues(alpha: 0.45),
      _shape(0.8),
      blur: blur,
    );
    _pill(3.85, y + 2.18, 5.2, 0.78, text);
    _pill(3.85, y + 3.25, 2.1, 0.68, inset);
    _pill(6.3, y + 3.25, 1.5, 0.68, colorScheme.successContainer);
    _pill(1, y + 4.7, 2.2, 0.45, faint);
    _pill(1, y + 5.38, 2.8, 0.62, line);
    _pill(4.8, y + 4.7, 2.0, 0.45, faint);
    _pill(4.8, y + 5.38, 4.0, 0.62, line);
    return height;
  }

  double _outboundModeCard(double y) {
    const height = 4.4;
    _block(_rect(0, y, width, height), card);
    _pill(1, y + 0.9, 4, 0.7, line);
    final segment = (width - 2.6) / 3;
    for (var i = 0; i < 3; i++) {
      final x = 1 + i * (segment + 0.3);
      _pill(x, y + 2.1, segment, 1.6, i == 0 ? colorScheme.primary : inset);
      _dot(
        x + segment / 2,
        y + 2.9,
        0.3,
        i == 0 ? colorScheme.onPrimary : line,
      );
    }
    return height;
  }

  double _routingCard(double y) {
    const height = 7.2;
    _block(_rect(0, y, width, height), card);
    _pill(1, y + 0.85, 4.2, 0.68, line);
    _dot(width - 1.4, y + 1.18, 0.55, inset);
    _dot(width - 2.8, y + 1.18, 0.55, inset);

    final map = _rect(1, y + 2.0, width - 2, 3.25);
    _block(map, inset, extent: 2.6);
    _pill(2.0, y + 2.65, 2.8, 0.9, faint);
    _pill(6.8, y + 2.55, 3.4, 1.1, faint);
    _pill(11.4, y + 3.1, 3.1, 1.15, faint);

    final p0 = _rect(2.8, y + 3.9, 0, 0).topLeft;
    final p1 = _rect(width * 0.5, y + 2.85, 0, 0).topLeft;
    final p2 = _rect(width - 2.9, y + 3.7, 0, 0).topLeft;
    final route = Path()
      ..moveTo(p0.dx, p0.dy)
      ..quadraticBezierTo(
        (p0.dx + p1.dx) / 2,
        p1.dy - unit * 0.55,
        p1.dx,
        p1.dy,
      )
      ..quadraticBezierTo(
        (p1.dx + p2.dx) / 2,
        p1.dy - unit * 0.45,
        p2.dx,
        p2.dy,
      );
    canvas.drawPath(
      route,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = unit * 0.18
        ..strokeCap = StrokeCap.round
        ..color = colorScheme.primary
        ..maskFilter = blur,
    );
    _dot(2.8, y + 3.9, 0.36, colorScheme.primary);
    _dot(width * 0.5, y + 2.85, 0.42, colorScheme.primary);
    _dot(width - 2.9, y + 3.7, 0.36, colorScheme.primary);

    final col = (width - 2) / 3;
    for (var i = 0; i < 3; i++) {
      final cx = 1 + col * i + col / 2;
      _pill(cx - 1.1, y + 5.7, 2.2, 0.38, faint);
      _pill(cx - 1.5, y + 6.28, 3.0, 0.52, line);
    }
    return height;
  }

  double _memoryCard(double y) {
    const height = 5.4;
    final rect = _rect(0, y, width, height);
    _block(rect, card);
    _pill(1, y + 0.85, 3.8, 0.68, line);
    _dot(width - 1.3, y + 1.18, 0.32, faint);
    _pill(1, y + 1.9, 4.6, 0.85, text);
    _speedGraph(
      _rect(1, y + 3.05, width - 2, 1.75),
      phase: 0.7,
      color: colorScheme.primary,
    );
    return height;
  }

  double _usageTodayCard(double y) {
    const height = 6.2;
    final rect = _rect(0, y, width, height);
    _block(rect, card);
    _pill(1, y + 0.85, 3.6, 0.68, line);
    _pill(width - 6.2, y + 0.72, 5.2, 1.0, inset);
    _pill(width - 6.0, y + 0.85, 1.65, 0.74, card);
    _pill(1, y + 2.15, 4.8, 0.95, text);
    _dot(1.35, y + 4.35, 0.3, colorScheme.primary);
    _pill(2.0, y + 4.15, 2.3, 0.45, line);
    _dot(5.25, y + 4.35, 0.3, colorScheme.primary.withValues(alpha: 0.42));
    _pill(5.9, y + 4.15, 2.3, 0.45, line);

    canvas
      ..save()
      ..clipPath(_shape(5).getOuterPath(rect));
    final center = Offset(rect.right - unit * 0.4, rect.bottom - unit * 0.2);
    final radius = unit * 4.0;
    final arcBox = Rect.fromCircle(center: center, radius: radius);
    canvas.drawArc(
      arcBox,
      math.pi,
      math.pi / 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = unit * 0.55
        ..strokeCap = StrokeCap.round
        ..color = colorScheme.primary.withValues(alpha: 0.25)
        ..maskFilter = blur,
    );
    canvas.drawArc(
      arcBox,
      math.pi,
      math.pi * 0.32,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = unit * 0.55
        ..strokeCap = StrokeCap.round
        ..color = colorScheme.primary
        ..maskFilter = blur,
    );
    canvas.restore();
    return height;
  }

  double _networkSpeedCard(double y) {
    const height = 5.8;
    _block(_rect(0, y, width, height), card);
    _pill(1, y + 0.9, 4.5, 0.7, line);
    final tileWidth = (width - 2.6) / 2;
    for (var i = 0; i < 2; i++) {
      final x = 1 + i * (tileWidth + 0.6);
      final tile = _rect(x, y + 2.1, tileWidth, 2.9);
      _block(tile, inset, extent: 2.9);
      _pill(x + 0.6, y + 2.65, 2.4, 0.7, line);
      _speedGraph(
        tile,
        phase: i * 1.7,
        color: i == 0
            ? colorScheme.primary.withValues(alpha: 0.5)
            : colorScheme.primary,
      );
    }
    return height;
  }

  double _vpnCard(double y) {
    const height = 3.0;
    _block(_rect(0, y, width, height), card);
    _dot(1.9, y + 1.5, 0.9, colorScheme.primary);
    _pill(3.4, y + 1.1, 2.4, 0.8, line);
    _pill(width - 3.6, y + 0.8, 2.6, 1.4, colorScheme.primary);
    _dot(width - 1.7, y + 1.5, 0.55, colorScheme.onPrimary);
    return height;
  }

  double _compactListCard(double y) {
    const height = 4.2;
    _block(_rect(0, y, width, height), card);
    _pill(1, y + 0.85, 3.8, 0.68, line);
    _pill(1, y + 2.05, 5.2, 0.72, text);
    _pill(1, y + 3.05, 3.4, 0.48, faint);
    _dot(width - 1.4, y + 2.5, 0.55, colorScheme.primary);
    return height;
  }

  double _metricCard(double y) {
    const height = 3.8;
    _block(_rect(0, y, width, height), card);
    _pill(1, y + 0.85, 3.6, 0.68, line);
    _pill(1, y + 2.05, 5.8, 0.82, text);
    return height;
  }

  void _speedGraph(Rect tile, {required double phase, required Color color}) {
    const steps = 16;
    final path = Path();
    for (var i = 0; i <= steps; i++) {
      final x = tile.left + tile.width * i / steps;
      final y =
          tile.top +
          tile.height * 0.68 +
          math.sin(i * 0.9 + phase) * unit * 0.35;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    final area = Path.from(path)
      ..lineTo(tile.right, tile.bottom)
      ..lineTo(tile.left, tile.bottom)
      ..close();
    canvas
      ..save()
      ..clipPath(_shape(2.9).getOuterPath(tile))
      ..drawPath(
        area,
        Paint()
          ..color = color.withValues(alpha: color.a * 0.2)
          ..maskFilter = blur,
      )
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = unit * 0.15
          ..color = color
          ..maskFilter = blur,
      )
      ..restore();
  }

  void _proxies(double top) {
    var y = top;
    for (var i = 0; i < 9; i++) {
      _block(_rect(0, y, width, 2.6), card);
      _dot(1.5, y + 1.3, 0.8, inset);
      _pill(3, y + 0.6, 3 + i % 3, 0.7, line);
      _pill(3, y + 1.55, 4, 0.5, faint);
      _pill(width - 4.4, y + 1.05, 1.8, 0.5, faint);
      _dot(width - 1.3, y + 1.3, 0.55, inset);
      y += 2.6 + _gap;
    }
  }

  void _profiles(double top) {
    var y = top;
    for (var i = 0; i < 3; i++) {
      _block(_rect(0, y, width, 2.8), card);
      _pill(1, y + 0.7, 3.4 - i * 0.6, 0.75, line);
      _pill(
        4.8 - i * 0.6,
        y + 0.72,
        2.6,
        0.7,
        colorScheme.primary.withValues(alpha: 0.16),
      );
      _pill(1, y + 1.7, 3, 0.5, faint);
      _pill(width - 4.1, y + 1.15, 1.6, 0.5, faint);
      if (i == 0) {
        _dot(width - 1.4, y + 1.4, 0.6, colorScheme.primary);
      }
      y += 2.8 + _gap;
    }
  }

  void _tools(double top) {
    const rowHeight = 2.4;
    var y = top;
    for (final rows in [4, 7]) {
      _pill(0.8, y + 0.2, 1.6 + rows * 0.15, 0.5, faint);
      y += 1.3;
      _block(_rect(0, y, width, rows * rowHeight), card);
      for (var i = 0; i < rows; i++) {
        final row = y + i * rowHeight;
        if (filledIcons) {
          _block(
            _rect(0.75, row + rowHeight / 2 - 0.58, 1.16, 1.16),
            colorScheme.primary.withValues(alpha: 0.22),
            extent: 1.2,
          );
          _dot(1.33, row + rowHeight / 2, 0.28, colorScheme.primary);
        } else {
          _dot(1.3, row + rowHeight / 2, 0.45, line);
        }
        _pill(2.6, row + 0.85, 4 + (i * 3 + rows) % 4, 0.7, line);
        if (i < rows - 1) {
          canvas.drawRect(
            _rect(2.6, row + rowHeight - 0.03, width - 3.4, 0.06),
            Paint()
              ..color = faint
              ..maskFilter = blur,
          );
        }
      }
      y += rows * rowHeight + _gap * 2;
    }
  }
}
