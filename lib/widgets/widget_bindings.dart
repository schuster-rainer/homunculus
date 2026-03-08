import 'package:flutter/material.dart';

import '../engine/donjure/types.dart';
import '../engine/lisp_engine.dart';

// ============================================================
// Widget Binding System
//
// Widgets are registered declaratively. The engine handles
// keyword extraction, type coercion, and child widget resolution
// automatically. The LLM only needs to add one entry to the
// registry to bind a new widget.
// ============================================================

/// Coerces Lisp values to Dart types that Flutter expects.
class Coerce {
  static double? toDouble(dynamic v) => (v as num?)?.toDouble();
  static int? toInt(dynamic v) => (v as num?)?.toInt();
  static bool toBool(dynamic v) => v == true;
  static String toStr(dynamic v) => v?.toString() ?? '';

  static Color? toColor(dynamic v) {
    if (v is int) return Color(v);
    if (v is String) {
      switch (v) {
        case 'red':
          return Colors.red;
        case 'blue':
          return Colors.blue;
        case 'green':
          return Colors.green;
        case 'white':
          return Colors.white;
        case 'black':
          return Colors.black;
        case 'grey':
        case 'gray':
          return Colors.grey;
        case 'orange':
          return Colors.orange;
        case 'purple':
          return Colors.purple;
        case 'yellow':
          return Colors.yellow;
        case 'transparent':
          return Colors.transparent;
      }
      // Hex: "0xFF336699" or "#336699"
      if (v.startsWith('#')) {
        return Color(int.parse('FF${v.substring(1)}', radix: 16));
      }
      if (v.startsWith('0x')) return Color(int.parse(v));
    }
    return null;
  }

  static MainAxisAlignment toMainAxis(dynamic v) => switch (v) {
        'center' => MainAxisAlignment.center,
        'end' => MainAxisAlignment.end,
        'space-between' => MainAxisAlignment.spaceBetween,
        'space-around' => MainAxisAlignment.spaceAround,
        'space-evenly' => MainAxisAlignment.spaceEvenly,
        _ => MainAxisAlignment.start,
      };

  static CrossAxisAlignment toCrossAxis(dynamic v) => switch (v) {
        'center' => CrossAxisAlignment.center,
        'end' => CrossAxisAlignment.end,
        'stretch' => CrossAxisAlignment.stretch,
        _ => CrossAxisAlignment.start,
      };

  static FontWeight? toFontWeight(dynamic v) => switch (v) {
        'bold' || true => FontWeight.bold,
        'w100' => FontWeight.w100,
        'w200' => FontWeight.w200,
        'w300' => FontWeight.w300,
        'w400' => FontWeight.w400,
        'w500' => FontWeight.w500,
        'w600' => FontWeight.w600,
        'w700' => FontWeight.w700,
        'w800' => FontWeight.w800,
        'w900' => FontWeight.w900,
        _ => null,
      };

  static EdgeInsets toEdgeInsets(dynamic v) {
    if (v is num) return EdgeInsets.all(v.toDouble());
    if (v is List) {
      return switch (v.length) {
        1 => EdgeInsets.all((v[0] as num).toDouble()),
        2 => EdgeInsets.symmetric(
            vertical: (v[0] as num).toDouble(),
            horizontal: (v[1] as num).toDouble()),
        4 => EdgeInsets.fromLTRB(
            (v[0] as num).toDouble(),
            (v[1] as num).toDouble(),
            (v[2] as num).toDouble(),
            (v[3] as num).toDouble()),
        _ => EdgeInsets.zero,
      };
    }
    return EdgeInsets.zero;
  }

  static TextAlign? toTextAlign(dynamic v) => switch (v) {
        'center' => TextAlign.center,
        'right' || 'end' => TextAlign.right,
        'justify' => TextAlign.justify,
        'left' || 'start' => TextAlign.left,
        _ => null,
      };

