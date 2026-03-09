import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutterlisp/engine/donjure/types.dart';
import 'package:flutterlisp/engine/nukata/nukata_engine.dart';
import 'package:flutterlisp/widgets/widget_bindings.dart';

void main() {
  // ── Coerce unit tests ──────────────────────────────────────────────

  group('Coerce.toDouble', () {
    test('converts int', () => expect(Coerce.toDouble(42), 42.0));
    test('converts double', () => expect(Coerce.toDouble(3.14), 3.14));
    test('null returns null', () => expect(Coerce.toDouble(null), isNull));
  });

  group('Coerce.toInt', () {
    test('converts int', () => expect(Coerce.toInt(42), 42));
    test('converts double', () => expect(Coerce.toInt(3.7), 3));
    test('null returns null', () => expect(Coerce.toInt(null), isNull));
  });

  group('Coerce.toBool', () {
    test('true → true', () => expect(Coerce.toBool(true), true));
    test('false → false', () => expect(Coerce.toBool(false), false));
    test('null → false', () => expect(Coerce.toBool(null), false));
    test('string → false', () => expect(Coerce.toBool('yes'), false));
  });

  group('Coerce.toStr', () {
    test('string passthrough', () => expect(Coerce.toStr('hello'), 'hello'));
    test('int to string', () => expect(Coerce.toStr(42), '42'));
    test('null → empty', () => expect(Coerce.toStr(null), ''));
  });

  group('Coerce.toColor', () {
    test('int color', () {
      expect(Coerce.toColor(0xFFFF0000), const Color(0xFFFF0000));
    });

    test('named colors', () {
      expect(Coerce.toColor('red'), Colors.red);
      expect(Coerce.toColor('blue'), Colors.blue);
      expect(Coerce.toColor('green'), Colors.green);
      expect(Coerce.toColor('white'), Colors.white);
      expect(Coerce.toColor('black'), Colors.black);
      expect(Coerce.toColor('grey'), Colors.grey);
      expect(Coerce.toColor('gray'), Colors.grey);
      expect(Coerce.toColor('orange'), Colors.orange);
      expect(Coerce.toColor('purple'), Colors.purple);
      expect(Coerce.toColor('yellow'), Colors.yellow);
      expect(Coerce.toColor('transparent'), Colors.transparent);
    });

    test('hex with #', () {
      expect(Coerce.toColor('#336699'), const Color(0xFF336699));
    });

    test('hex with 0x', () {
      expect(Coerce.toColor('0xFF336699'), const Color(0xFF336699));
    });

    test('unknown string → null', () {
      expect(Coerce.toColor('nope'), isNull);
    });

    test('null → null', () {
      expect(Coerce.toColor(null), isNull);
    });
  });

  group('Coerce.toMainAxis', () {
    test('center', () => expect(Coerce.toMainAxis('center'), MainAxisAlignment.center));
    test('end', () => expect(Coerce.toMainAxis('end'), MainAxisAlignment.end));
    test('space-between', () => expect(Coerce.toMainAxis('space-between'), MainAxisAlignment.spaceBetween));
    test('space-around', () => expect(Coerce.toMainAxis('space-around'), MainAxisAlignment.spaceAround));
    test('space-evenly', () => expect(Coerce.toMainAxis('space-evenly'), MainAxisAlignment.spaceEvenly));
    test('default → start', () => expect(Coerce.toMainAxis('nope'), MainAxisAlignment.start));
  });

  group('Coerce.toCrossAxis', () {
    test('center', () => expect(Coerce.toCrossAxis('center'), CrossAxisAlignment.center));
    test('end', () => expect(Coerce.toCrossAxis('end'), CrossAxisAlignment.end));
    test('stretch', () => expect(Coerce.toCrossAxis('stretch'), CrossAxisAlignment.stretch));
    test('default → start', () => expect(Coerce.toCrossAxis('nope'), CrossAxisAlignment.start));
  });

  group('Coerce.toFontWeight', () {
    test('bold string', () => expect(Coerce.toFontWeight('bold'), FontWeight.bold));
    test('bool true', () => expect(Coerce.toFontWeight(true), FontWeight.bold));
    test('w100-w900', () {
      expect(Coerce.toFontWeight('w100'), FontWeight.w100);
      expect(Coerce.toFontWeight('w200'), FontWeight.w200);
      expect(Coerce.toFontWeight('w300'), FontWeight.w300);
      expect(Coerce.toFontWeight('w400'), FontWeight.w400);
      expect(Coerce.toFontWeight('w500'), FontWeight.w500);
      expect(Coerce.toFontWeight('w600'), FontWeight.w600);
      expect(Coerce.toFontWeight('w700'), FontWeight.w700);
      expect(Coerce.toFontWeight('w800'), FontWeight.w800);
      expect(Coerce.toFontWeight('w900'), FontWeight.w900);
    });
    test('unknown → null', () => expect(Coerce.toFontWeight('nope'), isNull));
    test('null → null', () => expect(Coerce.toFontWeight(null), isNull));
  });

  group('Coerce.toEdgeInsets', () {
    test('num → all', () {
      expect(Coerce.toEdgeInsets(8), const EdgeInsets.all(8));
    });
    test('list of 1', () {
      expect(Coerce.toEdgeInsets([8]), const EdgeInsets.all(8));
    });
    test('list of 2 → symmetric', () {
      expect(Coerce.toEdgeInsets([4, 8]),
          const EdgeInsets.symmetric(vertical: 4, horizontal: 8));
    });
    test('list of 4 → LTRB', () {
      expect(Coerce.toEdgeInsets([1, 2, 3, 4]),
          const EdgeInsets.fromLTRB(1, 2, 3, 4));
    });
    test('list of 3 → zero', () {
      expect(Coerce.toEdgeInsets([1, 2, 3]), EdgeInsets.zero);
    });
    test('non-num non-list → zero', () {
      expect(Coerce.toEdgeInsets('nope'), EdgeInsets.zero);
    });
  });

  group('Coerce.toTextAlign', () {
    test('center', () => expect(Coerce.toTextAlign('center'), TextAlign.center));
    test('right', () => expect(Coerce.toTextAlign('right'), TextAlign.right));
    test('end', () => expect(Coerce.toTextAlign('end'), TextAlign.right));
    test('justify', () => expect(Coerce.toTextAlign('justify'), TextAlign.justify));
    test('left', () => expect(Coerce.toTextAlign('left'), TextAlign.left));
    test('start', () => expect(Coerce.toTextAlign('start'), TextAlign.left));
    test('unknown → null', () => expect(Coerce.toTextAlign('nope'), isNull));
  });

  group('Coerce.toAlignment', () {
    test('center', () => expect(Coerce.toAlignment('center'), Alignment.center));
    test('top-left', () => expect(Coerce.toAlignment('top-left'), Alignment.topLeft));
    test('top-center', () => expect(Coerce.toAlignment('top-center'), Alignment.topCenter));
    test('top-right', () => expect(Coerce.toAlignment('top-right'), Alignment.topRight));
    test('center-left', () => expect(Coerce.toAlignment('center-left'), Alignment.centerLeft));
    test('center-right', () => expect(Coerce.toAlignment('center-right'), Alignment.centerRight));
    test('bottom-left', () => expect(Coerce.toAlignment('bottom-left'), Alignment.bottomLeft));
    test('bottom-center', () => expect(Coerce.toAlignment('bottom-center'), Alignment.bottomCenter));
    test('bottom-right', () => expect(Coerce.toAlignment('bottom-right'), Alignment.bottomRight));
    test('unknown → center', () => expect(Coerce.toAlignment('nope'), Alignment.center));
  });

  group('Coerce.extractKeywords', () {
    test('no keywords', () {
      final (pos, named) = Coerce.extractKeywords(['a', 'b']);
      expect(pos, ['a', 'b']);
      expect(named, isEmpty);
    });

    test('string keywords with :', () {
      final (pos, named) = Coerce.extractKeywords(['hello', ':size', 24]);
      expect(pos, ['hello']);
      expect(named, {'size': 24});
    });

    test('DjKeyword', () {
      final (pos, named) = Coerce.extractKeywords(
          ['hello', DjKeyword('size'), 24, DjKeyword('bold'), true]);
      expect(pos, ['hello']);
      expect(named, {'size': 24, 'bold': true});
    });

    test('keyword at end without value is positional', () {
      final (pos, named) = Coerce.extractKeywords(['hello', ':trailing']);
      expect(pos, ['hello', ':trailing']);
      expect(named, isEmpty);
    });
  });

  // ── Widget binding integration tests ─────────────────────────────

  group('installWidgetBindings', () {
    late NukataEngine engine;

    setUp(() async {
      engine = NukataEngine();
      await engine.ensureInitialized();
      installWidgetBindings(engine);
    });

    // --- Layout ---

    test('column', () async {
      final w = await engine.eval('(column (text "a") (text "b"))');
      expect(w, isA<Column>());
      expect((w as Column).children.length, 2);
    });

    test('column with keywords', () async {
      final w = await engine.eval('(column (text "a") :align "center" :fit "min")');
      expect(w, isA<Column>());
      final col = w as Column;
      expect(col.mainAxisAlignment, MainAxisAlignment.center);
      expect(col.mainAxisSize, MainAxisSize.min);
    });

    test('row', () async {
      final w = await engine.eval('(row (text "a") :cross "end")');
      expect(w, isA<Row>());
      expect((w as Row).crossAxisAlignment, CrossAxisAlignment.end);
    });

    test('row with fit min', () async {
      final w = await engine.eval('(row (text "a") :fit "min")');
      expect((w as Row).mainAxisSize, MainAxisSize.min);
    });

    test('stack', () async {
      final w = await engine.eval('(stack (text "a") :align "top-left")');
      expect(w, isA<Stack>());
      expect((w as Stack).alignment, Alignment.topLeft);
    });

    test('center', () async {
      final w = await engine.eval('(center (text "hi"))');
      expect(w, isA<Center>());
    });

    test('padding default', () async {
      final w = await engine.eval('(padding (text "hi"))');
      expect(w, isA<Padding>());
      expect((w as Padding).padding, const EdgeInsets.all(8));
    });

    test('padding with :all', () async {
      final w = await engine.eval('(padding (text "hi") :all 16)');
      expect((w as Padding).padding, const EdgeInsets.all(16));
    });

    test('sized-box', () async {
      final w = await engine.eval('(sized-box :width 100 :height 50)');
      expect(w, isA<SizedBox>());
      expect((w as SizedBox).width, 100);
      expect(w.height, 50);
    });

    test('expanded', () async {
      final w = await engine.eval('(row (expanded (text "a") :flex 2))');
      final row = w as Row;
      final exp = row.children.first as Expanded;
      expect(exp.flex, 2);
    });

    test('align', () async {
      final w = await engine.eval('(align (text "hi") :to "bottom-right")');
      expect(w, isA<Align>());
      expect((w as Align).alignment, Alignment.bottomRight);
    });

    test('wrap', () async {
      final w = await engine.eval('(wrap (text "a") :spacing 4 :run-spacing 8)');
      expect(w, isA<Wrap>());
      final wr = w as Wrap;
      expect(wr.spacing, 4);
      expect(wr.runSpacing, 8);
    });

    // --- Content ---

    test('text simple', () async {
      final w = await engine.eval('(text "Hello")');
      expect(w, isA<Text>());
      expect((w as Text).data, 'Hello');
    });

    test('text with style keywords', () async {
      final w = await engine.eval(
          '(text "Hi" :size 24 :bold "bold" :color "red" :align "center")');
      final t = w as Text;
      expect(t.style!.fontSize, 24);
      expect(t.style!.fontWeight, FontWeight.bold);
      expect(t.style!.color, Colors.red);
      expect(t.textAlign, TextAlign.center);
    });

    test('text italic and underline', () async {
      final w = await engine.eval(
          '(text "Hi" :italic 1 :underline 1)');
      final t = w as Text;
      // nukata: 1 is truthy but not == true, so italic/underline won't trigger
      // This tests the false branch of those conditionals
      expect(t, isA<Text>());
    });

    test('text with max-lines and overflow', () async {
      final w = await engine.eval(
          '(text "Long" :max-lines 2 :overflow "ellipsis")');
      final t = w as Text;
      expect(t.maxLines, 2);
      expect(t.overflow, TextOverflow.ellipsis);
    });

    test('text with letter-spacing and line-height', () async {
      final w = await engine.eval(
          '(text "Spaced" :letter-spacing 2 :line-height 1.5)');
      final t = w as Text;
      expect(t.style!.letterSpacing, 2);
      expect(t.style!.height, 1.5);
    });

    test('text empty', () async {
      final w = await engine.eval('(text)');
      expect((w as Text).data, '');
    });

    test('icon', () async {
      final w = await engine.eval('(icon "star" :size 32 :color "blue")');
      expect(w, isA<Icon>());
      final ic = w as Icon;
      expect(ic.icon, Icons.star);
      expect(ic.size, 32);
      expect(ic.color, Colors.blue);
    });

    test('icon unknown name', () async {
      final w = await engine.eval('(icon "nonexistent")');
      expect((w as Icon).icon, Icons.help_outline);
    });

    test('icon default name', () async {
      final w = await engine.eval('(icon)');
      expect((w as Icon).icon, Icons.error);
    });

    // --- Containers ---

    test('container with decoration', () async {
      final w = await engine.eval(
          '(container (text "hi") :bg "red" :radius 8 :border-color "blue" :border-width 2 :padding 12 :margin 4 :width 100 :height 50)');
      final c = w as Container;
      expect(c.constraints!.maxWidth, 100);
    });

    test('container no decoration', () async {
      final w = await engine.eval('(container (text "hi"))');
      final c = w as Container;
      // no bg/radius/border → decoration is null
      expect(c.decoration, isNull);
    });

    test('card single child', () async {
      final w = await engine.eval('(card (text "hi"))');
      expect(w, isA<Card>());
    });

    test('card multiple children', () async {
      final w = await engine.eval('(card (text "a") (text "b") :elevation 4 :color "white" :padding 8)');
      final card = w as Card;
      expect(card.elevation, 4);
    });

    test('list-tile', () async {
      final w = await engine.eval(
          '(list-tile :title "Hello" :subtitle "World")');
      expect(w, isA<ListTile>());
      final lt = w as ListTile;
      expect((lt.title as Text).data, 'Hello');
      expect((lt.subtitle as Text).data, 'World');
    });

    test('list-tile no subtitle', () async {
      final w = await engine.eval('(list-tile :title "Only title")');
      final lt = w as ListTile;
      expect(lt.subtitle, isNull);
    });

    test('list-tile with widget title and subtitle', () async {
      final w = await engine.eval(
          '(list-tile :title (text "Widget Title") :subtitle (text "Widget Sub") :leading (icon "star") :trailing (icon "arrow-forward"))');
      final lt = w as ListTile;
      expect(lt.title, isA<Text>());
      expect(lt.subtitle, isA<Text>());
      expect(lt.leading, isA<Icon>());
      expect(lt.trailing, isA<Icon>());
    });

    // --- Scrolling ---

    test('scroll single child', () async {
      final w = await engine.eval('(scroll (text "hi"))');
      expect(w, isA<SingleChildScrollView>());
      final sv = w as SingleChildScrollView;
      expect(sv.child, isA<Text>());
    });

    test('scroll multiple children', () async {
      final w = await engine.eval('(scroll (text "a") (text "b"))');
      final sv = w as SingleChildScrollView;
      expect(sv.child, isA<Column>());
    });

    test('scroll with padding', () async {
      final w = await engine.eval('(scroll (text "hi") :padding 8)');
      final sv = w as SingleChildScrollView;
      expect(sv.padding, isNotNull);
    });

    test('list-view', () async {
      final w = await engine.eval('(list-view (text "a") :padding 8)');
      expect(w, isA<ListView>());
    });

    // --- Scaffold ---

    test('scaffold', () async {
      final w = await engine.eval(
          '(scaffold :title "My App" :body (text "hi") :bg "black" :bar-color "blue")');
      expect(w, isA<Scaffold>());
      final s = w as Scaffold;
      expect(s.appBar, isNotNull);
      expect(s.body, isA<Text>());
    });

    test('scaffold with widget title', () async {
      final w = await engine.eval(
          '(scaffold :title (text "Widget Title"))');
      final s = w as Scaffold;
      final appBar = s.appBar as AppBar;
      expect(appBar.title, isA<Text>());
    });

    test('scaffold no title → no appbar', () async {
      final w = await engine.eval('(scaffold :body (text "hi"))');
      expect((w as Scaffold).appBar, isNull);
    });

    test('safe-area', () async {
      final w = await engine.eval('(safe-area (text "hi"))');
      expect(w, isA<SafeArea>());
    });

    test('divider', () async {
      final w = await engine.eval('(divider)');
      expect(w, isA<Divider>());
    });

    test('spacer', () async {
      final w = await engine.eval('(spacer)');
      expect(w, isA<Spacer>());
    });

    // --- Interactive ---

    test('button default', () async {
      final w = await engine.eval('(button "Click")');
      expect(w, isA<ElevatedButton>());
    });

    test('button outline', () async {
      final w = await engine.eval('(button "Click" :style "outline")');
      expect(w, isA<OutlinedButton>());
    });

    test('button text style', () async {
      final w = await engine.eval('(button "Click" :style "text")');
      expect(w, isA<TextButton>());
    });

    test('button with widget child', () async {
      final w = await engine.eval('(button (icon "star"))');
      expect(w, isA<ElevatedButton>());
    });

    test('button no args', () async {
      final w = await engine.eval('(button)');
      expect(w, isA<ElevatedButton>());
    });

    test('icon-button', () async {
      final w = await engine.eval('(icon-button "delete" :size 32 :color "red")');
      expect(w, isA<IconButton>());
      expect((w as IconButton).iconSize, 32);
    });

    test('text-field', () async {
      final w = await engine.eval(
          '(text-field :label "Name" :hint "Enter name" :icon "person")');
      expect(w, isA<TextField>());
    });

    test('switch-widget', () async {
      final w = await engine.eval('(switch-widget)');
      expect(w, isA<Switch>());
      expect((w as Switch).value, false);
    });

    test('slider', () async {
      final w = await engine.eval('(slider :value 0.5 :min 0 :max 1)');
      expect(w, isA<Slider>());
      final s = w as Slider;
      expect(s.value, 0.5);
    });

    test('checkbox', () async {
      final w = await engine.eval('(checkbox)');
      expect(w, isA<Checkbox>());
      expect((w as Checkbox).value, false);
    });

    // --- Gesture ---

    test('gesture', () async {
      final w = await engine.eval('(gesture (text "tap"))');
      expect(w, isA<GestureDetector>());
    });

    test('inkwell', () async {
      final w = await engine.eval('(inkwell (text "tap") :radius 8)');
      expect(w, isA<InkWell>());
    });

    // --- Visual ---

    test('opacity', () async {
      final w = await engine.eval('(opacity (text "fade") :value 0.5)');
      expect(w, isA<Opacity>());
      expect((w as Opacity).opacity, 0.5);
    });

    test('clip-rrect', () async {
      final w = await engine.eval('(clip-rrect (text "round") :radius 16)');
      expect(w, isA<ClipRRect>());
    });

    test('rotate', () async {
      final w = await engine.eval('(rotate (text "spin") :angle 1.57)');
      expect(w, isA<Transform>());
    });

    test('scale', () async {
      final w = await engine.eval('(scale (text "zoom") :factor 2.0)');
      expect(w, isA<Transform>());
    });

    // --- Utility ---

    test('str', () async {
      final r = await engine.eval('(str "hello" " " "world")');
      expect(r, 'hello world');
    });

    test('string-append', () async {
      final r = await engine.eval('(string-append "a" "b")');
      expect(r, 'ab');
    });

    test('number->string', () async {
      final r = await engine.eval('(number->string 42)');
      expect(r, '42');
    });

    test('string->number', () async {
      final r = await engine.eval('(string->number "42")');
      expect(r, 42);
    });

    test('string->number invalid', () async {
      final r = await engine.eval('(string->number "abc")');
      expect(r, isNull);
    });

    // --- Image paths (can't fully test network, but cover branches) ---

    test('image asset', () async {
      final w = await engine.eval('(image "assets/logo.png" :width 100 :height 50 :fit "cover")');
      expect(w, isA<Image>());
    });

    test('image network', () async {
      final w = await engine.eval('(image "https://example.com/img.png" :fit "contain")');
      expect(w, isA<Image>());
    });

    test('image no args', () async {
      final w = await engine.eval('(image)');
      expect(w, isA<Image>());
    });

    // --- BoxFit branches ---

    test('image fit variants', () async {
      for (final fit in ['fill', 'fit-width', 'fit-height', 'none']) {
        final w = await engine.eval('(image "a.png" :fit "$fit")');
        expect(w, isA<Image>());
      }
    });
  });
}
