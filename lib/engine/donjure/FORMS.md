# Donjure Forms Reference

Complete reference for all forms available in Donjure Phase 2.

## Special Forms

These are handled directly by the evaluator, not as regular functions.

| Form | Usage | Description |
|------|-------|-------------|
| `def` | `(def name value)` | Bind value in current namespace |
| `fn` | `(fn [x y] body)` | Anonymous function (single-arity) |
| `fn` | `(fn ([x] body1) ([x y] body2))` | Anonymous function (multi-arity) |
| `let` | `(let [x 1 y (+ x 1)] body)` | Sequential bindings, returns body |
| `do` | `(do expr1 expr2)` | Evaluate sequence, return last |
| `if` | `(if test then else)` | Conditional (nil/false = falsy) |
| `loop` | `(loop [x 0] body (recur (inc x)))` | Explicit tail recursion |
| `recur` | `(recur new-x new-y)` | Jump back to enclosing loop |
| `quote` | `'x` or `(quote x)` | Return form unevaluated |
| `` ` `` | `` `(a ,b ,@c) `` | Quasiquote with unquote/splice |
| `try` | `(try body (catch e handler))` | Exception handling |

## Macros

Defined in Donjure prelude, expand at compile time.

| Macro | Usage | Description |
|-------|-------|-------------|
| `defn` | `(defn name [args] body)` | Define named function |
| `defn` | `(defn name {:doc "..."} [args] body)` | Define with metadata |
| `when` | `(when test body...)` | If without else (returns nil) |
| `when-not` | `(when-not test body...)` | When test is falsy |
| `if-let` | `(if-let [x expr] then else)` | Bind + conditional |
| `when-let` | `(when-let [x expr] body...)` | Bind + when |
| `cond%` | `(cond% t1 e1 t2 e2 :else default)` | Multi-branch conditional |
| `doseq` | `(doseq [x coll] body...)` | Iterate over collection |
| `dotimes` | `(dotimes [i n] body...)` | Loop n times |
| `->` | `(-> x (f a) (g b))` | Thread-first: `(g (f x a) b)` |
| `->>` | `(->> x (f a) (g b))` | Thread-last: `(g b (f a x))` |
| `as->` | `(as-> x $ (f $ a) (g b $))` | Thread with named binding |
| `some->` | `(some-> x f g)` | Thread-first, nil-safe |
| `doc` | `(doc name)` | Get function documentation |
| `def-spec` | `(def-spec :key pred)` | Register a spec |

## Arithmetic

| Function | Usage | Description |
|----------|-------|-------------|
| `+` | `(+ 1 2 3)` | Addition (variadic) |
| `-` | `(- 5 3)` | Subtraction |
| `*` | `(* 2 3 4)` | Multiplication (variadic) |
| `/` | `(/ 10 3)` | Division |
| `mod` | `(mod 10 3)` | Modulo |
| `%` | `(% 10 3)` | Remainder |
| `inc` | `(inc 5)` | Increment by 1 |
| `dec` | `(dec 5)` | Decrement by 1 |
| `abs` | `(abs -5)` | Absolute value |
| `max` | `(max 1 5 3)` | Maximum (variadic) |
| `min` | `(min 1 5 3)` | Minimum (variadic) |

## Comparison

| Function | Usage | Description |
|----------|-------|-------------|
| `=` | `(= a b)` | Deep equality (collections too) |
| `not=` | `(not= a b)` | Not equal |
| `<` | `(< 1 2)` | Less than |
| `>` | `(> 2 1)` | Greater than |
| `<=` | `(<= 1 1)` | Less or equal |
| `>=` | `(>= 1 1)` | Greater or equal |
| `identical?` | `(identical? a b)` | Same object in memory |

## Logic

| Function | Usage | Description |
|----------|-------|-------------|
| `not` | `(not false)` | Logical NOT |
| `true?` | `(true? x)` | Exactly true? |
| `false?` | `(false? x)` | Exactly false? |

## Predicates