  static Alignment toAlignment(dynamic v) => switch (v) {
        'center' => Alignment.center,
        'top-left' => Alignment.topLeft,
        'top-center' => Alignment.topCenter,
        'top-right' => Alignment.topRight,
        'center-left' => Alignment.centerLeft,
        'center-right' => Alignment.centerRight,
        'bottom-left' => Alignment.bottomLeft,
        'bottom-center' => Alignment.bottomCenter,
        'bottom-right' => Alignment.bottomRight,
        _ => Alignment.center,
      };

  /// Extracts positional args and keyword args from a flat arg list.
  /// Keywords start with ':' — e.g. (text "Hello" :size 24 :bold true)
  static (List<dynamic>, Map<String, dynamic>) extractKeywords(
      List<dynamic> args) {
    final positional = <dynamic>[];
    final named = <String, dynamic>{};
    int i = 0;
    while (i < args.length) {
      final a = args[i];
      // Keywords can arrive as String ":foo" or as Sym(":foo")
      final keyName = _keywordName(a);
      if (keyName != null && i < args.length - 1) {
        named[keyName] = args[i + 1];
        i += 2;
      } else {
        positional.add(a);
        i++;
      }
    }
    return (positional, named);
  }

  /// Extract keyword name from a keyword arg, or null if not a keyword.
  static String? _keywordName(dynamic a) {
    if (a is String && a.startsWith(':')) return a.substring(1);
    // DjKeyword from Donjure engine
    if (a is DjKeyword) return a.name;
    // Sym from nukata engine — has a .name property
    if (a.runtimeType.toString() == 'Sym') {
      final name = (a as dynamic).name as String;
      if (name.startsWith(':')) return name.substring(1);
    }
    return null;
  }
}

// ============================================================
// Widget Registry — one function per widget, clean and minimal
// ============================================================

