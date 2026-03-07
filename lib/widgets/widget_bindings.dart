import 'package:flutter/material.dart';

import '../engine/lisp_engine.dart';

// ============================================================
// This file is managed by the LLM. It adds bindings as needed.
// Do not manually edit unless fixing an LLM-introduced error.
// ============================================================

void installWidgetBindings(LispEngine engine) {
  // Keyword argument extraction helper
  (List<dynamic>, Map<String, dynamic>) extractKeywords(List<dynamic> args) {
    final positional = <dynamic>[];
    final named = <String, dynamic>{};
    int i = 0;
    while (i < args.length) {
      if (args[i] is String && (args[i] as String).startsWith(':')) {
        named[(args[i] as String).substring(1)] = args[i + 1];
        i += 2;
      } else {
        positional.add(args[i]);
        i++;
      }
    }
    return (positional, named);
  }

  // --- Seed bindings (examples for the LLM to learn the pattern) ---

  engine.defineFunction('text', (args) {
    final (pos, kw) = extractKeywords(args);
    final content = pos.isNotEmpty ? pos[0].toString() : '';
    return Text(
      content,
      style: TextStyle(
        fontSize: (kw['size'] as num?)?.toDouble(),
        fontWeight: kw['bold'] == true ? FontWeight.bold : null,
        color: kw['color'] is int ? Color(kw['color'] as int) : null,
      ),
    );
  });

  engine.defineFunction('column', (args) {
    final (children, kw) = extractKeywords(args);
    return Column(
      mainAxisAlignment: kw['align'] == 'center'
          ? MainAxisAlignment.center
          : MainAxisAlignment.start,
      children: children.whereType<Widget>().toList(),
    );
  });

  engine.defineFunction('row', (args) {
    final (children, kw) = extractKeywords(args);
    return Row(
      mainAxisAlignment: kw['align'] == 'center'
          ? MainAxisAlignment.center
          : MainAxisAlignment.start,
      children: children.whereType<Widget>().toList(),
    );
  });

  engine.defineFunction('center', (args) {
    final (pos, _) = extractKeywords(args);
    return Center(child: pos.first as Widget);
  });

  engine.defineFunction('padding', (args) {
    final (pos, kw) = extractKeywords(args);
    final all = (kw['all'] as num?)?.toDouble() ?? 8.0;
    return Padding(
      padding: EdgeInsets.all(all),
      child: pos.first as Widget,
    );
  });

  engine.defineFunction('scaffold', (args) {
    final (_, kw) = extractKeywords(args);
    return Scaffold(
      appBar: kw['title'] != null
          ? AppBar(title: Text(kw['title'].toString()))
          : null,
      body: kw['body'] as Widget?,
    );
  });

  // --- LLM-generated bindings below this line ---

}