| Function | Description |
|----------|-------------|
| `nil?` | Is nil? |
| `some?` | Is not nil? |
| `number?` | Is int or double? |
| `integer?` | Is int? |
| `float?` | Is double? |
| `string?` | Is string? |
| `keyword?` | Is keyword? |
| `symbol?` | Is symbol? |
| `vector?` | Is vector? |
| `map?` | Is map? |
| `set?` | Is set? |
| `list?` | Is cons list or nil? |
| `fn?` | Is function? |
| `coll?` | Is any collection? |
| `sequential?` | Is vector/list? |
| `associative?` | Is map/vector? |
| `atom?` | Is atom? |
| `boolean?` | Is true/false? |
| `pos?` | Is positive? |
| `neg?` | Is negative? |
| `zero?` | Is zero? |
| `even?` | Is even? |
| `odd?` | Is odd? |

## Collections

### Creating

| Function | Usage | Description |
|----------|-------|-------------|
| `[]` | `[1 2 3]` | Vector literal |
| `{}` | `{:a 1 :b 2}` | Map literal |
| `#{}` | `#{1 2 3}` | Set literal |
| `vector` | `(vector 1 2 3)` | Create vector |
| `hash-map` | `(hash-map :a 1 :b 2)` | Create map |
| `hash-set` | `(hash-set 1 2 3)` | Create set |
| `vec` | `(vec coll)` | Convert to vector |
| `set` | `(set coll)` | Convert to set |

### Accessing

| Function | Usage | Description |
|----------|-------|-------------|
| `count` | `(count [1 2 3])` | Number of elements |
| `empty?` | `(empty? [])` | Is empty? |
| `first` | `(first [1 2 3])` | First element |
| `rest` | `(rest [1 2 3])` | All but first → `[2 3]` |
| `next` | `(next [1])` | Rest or nil if ≤1 |
| `last` | `(last [1 2 3])` | Last element |
| `nth` | `(nth [1 2 3] 1)` | Element at index |
| `get` | `(get {:a 1} :a)` | Lookup (map/vector/set) |
| `get` | `(get m :k default)` | Lookup with default |
| `find` | `(find {:a 1} :a)` | → `[:a 1]` or nil |
| `contains?` | `(contains? {:a 1} :a)` | Has key? |
| `(:key map)` | `(:name user)` | Keyword as function |
| `(map :key)` | `({:a 1} :a)` | Map as function |
| `(vec idx)` | `([10 20 30] 1)` | Vector as function |

### Modifying (returns new)

| Function | Usage | Description |
|----------|-------|-------------|
| `conj` | `(conj [1 2] 3)` | Add to collection |
| `assoc` | `(assoc {:a 1} :b 2)` | Add/update key-value |
| `dissoc` | `(dissoc {:a 1 :b 2} :a)` | Remove key from map |
| `disj` | `(disj #{1 2 3} 2)` | Remove from set |
| `merge` | `(merge {:a 1} {:b 2})` | Merge maps |
| `merge-with` | `(merge-with + m1 m2)` | Merge with conflict fn |
| `select-keys` | `(select-keys m [:a :b])` | Subset of map |
| `into` | `(into [1] [2 3])` | Pour source into target |
| `keys` | `(keys {:a 1 :b 2})` | Map keys as vector |
| `vals` | `(vals {:a 1 :b 2})` | Map values as vector |

### Nested

| Function | Usage | Description |
|----------|-------|-------------|
| `get-in` | `(get-in m [:a :b])` | Nested lookup |
| `assoc-in` | `(assoc-in m [:a :b] v)` | Nested set |
| `update` | `(update m :a inc)` | Update key with fn |
| `update-in` | `(update-in m [:a :b] inc)` | Nested update |

## Sequences

### Transform

