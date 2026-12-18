import 'package:flutter/material.dart';
import 'package:portfolio/features/automation/automation_lab_bundle.dart'
    deferred as automation_lab;
import 'package:portfolio/shared/layout/deferred_page.dart';

bool _loaded = false;
Future<void>? _loading;

/// True once the deferred Automation Lab JS chunk has finished loading.
bool get isAutomationLabLoaded => _loaded;

/// Loads the deferred Automation Lab library once; safe to call repeatedly.
Future<void> loadAutomationLab() {
  if (_loaded) return Future<void>.value();
  return _loading ??= DeferredPage.trackLoad(() async {
    try {
      await automation_lab.loadLibrary();
      _loaded = true;
    } catch (_) {
      _loading = null;
      rethrow;
    }
  });
}

Widget _deferred(WidgetBuilder builder) {
  if (_loaded) return builder(const _UnusedContext());
  return DeferredPage(load: loadAutomationLab, builder: builder);
}

// Placeholder never passed to widgets; [builder] receives a real context only
// inside [DeferredPage], while synchronous builders ignore the parameter.
class _UnusedContext implements BuildContext {
  const _UnusedContext();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget buildAutomationShell({
  required String location,
  required Widget child,
}) => _deferred(
  (_) => automation_lab.AutomationShell(location: location, child: child),
);

Widget buildAutomationHome({String? open}) =>
    _deferred((_) => automation_lab.AutomationPage(open: open));

Widget buildAutomationContact() =>
    _deferred((_) => automation_lab.AutomationContactPage());

Widget buildAutomationNotFound({required String path}) =>
    _deferred((_) => automation_lab.AutomationNotFoundPage(path: path));
