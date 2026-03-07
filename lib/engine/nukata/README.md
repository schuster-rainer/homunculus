A pure lisp-1 interpreter in Dart.

Based on Nukata Lisp 2.00.0 in Dart 2.5 (H27.03.16/R01.11.02) by SUZUKI Hisao
Vendored and adapted for Flutter (removed dart:io, migrated to null safety).  

## Usage

```dart
// Load a file
final code = await File('example.lisp').readAsString();
final sexpr = parse(code);
final result = eval(sexpr);

// Or evaluate a string directly
final result = eval(parse("(+ 1 2)"));

// Example: Define a function and use it
final env = Environment();
final add5 = eval(parse("(lambda (x) (+ x 5))"), env);
final result = eval(parse("($add5 10)"), env);
print(result); // 15
``` 