| Function | Usage | Description |
|----------|-------|-------------|
| `map` | `(map inc [1 2 3])` | Apply fn to each → `[2 3 4]` |
| `filter` | `(filter even? [1 2 3 4])` | Keep matching → `[2 4]` |
| `remove` | `(remove even? [1 2 3 4])` | Remove matching → `[1 3]` |
| `reduce` | `(reduce + 0 [1 2 3])` | Fold left → `6` |
| `reduce` | `(reduce + [1 2 3])` | Fold without init → `6` |
| `map-indexed` | `(map-indexed vector [a b])` | → `[[0 a] [1 b]]` |
| `keep` | `(keep f coll)` | Map, keep non-nil results |
| `keep-indexed` | `(keep-indexed f coll)` | Map+index, keep non-nil |
| `mapcat` | `(mapcat f coll)` | Map then concatenate |
| `sort` | `(sort [3 1 2])` | Sort → `[1 2 3]` |
| `sort-by` | `(sort-by :age users)` | Sort by key function |
| `distinct` | `(distinct [1 2 1 3])` | Remove duplicates → `[1 2 3]` |
| `flatten` | `(flatten [1 [2 [3]]])` | Flatten nested → `[1 2 3]` |
| `reverse` | `(reverse [1 2 3])` | Reverse → `[3 2 1]` |
| `concat` | `(concat [1 2] [3 4])` | Concatenate → `[1 2 3 4]` |

### Slice

| Function | Usage | Description |
|----------|-------|-------------|
| `take` | `(take 2 [1 2 3])` | First n → `[1 2]` |
| `drop` | `(drop 2 [1 2 3])` | Skip n → `[3]` |
| `take-while` | `(take-while pos? [1 2 -1])` | Take while true → `[1 2]` |
| `drop-while` | `(drop-while pos? [1 2 -1])` | Drop while true → `[-1]` |

### Partition

| Function | Usage | Description |
|----------|-------|-------------|
| `partition` | `(partition 2 [1 2 3 4 5])` | → `[[1 2] [3 4]]` |
| `partition-all` | `(partition-all 2 [1 2 3 4 5])` | → `[[1 2] [3 4] [5]]` |
| `partition-by` | `(partition-by even? [1 1 2 2])` | → `[[1 1] [2 2]]` |

### Combine

| Function | Usage | Description |
|----------|-------|-------------|
| `interpose` | `(interpose 0 [1 2 3])` | → `[1 0 2 0 3]` |
| `interleave` | `(interleave [1 2] [a b])` | → `[1 a 2 b]` |
| `zipmap` | `(zipmap [:a :b] [1 2])` | → `{:a 1 :b 2}` |

### Query

| Function | Usage | Description |
|----------|-------|-------------|
| `some` | `(some even? [1 2 3])` | First truthy result or nil |
| `every?` | `(every? pos? [1 2 3])` | All match? |
| `not-any?` | `(not-any? neg? [1 2])` | None match? |
| `not-every?` | `(not-every? pos? [1 -1])` | Not all match? |

### Aggregate

| Function | Usage | Description |
|----------|-------|-------------|
| `group-by` | `(group-by even? [1 2 3 4])` | → `{true [2 4] false [1 3]}` |
| `frequencies` | `(frequencies [1 1 2])` | → `{1 2 2 1}` |

### Generate

| Function | Usage | Description |
|----------|-------|-------------|
| `range` | `(range 5)` | → `[0 1 2 3 4]` |
| `range` | `(range 2 5)` | → `[2 3 4]` |
| `range` | `(range 0 10 3)` | → `[0 3 6 9]` |
| `repeat` | `(repeat 3 :x)` | → `[:x :x :x]` |
| `repeatedly` | `(repeatedly 3 rand)` | Call fn n times → vector |

## Functional

| Function | Usage | Description |
|----------|-------|-------------|
| `identity` | `(identity x)` | Return x unchanged |
| `partial` | `(partial + 5)` | Partial application → `(fn [x] (+ 5 x))` |
| `comp` | `(comp inc inc)` | Compose right-to-left → `(fn [x] (inc (inc x)))` |
| `complement` | `(complement even?)` | Negate predicate → odd? |
| `juxt` | `(juxt inc dec)` | → `(fn [x] [(inc x) (dec x)])` |
| `constantly` | `(constantly 42)` | → `(fn [& args] 42)` |
| `fnil` | `(fnil + 0)` | Replace nil first-arg with default |
| `memoize` | `(memoize expensive-fn)` | Cache results by args |
| `apply` | `(apply + [1 2 3])` | Apply fn to args vector |
| `eval` | `(eval '(+ 1 2))` | Evaluate expression at runtime |

## Strings