void installWidgetBindings(LispEngine engine) {
  final e = Coerce.extractKeywords;

  // --- Layout ---

  engine.defineFunction('column', (args) {
    final (children, kw) = e(args);
    return Column(
      mainAxisAlignment: Coerce.toMainAxis(kw['align']),
      crossAxisAlignment: Coerce.toCrossAxis(kw['cross']),
      mainAxisSize: kw['fit'] == 'min' ? MainAxisSize.min : MainAxisSize.max,
      children: children.whereType<Widget>().toList(),
    );
  });

  engine.defineFunction('row', (args) {
    final (children, kw) = e(args);
    return Row(
      mainAxisAlignment: Coerce.toMainAxis(kw['align']),
      crossAxisAlignment: Coerce.toCrossAxis(kw['cross']),
      mainAxisSize: kw['fit'] == 'min' ? MainAxisSize.min : MainAxisSize.max,
      children: children.whereType<Widget>().toList(),
    );
  });

  engine.defineFunction('stack', (args) {
    final (children, kw) = e(args);
    return Stack(
      alignment: Coerce.toAlignment(kw['align']),
      children: children.whereType<Widget>().toList(),
    );
  });

  engine.defineFunction('center', (args) {
    final (pos, _) = e(args);
    return Center(child: pos.whereType<Widget>().firstOrNull);
  });

  engine.defineFunction('padding', (args) {
    final (pos, kw) = e(args);
    return Padding(
      padding: Coerce.toEdgeInsets(kw['all'] ?? kw['insets'] ?? 8),
      child: pos.whereType<Widget>().firstOrNull,
    );
  });

  engine.defineFunction('sized-box', (args) {
    final (pos, kw) = e(args);
    return SizedBox(
      width: Coerce.toDouble(kw['width']),
      height: Coerce.toDouble(kw['height']),
      child: pos.whereType<Widget>().firstOrNull,
    );
  });

  engine.defineFunction('expanded', (args) {
    final (pos, kw) = e(args);
    return Expanded(
      flex: Coerce.toInt(kw['flex']) ?? 1,
      child: pos.whereType<Widget>().first,
    );
  });

  engine.defineFunction('align', (args) {
    final (pos, kw) = e(args);
    return Align(
      alignment: Coerce.toAlignment(kw['to'] ?? 'center'),
      child: pos.whereType<Widget>().firstOrNull,
    );
  });

  engine.defineFunction('wrap', (args) {
    final (children, kw) = e(args);
    return Wrap(
      spacing: Coerce.toDouble(kw['spacing']) ?? 0,
      runSpacing: Coerce.toDouble(kw['run-spacing']) ?? 0,
      children: children.whereType<Widget>().toList(),
    );
  });

  // --- Content ---

  engine.defineFunction('text', (args) {
    final (pos, kw) = e(args);
    return Text(
      pos.isNotEmpty ? pos[0].toString() : '',
      textAlign: Coerce.toTextAlign(kw['align']),
      maxLines: Coerce.toInt(kw['max-lines']),
      overflow: kw['overflow'] == 'ellipsis' ? TextOverflow.ellipsis : null,
      style: TextStyle(
        fontSize: Coerce.toDouble(kw['size']),
        fontWeight: Coerce.toFontWeight(kw['bold'] ?? kw['weight']),
        color: Coerce.toColor(kw['color']),
        fontStyle: kw['italic'] == true ? FontStyle.italic : null,
        decoration:
            kw['underline'] == true ? TextDecoration.underline : null,
        letterSpacing: Coerce.toDouble(kw['letter-spacing']),
        height: Coerce.toDouble(kw['line-height']),
      ),
    );
  });

  engine.defineFunction('icon', (args) {
    final (pos, kw) = e(args);
    final name = pos.isNotEmpty ? pos[0].toString() : 'error';
    return Icon(
      _resolveIcon(name),
      size: Coerce.toDouble(kw['size']),
      color: Coerce.toColor(kw['color']),
    );
  });

  engine.defineFunction('image', (args) {
    final (pos, kw) = e(args);
    final src = pos.isNotEmpty ? pos[0].toString() : '';
    if (src.startsWith('http')) {
      return Image.network(src,
          width: Coerce.toDouble(kw['width']),
          height: Coerce.toDouble(kw['height']),
          fit: _resolveBoxFit(kw['fit']));
    }
    return Image.asset(src,
        width: Coerce.toDouble(kw['width']),
        height: Coerce.toDouble(kw['height']),
        fit: _resolveBoxFit(kw['fit']));
  });

  // --- Containers ---

  engine.defineFunction('container', (args) {
    final (pos, kw) = e(args);
    return Container(
      width: Coerce.toDouble(kw['width']),
      height: Coerce.toDouble(kw['height']),
      padding:
          kw['padding'] != null ? Coerce.toEdgeInsets(kw['padding']) : null,
      margin:
          kw['margin'] != null ? Coerce.toEdgeInsets(kw['margin']) : null,
      decoration: _buildDecoration(kw),
      child: pos.whereType<Widget>().firstOrNull,
    );
  });

  engine.defineFunction('card', (args) {
    final (pos, kw) = e(args);
    return Card(
      elevation: Coerce.toDouble(kw['elevation']) ?? 1,
      color: Coerce.toColor(kw['color']),
      child: Padding(
        padding: Coerce.toEdgeInsets(kw['padding'] ?? 12),
        child: pos.length == 1
            ? pos.first as Widget
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: pos.whereType<Widget>().toList()),
      ),
    );
  });

  engine.defineFunction('list-tile', (args) {
    final (_, kw) = e(args);
    return ListTile(
      title: kw['title'] is Widget
          ? kw['title']
          : Text(Coerce.toStr(kw['title'])),
      subtitle: kw['subtitle'] is Widget
          ? kw['subtitle']
          : kw['subtitle'] != null
              ? Text(Coerce.toStr(kw['subtitle']))
              : null,
      leading: kw['leading'] as Widget?,
      trailing: kw['trailing'] as Widget?,
    );
  });

  // --- Scrolling ---

  engine.defineFunction('scroll', (args) {
    final (children, kw) = e(args);
    return SingleChildScrollView(
      scrollDirection:
          kw['horizontal'] == true ? Axis.horizontal : Axis.vertical,
      padding:
          kw['padding'] != null ? Coerce.toEdgeInsets(kw['padding']) : null,
      child: children.length == 1
          ? children.first as Widget
          : Column(children: children.whereType<Widget>().toList()),
    );
  });

  engine.defineFunction('list-view', (args) {
    final (children, kw) = e(args);
    return ListView(
      padding:
          kw['padding'] != null ? Coerce.toEdgeInsets(kw['padding']) : null,
      children: children.whereType<Widget>().toList(),
    );
  });

  // --- Scaffold / Structure ---

  engine.defineFunction('scaffold', (args) {
    final (_, kw) = e(args);
    return Scaffold(
      appBar: kw['title'] != null
          ? AppBar(
              title: kw['title'] is Widget
                  ? kw['title']
                  : Text(Coerce.toStr(kw['title'])),
              backgroundColor: Coerce.toColor(kw['bar-color']),
            )
          : null,
      body: kw['body'] as Widget?,
      floatingActionButton: kw['fab'] as Widget?,
      backgroundColor: Coerce.toColor(kw['bg']),
    );
  });

  engine.defineFunction('safe-area', (args) {
    final (pos, _) = e(args);
    return SafeArea(child: pos.whereType<Widget>().first);
  });

  engine.defineFunction('divider', (_) => const Divider());
  engine.defineFunction('spacer', (_) => const Spacer());

  // --- Interactive ---

  engine.defineFunction('button', (args) {
    final (pos, kw) = e(args);
    final label = pos.isNotEmpty ? pos[0] : 'Button';
    final child = label is Widget ? label : Text(label.toString());

    return switch (kw['style']) {
      'outline' => OutlinedButton(onPressed: null, child: child),
      'text' => TextButton(onPressed: null, child: child),
      _ => ElevatedButton(onPressed: null, child: child),
    };
  });

  engine.defineFunction('icon-button', (args) {
    final (pos, kw) = e(args);
    final name = pos.isNotEmpty ? pos[0].toString() : 'add';
    return IconButton(
      icon: Icon(_resolveIcon(name), color: Coerce.toColor(kw['color'])),
      iconSize: Coerce.toDouble(kw['size']) ?? 24,
      onPressed: null,
    );
  });

  engine.defineFunction('text-field', (args) {
    final (_, kw) = e(args);
    return TextField(
      decoration: InputDecoration(
        labelText: kw['label']?.toString(),
        hintText: kw['hint']?.toString(),
        prefixIcon: kw['icon'] != null
            ? Icon(_resolveIcon(kw['icon'].toString()))
            : null,
      ),
      obscureText: Coerce.toBool(kw['obscure']),
    );
  });

  engine.defineFunction('switch-widget', (args) {
    final (_, kw) = e(args);
    return Switch(
      value: Coerce.toBool(kw['value']),
      onChanged: null,
    );
  });

  engine.defineFunction('slider', (args) {
    final (_, kw) = e(args);
    return Slider(
      value: Coerce.toDouble(kw['value']) ?? 0,
      min: Coerce.toDouble(kw['min']) ?? 0,
      max: Coerce.toDouble(kw['max']) ?? 1,
      onChanged: null,
    );
  });

  engine.defineFunction('checkbox', (args) {
    final (_, kw) = e(args);
    return Checkbox(
      value: Coerce.toBool(kw['value']),
      onChanged: null,
    );
  });

  // --- Gesture ---

  engine.defineFunction('gesture', (args) {
    final (pos, _) = e(args);
    return GestureDetector(
      child: pos.whereType<Widget>().firstOrNull,
    );
  });

  engine.defineFunction('inkwell', (args) {
    final (pos, kw) = e(args);
    return InkWell(
      borderRadius: kw['radius'] != null
          ? BorderRadius.circular(Coerce.toDouble(kw['radius'])!)
          : null,
      child: pos.whereType<Widget>().firstOrNull,
    );
  });

  // --- Decoration / Visual ---

  engine.defineFunction('opacity', (args) {
    final (pos, kw) = e(args);
    return Opacity(
      opacity: Coerce.toDouble(kw['value']) ?? 1.0,
      child: pos.whereType<Widget>().firstOrNull,
    );
  });

  engine.defineFunction('clip-rrect', (args) {
    final (pos, kw) = e(args);
    return ClipRRect(
      borderRadius:
          BorderRadius.circular(Coerce.toDouble(kw['radius']) ?? 8),
      child: pos.whereType<Widget>().firstOrNull,
    );
  });

  engine.defineFunction('rotate', (args) {
    final (pos, kw) = e(args);
    return Transform.rotate(
      angle: Coerce.toDouble(kw['angle']) ?? 0,
      child: pos.whereType<Widget>().firstOrNull,
    );
  });

  engine.defineFunction('scale', (args) {
    final (pos, kw) = e(args);
    return Transform.scale(
      scale: Coerce.toDouble(kw['factor']) ?? 1.0,
      child: pos.whereType<Widget>().firstOrNull,
    );
  });

  // --- Utility functions ---

  engine.defineFunction('str', (args) {
    return args.map((a) => a?.toString() ?? '').join();
  });

  engine.defineFunction('string-append', (args) {
    return args.map((a) => a?.toString() ?? '').join();
  });

  engine.defineFunction('number->string', (args) {
    return args.first?.toString() ?? '';
  });

  engine.defineFunction('string->number', (args) {
    return num.tryParse(args.first?.toString() ?? '');
  });

  // --- LLM-generated bindings below this line ---
}

