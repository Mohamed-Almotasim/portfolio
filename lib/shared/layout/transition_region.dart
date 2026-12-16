import 'package:flutter/widgets.dart';

/// Semantic regions both experiences mark the same way, so a future
/// experience transition can pair "the header here" with "the header there".
enum TransitionRegionId { header, hero, content, footer }

/// Marks [child] as a [TransitionRegionId] region. Builds nothing of its own:
/// no layer, no registration, no state, so normal rendering never depends
/// on it. A transition looks regions up with [locate] when it needs them.
class TransitionRegion extends StatelessWidget {
  const TransitionRegion({super.key, required this.id, required this.child});

  final TransitionRegionId id;
  final Widget child;

  /// Global rects of the marked regions under [root] that are laid out,
  /// first occurrence per id. Walks the element tree, so call it outside
  /// build (e.g. from a transition's capture frame), not every frame.
  static Map<TransitionRegionId, Rect> locate(BuildContext root) {
    final found = <TransitionRegionId, Rect>{};
    void visit(Element e) {
      final w = e.widget;
      if (w is TransitionRegion && !found.containsKey(w.id)) {
        final box = e.findRenderObject();
        if (box is RenderBox && box.attached && box.hasSize) {
          found[w.id] = box.localToGlobal(Offset.zero) & box.size;
        }
      }
      e.visitChildElements(visit);
    }

    root.visitChildElements(visit);
    return found;
  }

  @override
  Widget build(BuildContext context) => child;
}