| Function | Usage | Description |
|----------|-------|-------------|
| `str` | `(str "hi" " " name)` | Concatenate as strings |
| `subs` | `(subs "hello" 1 3)` | Substring → `"el"` |
| `name` | `(name :foo)` | → `"foo"` |
| `keyword` | `(keyword "foo")` | → `:foo` |
| `symbol` | `(symbol "foo")` | → `foo` |
| `pr-str` | `(pr-str [1 2])` | Print-string with quotes |
| `string-contains?` | `(string-contains? "hello" "ell")` | Contains substring? |

## Atoms (Mutable State)

| Function | Usage | Description |
|----------|-------|-------------|
| `atom` | `(atom initial-value)` | Create mutable reference |
| `deref` / `@` | `(deref a)` or `@a` | Get current value |
| `reset!` | `(reset! a new-val)` | Set value, return new |
| `swap!` | `(swap! a f args...)` | Apply fn to current value |
| `compare-and-set!` | `(compare-and-set! a old new)` | CAS operation |
| `add-watch` | `(add-watch a :key callback)` | Watch for changes |
| `remove-watch` | `(remove-watch a :key)` | Remove watcher |

## Error Handling

`try/catch` provides exception handling. The catch clause binds the error value. Only use it for host level error handling, not for control flow. use effects instead.

```clojure
;; Basic try/catch
(try
  (throw "something went wrong")
  (catch e
    (str "caught: " e)))
;; => "caught: something went wrong"

;; User throw: catch binding receives the thrown value directly
(try (throw {:code 404 :msg "not found"})
  (catch e (:msg e)))
;; => "not found"

;; System errors: catch binding receives the error message string
(try (nth [1 2] 99)
  (catch e (str "error: " e)))

;; Without catch: just evaluates the body
(try (+ 1 2))  ;; => 3

;; Nested try/catch
(try
  (try (throw "inner") (catch e (throw "re-thrown")))
  (catch e e))
;; => "re-thrown"

;; Multiple body forms before catch
(try
  (def x 1)
  (+ x 2)
  (catch e "error"))
;; => 3
```

| Form | Usage | Description |
|------|-------|-------------|
| `throw` | `(throw value)` | Throw an error with any value |
| `try` | `(try body (catch e handler))` | Evaluate body, catch errors |

### Test Framework: `assert-throws`

```clojure
;; Assert that a thunk throws
(assert-throws (fn [] (throw "boom")) "description")

;; Assert throw with substring match
(assert-throws (fn [] (throw "boom")) "description" "boom")
```

## Effect System

Effects separate WHAT code wants from HOW it executes.

| Function | Usage | Description |
|----------|-------|-------------|
| `effect` | `(effect :http/get {:url "..."})` | Create effect descriptor (data, not action) |
| `do-effects` | `(do-effects (effect :a {}) (effect :b {}))` | Collect effects into vector |
| `run-with-effects` | `(run-with-effects effs handlers)` | Execute with handler map, returns results vector |
| `test-effects` | `(test-effects effs pred)` | Assert on effects without executing |

```clojure
;; Production — handlers return values
(let [results (run-with-effects effects
                {:db/insert real-insert :email/send real-send})]
  (nth results 0))  ;; first handler's return value

;; Testing — no IO
(test-effects effects
  (fn [effs] (= 1 (count (filter ...)))))
```

## Structured Docs

Docs as queryable data. Level 1 (manual metadata) and Level 2 (auto-derived) are implemented.
All prelude functions and macros are documented. `defn` auto-derives `:calls`, `:reads`, `:effects`, `:pure`.

| Function | Usage | Description |
|----------|-------|-------------|
| `doc` | `(doc my-fn)` | Get doc metadata map |
| `print-doc` | `(print-doc my-fn)` | Pretty-print doc metadata |
| `find-doc` | `(find-doc "greeting")` | Search docs by string |
| `find-doc` | `(find-doc {:tags :pure})` | Search by metadata field |

### Standard Metadata Keys

