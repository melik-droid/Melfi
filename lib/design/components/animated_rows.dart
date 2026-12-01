import 'package:material_ui/material_ui.dart';

import '../tokens.dart';

/// A column whose rows open when they arrive and close when they leave.
///
/// The first build and a changed [identity] show [items] as given: a whole new
/// list (another month, another filter) does not move row by row.
class AnimatedRows<T> extends StatefulWidget {
  const AnimatedRows({
    super.key,
    required this.items,
    required this.keyOf,
    required this.builder,
    this.identity,
  });

  final List<T> items;

  /// What makes an item the same one across builds.
  final Object Function(T item) keyOf;

  /// Builds one row; [first] is true for the topmost, leaving rows included.
  final Widget Function(BuildContext context, T item, bool first) builder;

  final Object? identity;

  @override
  State<AnimatedRows<T>> createState() => _AnimatedRowsState<T>();
}

class _Row<T> {
  _Row(this.key, this.item, this.epoch, [this.controller]);

  final Object key;
  T item;

  /// Tells a key that came back from the row that was closing under it.
  final int epoch;

  /// Null while the row rests.
  AnimationController? controller;

  /// What the row showed when it started to leave.
  Widget? kept;

  bool get leaving => kept != null;
}

class _AnimatedRowsState<T> extends State<AnimatedRows<T>>
    with TickerProviderStateMixin {
  int _epochs = 0;
  late List<_Row<T>> _rows = _resting();

  List<_Row<T>> _resting() => [
    for (final item in widget.items) _Row(widget.keyOf(item), item, _epochs++),
  ];

  @override
  void didUpdateWidget(AnimatedRows<T> old) {
    super.didUpdateWidget(old);
    if (widget.identity != old.identity) {
      for (final row in _rows) {
        row.controller?.dispose();
      }
      _rows = _resting();
      return;
    }
    if (context.reduceMotion) {
      _settle();
      return;
    }

    final staying = {
      for (final row in _rows)
        if (!row.leaving) row.key: row,
    };
    final next = <_Row<T>>[];
    for (final item in widget.items) {
      final key = widget.keyOf(item);
      final row = staying.remove(key);
      if (row != null) {
        next.add(row..item = item);
      } else {
        // A new row, also one whose predecessor is still closing.
        final added = _Row<T>(key, item, _epochs++, _controller(0));
        next.add(added);
        _run(added, forward: true);
      }
    }

    // Leaving rows keep their place behind the row they followed.
    var after = 0;
    for (var i = 0; i < _rows.length; i++) {
      final row = _rows[i];
      if (!row.leaving && !staying.containsKey(row.key)) {
        final at = next.indexOf(row);
        if (at >= 0) after = at + 1;
        continue;
      }
      if (!row.leaving) {
        row.kept = old.builder(context, row.item, i == 0);
        row.controller ??= _controller(1);
        _run(row, forward: false);
      }
      next.insert(after++, row);
    }
    _rows = next;
  }

  /// Shows [AnimatedRows.items] with nothing moving. Rows that stay are the
  /// same rows, so they keep their state and the focus.
  void _settle() {
    final staying = {
      for (final row in _rows)
        if (!row.leaving) row.key: row,
    };
    final next = <_Row<T>>[];
    for (final item in widget.items) {
      final key = widget.keyOf(item);
      final row = staying[key];
      next.add(row == null ? _Row(key, item, _epochs++) : (row..item = item));
    }
    for (final row in _rows) {
      row.controller?.dispose();
      row.controller = null;
    }
    _rows = next;
  }

  AnimationController _controller(double value) =>
      AnimationController(vsync: this, value: value, duration: Motion.fold);

  void _run(_Row<T> row, {required bool forward}) {
    final controller = row.controller!;
    final done = forward ? controller.forward() : controller.reverse();
    // The future completes only if the run was not cut short.
    done.then((_) {
      if (!mounted || row.controller != controller) return;
      setState(() {
        if (!forward) _rows.remove(row);
        row.controller = null;
      });
      controller.dispose();
    });
  }

  @override
  void dispose() {
    for (final row in _rows) {
      row.controller?.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, row) in _rows.indexed) _wrap(context, row, i == 0),
    ],
  );

  /// The same widgets around a resting row and a moving one, so that a row
  /// keeps its state when it starts to move.
  Widget _wrap(BuildContext context, _Row<T> row, bool first) {
    final moving = row.controller;
    final Animation<double> size = moving == null
        ? kAlwaysCompleteAnimation
        // The curve runs the same way whether the row opens or closes.
        : CurvedAnimation(
            parent: moving,
            curve: Motion.ui,
            reverseCurve: Motion.ui.flipped,
          );
    return SizeTransition(
      key: ValueKey((row.key, row.epoch)),
      sizeFactor: size,
      alignment: Alignment.topCenter,
      child: FadeTransition(
        opacity: size,
        child: IgnorePointer(
          ignoring: row.leaving,
          child: ExcludeSemantics(
            excluding: row.leaving,
            child: row.kept ?? widget.builder(context, row.item, first),
          ),
        ),
      ),
    );
  }
}
