import 'dart:async';

import 'package:flutter/material.dart';
import 'package:portfolio/shared/widgets/app_navbar.dart';

/// Loads a `deferred as` library, then builds its page. Keeps heavy demo
/// pages out of the initial JS bundle so the landing page loads faster.
class DeferredPage extends StatefulWidget {
  const DeferredPage({super.key, required this.load, required this.builder});

  final Future<void> Function() load;
  final WidgetBuilder builder;

  /// Whether any deferred library load tracked via [trackLoad] is in flight.
  static bool get hasPendingLoads => _pending.isNotEmpty;

  /// Waits for any in-flight deferred library loads started via [trackLoad].
  static Future<void> waitForPendingLoads() async {
    while (_pending.isNotEmpty) {
      await Future.wait(List<Future<void>>.of(_pending));
    }
  }

  /// Runs [load] in [Zone.root] so Dart VM's deferred-library completion queue
  /// never binds to an ephemeral test zone, and tracks it while in flight.
  static Future<void> trackLoad(Future<void> Function() load) {
    return Zone.root.run(() {
      final future = load();
      _pending.add(future);
      future.then<void>(
        (_) => _pending.remove(future),
        onError: (Object _) => _pending.remove(future),
      );
      return future;
    });
  }

  static final _pending = <Future<void>>{};

  @override
  State<DeferredPage> createState() => _DeferredPageState();
}

class _DeferredPageState extends State<DeferredPage> {
  static final _done = <Future<void> Function()>{};
  late final Future<void>? _loaded = _done.contains(widget.load)
      ? null
      : DeferredPage.trackLoad(() async {
          await widget.load();
          _done.add(widget.load);
        });

  @override
  Widget build(BuildContext context) {
    if (_loaded == null) return widget.builder(context);
    return FutureBuilder<void>(
      future: _loaded,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.done && !snap.hasError) {
          return widget.builder(context);
        }
        return Padding(
          padding: const EdgeInsets.only(top: AppNavbar.height),
          child: Center(
            child: snap.hasError
                ? const Text("This page couldn't load. Please refresh.")
                : const CircularProgressIndicator(),
          ),
        );
      },
    );
  }
}