// ============================================================
// Private Helpers
// ============================================================

BoxDecoration? _buildDecoration(Map<String, dynamic> kw) {
  final color = Coerce.toColor(kw['bg']);
  final radius = Coerce.toDouble(kw['radius']);
  final borderColor = Coerce.toColor(kw['border-color']);
  final borderWidth = Coerce.toDouble(kw['border-width']);

  if (color == null && radius == null && borderColor == null) return null;

  return BoxDecoration(
    color: color,
    borderRadius: radius != null ? BorderRadius.circular(radius) : null,
    border: borderColor != null
        ? Border.all(color: borderColor, width: borderWidth ?? 1)
        : null,
  );
}

BoxFit? _resolveBoxFit(dynamic v) => switch (v) {
      'cover' => BoxFit.cover,
      'contain' => BoxFit.contain,
      'fill' => BoxFit.fill,
      'fit-width' => BoxFit.fitWidth,
      'fit-height' => BoxFit.fitHeight,
      'none' => BoxFit.none,
      _ => null,
    };

IconData _resolveIcon(String name) {
  const map = <String, IconData>{
    'add': Icons.add,
    'remove': Icons.remove,
    'delete': Icons.delete,
    'edit': Icons.edit,
    'save': Icons.save,
    'close': Icons.close,
    'check': Icons.check,
    'search': Icons.search,
    'settings': Icons.settings,
    'home': Icons.home,
    'person': Icons.person,
    'star': Icons.star,
    'favorite': Icons.favorite,
    'arrow-back': Icons.arrow_back,
    'arrow-forward': Icons.arrow_forward,
    'menu': Icons.menu,
    'more': Icons.more_vert,
    'refresh': Icons.refresh,
    'send': Icons.send,
    'share': Icons.share,
    'info': Icons.info,
    'warning': Icons.warning,
    'error': Icons.error,
    'visibility': Icons.visibility,
    'visibility-off': Icons.visibility_off,
    'lock': Icons.lock,
    'email': Icons.email,
    'phone': Icons.phone,
    'camera': Icons.camera_alt,
    'image': Icons.image,
    'download': Icons.download,
    'upload': Icons.upload,
    'copy': Icons.copy,
    'link': Icons.link,
    'calendar': Icons.calendar_today,
    'clock': Icons.access_time,
    'location': Icons.location_on,
    'map': Icons.map,
    'notification': Icons.notifications,
    'dark-mode': Icons.dark_mode,
    'light-mode': Icons.light_mode,
    'play': Icons.play_arrow,
    'pause': Icons.pause,
    'stop': Icons.stop,
  };
  return map[name] ?? Icons.help_outline;
}
