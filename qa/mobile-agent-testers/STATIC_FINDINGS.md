# Static QA findings — not runtime verified
Source: lib/main.dart and test/widget_test.dart on main.

- High: HomeScreen uses if (_isVpnActive) ... else if (_dangerousNetworkSsid != null ...), hiding the dangerous network banner when VPN is active. VPN does not eliminate all local network threats. Regression: show independent VPN and threat states.
- Medium: main logs authService.currentUser and notification payload/SSID. Remove or redact sensitive diagnostics, especially release builds. Regression: no account or network identifiers in logs.
- High: startup summary prints monitoring RUNNING unconditionally despite preference gates and caught initialization errors. Regression: status reflects actual service state, including disabled/error.
- Medium: startup location-denial callback force-unwraps navigatorKey.currentContext. Verify lifecycle and guard null. Regression: deny permissions during cold launch.
- High coverage gap: existing widget tests assert MaterialApp presence, not detection correctness. Add isolated fixtures and physical-device lab tests. Existing tests may need Firebase/platform mocks; not executed.

No runtime findings confirmed. New isolated FeatureCard tests cover tap behavior, light/dark and narrow large-text layout; execution pending. No production Firebase access.
