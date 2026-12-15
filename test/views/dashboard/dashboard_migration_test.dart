import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Android migration combines speed and mode, inserts route, preserves other order',
    () {
      expect(
        migrateAndroidDashboardWidgets([
          'currentOutbound',
          'networkSpeed',
          'outboundMode',
          'serviceStatus',
          'memoryInfo',
        ]),
        [
          'currentOutbound',
          'outboundMode',
          'routing',
          'serviceStatus',
          'memoryInfo',
        ],
      );
      expect(
        migrateAndroidDashboardWidgets([
          'currentOutbound',
          'networkSpeed',
          'profiles',
        ]),
        ['currentOutbound', 'outboundMode', 'routing', 'profiles'],
      );
      expect(
        migrateAndroidDashboardWidgets([
          'currentOutbound',
          'routing',
          'outboundMode',
        ]),
        ['currentOutbound', 'routing', 'outboundMode'],
      );
      expect(
        AppSettingProps.fromJson({
          'dashboardLayoutVersion': 1,
          'dashboardWidgets': ['currentOutbound', 'outboundMode'],
        }).dashboardWidgets,
        [DashboardWidget.currentOutbound, DashboardWidget.outboundMode],
      );
    },
  );
}