| Key | Type | Description |
|-----|------|-------------|
| `:doc` | string | Description |
| `:args` | map | Per-arg docs `{:name "desc"}` |
| `:args-list` | vector | Auto-derived `[:x :y]` (set by defn) |
| `:returns` | string | Return description |
| `:examples` | vector | Example strings |
| `:tags` | vector | Keywords like `:pure :sequence :collection` |
| `:see-also` | vector | Related function keywords `[:filter :remove]` |
| `:calls` | vector | Auto-derived: functions called in body |
| `:reads` | vector | Auto-derived: atoms deref'd in body |
| `:effects` | vector | Auto-derived: effect types used in body |
| `:pure` | boolean | Auto-derived: true if no reads and no effects |

### Usage

```clojure
;; Define with docs
(defn greet
  {:doc "Greets a person"
   :tags [:string :pure]
   :see-also [:str]}
  [name]
  (str "Hello, " name))

;; Get raw metadata map
(doc greet)
;; → {:doc "Greets a person" :tags [:string :pure] :see-also [:str] :args-list [:name]}

;; Pretty-print
(print-doc greet)
;; greet — Greets a person
;;   Args: [:name]
;;   Tags: [:string :pure]
;;   See also: [:str]

;; Search by string
(find-doc "greeting")  ;; → [greet searchable-fn ...]

;; Search by tag
(find-doc {:tags :pure})       ;; → all pure functions
(find-doc {:tags :sequence})   ;; → map, filter, reduce, ...
(find-doc {:tags :threading})  ;; → ->, ->>, as->, some->
```

### Notes

- `:see-also` uses keywords (not symbols) because symbols in metadata maps
  get evaluated, and forward references cause `void variable` errors.
- `contains?` on vectors checks by index. Use `some` for value membership.
- Macros don't go through `defn` — their docs are registered manually via
  `(swap! *doc-registry* assoc (quote when) {:doc "..."})`.
- `defn` without explicit metadata still registers `:args-list`.
- Level 2 auto-derived fields (`:calls`, `:reads`, `:effects`, `:pure`) are computed at definition time via static AST walking.
- Manual metadata overrides auto-derived (merge order: auto first, manual second).

### Level 2: Auto-Derived (cannot lie)

```clojure
(defn process-users [users]
  (into [] (filter :active (map :name users))))

(doc process-users)
;; → {:args-list [:users]
;;    :calls [:into :filter :map]
;;    :reads []
;;    :effects []
;;    :pure true}

;; Search by purity
(find-doc {:pure true})  ;; → all pure functions
```

## Gradual Specs

Validate at boundaries. Errors say WHAT is wrong, not just THAT.

| Function | Usage | Description |
|----------|-------|-------------|
| `def-spec` | `(def-spec :user {:name string? :age pos?})` | Register spec |
| `valid?` | `(valid? :user {:name "Alice" :age 30})` | Check against spec |
| `explain` | `(explain :user {:name 42 :age -1})` | Detailed error list |
| `coll-of` | `(def-spec :nums (coll-of number?))` | Collection spec |
| `instrument` | `(instrument my-fn)` | Enable spec-in/spec-out validation |
| `unstrument` | `(unstrument my-fn)` | Disable validation, restore original |

```clojure
(def-spec :user {:name string? :age pos?})

(defn process-user
  {:spec-in :user :spec-out :user}
  [user]
  (assoc user :processed true))

;; Opt-in validation
(instrument process-user)
(process-user {:name 42 :age -1})
;; → throws: "spec-in failed for process-user: [{:key :name ...} {:key :age ...}]"

;; Disable validation
(unstrument process-user)
```

## Type Coercion

| Function | Usage | Description |
|----------|-------|-------------|
| `int` | `(int 3.7)` | → `3` |
| `double` | `(double 3)` | → `3.0` |

## I/O

| Function | Usage | Description |
|----------|-------|-------------|
| `println` | `(println "hello" name)` | Print with newline |
| `prn` | `(prn [1 2 3])` | Print with quotes + newline |

## Exceptions

| Function | Usage | Description |
|----------|-------|-------------|
| `throw` | `(throw "error message")` | Throw exception |

## Introspection

| Function | Usage | Description |
|----------|-------|-------------|
| `resolve` | `(resolve 'my-fn)` | Look up global by symbol |
| `fn-args` | `(fn-args f)` | Get arg list as keywords |
| `syms-to-keywords` | `(syms-to-keywords [x y])` | Convert symbols → keywords |
