// Donjure prelude sources — embedded .dnj strings loaded at engine init.
// Order matters: core first (defines defn), then others that use it.

const List<String> preludeSources = [
  _core,
  _sequences,
  _functional,
  _nested,
  _effects,
  _docs,
  _specs,
];

const String _core = r'''
;; Donjure core prelude — macros and helpers

(def *doc-registry* (atom {}))

(defmacro defn (fname first-arg &rest rest-body)
  (if (map? first-arg)
    (let ((args-vec (car rest-body))
          (fn-body (cdr rest-body))
          (kw-args (syms-to-keywords args-vec)))
      `(do
         (swap! *doc-registry* assoc (quote ,fname)
           (assoc ,first-arg :args-list (quote ,kw-args)))
         (def ,fname (fn ,args-vec ,@fn-body))))
    (let ((kw-args (syms-to-keywords first-arg)))
      `(do
         (swap! *doc-registry* assoc (quote ,fname)
           (hash-map :args-list (quote ,kw-args)))
         (def ,fname (fn ,first-arg ,@rest-body))))))

(defmacro when (test &rest body)
  `(if ,test (do ,@body) nil))

(defmacro when-not (test &rest body)
  `(if ,test nil (do ,@body)))

(defmacro if-let (bindings then &rest else-body)
  (let ((sym (car bindings))
        (expr (car (cdr bindings))))
    `(let [,sym ,expr]
       (if ,sym ,then ,@else-body))))

(defmacro when-let (bindings &rest body)
  (let ((sym (car bindings))
        (expr (car (cdr bindings))))
    `(let [,sym ,expr]
       (when ,sym ,@body))))

(defmacro cond% (&rest clauses)
  (if clauses
    (let ((test (car clauses))
          (expr (car (cdr clauses)))
          (remaining (cdr (cdr clauses))))
      (if (eql test :else)
        expr
        `(if ,test ,expr (cond% ,@remaining))))
    nil))

(defmacro doseq (bindings &rest body)
  (let ((sym (nth bindings 0))
        (coll-expr (nth bindings 1))
        (coll-sym (gensym "coll"))
        (len-sym (gensym "len"))
        (idx-sym (gensym "idx")))
    `(let [,coll-sym ,coll-expr
           ,len-sym (count ,coll-sym)]
       (loop [,idx-sym 0]
         (when (not (= ,idx-sym ,len-sym))
           (let [,sym (nth ,coll-sym ,idx-sym)]
             ,@body)
           (recur (inc ,idx-sym)))))))

(defmacro dotimes (bindings &rest body)
  (let ((sym (nth bindings 0))
        (n-expr (nth bindings 1))
        (n-sym (gensym "n")))
    `(let [,n-sym ,n-expr]
       (loop [,sym 0]
         (when (not (= ,sym ,n-sym))
           ,@body
           (recur (inc ,sym)))))))

(defmacro -> (x &rest forms)
  (if forms
    (let ((form (car forms))
          (remaining (cdr forms)))
      (if (not (list? form))
        `(-> (,form ,x) ,@remaining)
        `(-> (,(car form) ,x ,@(cdr form)) ,@remaining)))
    x))

(defmacro ->> (x &rest forms)
  (if forms
    (let ((form (car forms))
          (remaining (cdr forms)))
      (if (not (list? form))
        `(->> (,form ,x) ,@remaining)
        `(->> (,(car form) ,@(cdr form) ,x) ,@remaining)))
    x))

(defmacro as-> (expr sym &rest forms)
  (if forms
    (let ((form (car forms))
          (remaining (cdr forms)))
      `(let [,sym ,expr]
         (as-> ,form ,sym ,@remaining)))
    expr))

(defmacro some-> (x &rest forms)
  (if forms
    (let ((form (car forms))
          (remaining (cdr forms))
          (v-sym (gensym "v")))
      (if (not (list? form))
        `(let [,v-sym ,x] (if (nil? ,v-sym) nil (some-> (,form ,v-sym) ,@remaining)))
        `(let [,v-sym ,x] (if (nil? ,v-sym) nil (some-> (,(car form) ,v-sym ,@(cdr form)) ,@remaining)))))
    x))
''';

const String _sequences = r'''
;; Donjure sequence operations

(defn map [f coll]
  (loop [idx 0 result []]
    (if (= idx (count coll))
      result
      (recur (inc idx) (conj result (f (nth coll idx)))))))

(defn filter [pred coll]
  (loop [idx 0 result []]
    (if (= idx (count coll))
      result
      (let [item (nth coll idx)]
        (recur (inc idx)
               (if (pred item) (conj result item) result))))))

(defn remove [pred coll]
  (filter (fn [x] (not (pred x))) coll))

(defn reduce
  ([f coll]
    (if (empty? coll)
      (f)
      (reduce f (first coll) (rest coll))))
  ([f init coll]
    (loop [acc init idx 0]
      (if (= idx (count coll))
        acc
        (recur (f acc (nth coll idx)) (inc idx))))))

(defn map-indexed [f coll]
  (loop [idx 0 result []]
    (if (= idx (count coll))
      result
      (recur (inc idx) (conj result (f idx (nth coll idx)))))))

(defn keep [f coll]
  (loop [idx 0 result []]
    (if (= idx (count coll))
      result
      (let [val (f (nth coll idx))]
        (recur (inc idx)
               (if (nil? val) result (conj result val)))))))

(defn take [n coll]
  (let [len (count coll)
        end (if (< n len) n len)]
    (loop [idx 0 result []]
      (if (= idx end)
        result
        (recur (inc idx) (conj result (nth coll idx)))))))

(defn drop [n coll]
  (let [len (count coll)
        start (if (< n len) n len)]
    (loop [idx start result []]
      (if (= idx len)
        result
        (recur (inc idx) (conj result (nth coll idx)))))))

(defn take-while [pred coll]
  (loop [idx 0 result []]
    (if (= idx (count coll))
      result
      (let [item (nth coll idx)]
        (if (pred item)
          (recur (inc idx) (conj result item))
          result)))))

(defn drop-while [pred coll]
  (loop [idx 0]
    (if (= idx (count coll))
      []
      (if (pred (nth coll idx))
        (recur (inc idx))
        (drop idx coll)))))

(defn some [pred coll]
  (loop [idx 0]
    (if (= idx (count coll))
      nil
      (let [result (pred (nth coll idx))]
        (if result result (recur (inc idx)))))))

(defn every? [pred coll]
  (loop [idx 0]
    (if (= idx (count coll))
      true
      (if (pred (nth coll idx))
        (recur (inc idx))
        false))))

(defn not-any? [pred coll]
  (not (some pred coll)))

(defn not-every? [pred coll]
  (not (every? pred coll)))

(defn sort [coll]
  (let [items (vec coll)
        len (count items)]
    (if (<= len 1)
      items
      (loop [i 1 result items]
        (if (= i len)
          result
          (let [val (nth result i)]
            (recur (inc i)
              (loop [j (dec i) r result]
                (if (and (>= j 0) (> (nth r j) val))
                  (recur (dec j) (assoc r (inc j) (nth r j)))
                  (assoc r (inc j) val))))))))))

(defn sort-by [keyfn coll]
  (let [items (vec coll)
        len (count items)]
    (if (<= len 1)
      items
      (loop [i 1 result items]
        (if (= i len)
          result
          (let [val (nth result i)
                kval (keyfn val)]
            (recur (inc i)
              (loop [j (dec i) r result]
                (if (and (>= j 0) (> (keyfn (nth r j)) kval))
                  (recur (dec j) (assoc r (inc j) (nth r j)))
                  (assoc r (inc j) val))))))))))

(defn group-by [f coll]
  (reduce
    (fn [acc item]
      (let [k (f item)
            existing (get acc k [])]
        (assoc acc k (conj existing item))))
    {}
    coll))

(defn frequencies [coll]
  (reduce
    (fn [acc item]
      (assoc acc item (inc (get acc item 0))))
    {}
    coll))

(defn distinct [coll]
  (let [seen (atom #{})]
    (filter
      (fn [x]
        (if (contains? (deref seen) x)
          false
          (do (swap! seen conj x) true)))
      coll)))

(defn flatten [coll]
  (reduce
    (fn [acc item]
      (if (or (vector? item) (sequential? item))
        (concat acc (flatten item))
        (conj acc item)))
    []
    coll))

(defn interpose [sep coll]
  (if (empty? coll)
    []
    (loop [idx 1 result [(first coll)]]
      (if (= idx (count coll))
        result
        (recur (inc idx) (conj (conj result sep) (nth coll idx)))))))

(defn interleave [c1 c2]
  (let [len (min (count c1) (count c2))]
    (loop [idx 0 result []]
      (if (= idx len)
        result
        (recur (inc idx) (conj (conj result (nth c1 idx)) (nth c2 idx)))))))

(defn zipmap [ks vs]
  (loop [idx 0 result {}]
    (if (or (= idx (count ks)) (= idx (count vs)))
      result
      (recur (inc idx) (assoc result (nth ks idx) (nth vs idx))))))

(defn mapcat [f coll]
  (reduce (fn [acc item] (concat acc (f item))) [] coll))

(defn partition [n coll]
  (loop [idx 0 result []]
    (if (> (+ idx n) (count coll))
      result
      (recur (+ idx n)
             (conj result (loop [j 0 part []]
                            (if (= j n)
                              part
                              (recur (inc j) (conj part (nth coll (+ idx j)))))))))))

(defn partition-all [n coll]
  (loop [idx 0 result []]
    (if (>= idx (count coll))
      result
      (let [end (min (+ idx n) (count coll))]
        (recur end
               (conj result (loop [j idx part []]
                              (if (= j end)
                                part
                                (recur (inc j) (conj part (nth coll j)))))))))))
(defn keep-indexed [f coll]
  (loop [idx 0 result []]
    (if (= idx (count coll))
      result
      (let [val (f idx (nth coll idx))]
        (recur (inc idx)
               (if (nil? val) result (conj result val)))))))

(defn partition-by [f coll]
  (if (empty? coll)
    []
    (loop [idx 1
           result []
           current [(first coll)]
           prev-val (f (first coll))]
      (if (= idx (count coll))
        (conj result current)
        (let [item (nth coll idx)
              val (f item)]
          (if (= val prev-val)
            (recur (inc idx) result (conj current item) prev-val)
            (recur (inc idx) (conj result current) [item] val)))))))
''';

const String _functional = r'''
;; Donjure functional programming utilities

(defn partial [f &rest initial-args]
  (fn [&rest more-args]
    (apply f (concat initial-args more-args))))

(defn comp [&rest fns]
  (if (empty? fns)
    identity
    (let [reversed-fns (reverse fns)]
      (fn [&rest args]
        (let [first-result (apply (first reversed-fns) args)]
          (reduce (fn [acc f] (f acc)) first-result (rest reversed-fns)))))))

(defn complement [f]
  (fn [&rest args]
    (not (apply f args))))

(defn juxt [&rest fns]
  (fn [&rest args]
    (map (fn [f] (apply f args)) fns)))

(defn constantly [val]
  (fn [&rest args] val))

(defn fnil [f default-val]
  (fn [x &rest args]
    (apply f (conj [(if (nil? x) default-val x)] args))))

(defn memoize [f]
  (let [cache (atom {})]
    (fn [&rest args]
      (let [key (vec args)
            cached (get (deref cache) key)]
        (if (nil? cached)
          (let [result (apply f args)]
            (swap! cache assoc key result)
            result)
          cached)))))
''';

const String _nested = r'''
;; Donjure nested data structure operations

(defn get-in [m ks]
  (reduce (fn [acc k] (get acc k)) m ks))

(defn assoc-in [m ks v]
  (let [k (first ks)
        rest-ks (rest ks)]
    (if (empty? rest-ks)
      (assoc m k v)
      (assoc m k (assoc-in (get m k {}) rest-ks v)))))

(defn update [m k f &rest args]
  (if (nil? args)
    (assoc m k (f (get m k)))
    (assoc m k (apply f (get m k) args))))

(defn update-in [m ks f &rest args]
  (let [k (first ks)
        rest-ks (rest ks)]
    (if (empty? rest-ks)
      (if (nil? args)
        (assoc m k (f (get m k)))
        (assoc m k (apply f (get m k) args)))
      (assoc m k (update-in (get m k {}) rest-ks f)))))
''';

const String _effects = r'''
;; Donjure effect system — effects as data

(defn effect [type data]
  {:type type :data data})

(defn run-with-effects [effects handlers]
  (loop [idx 0]
    (when (not (= idx (count effects)))
      (let [e (nth effects idx)
            handler (get handlers (:type e))]
        (when handler
          (handler (:data e))))
      (recur (inc idx)))))

(defn test-effects [effects pred]
  (pred effects))
''';

const String _docs = r'''
;; Donjure structured docs — docs as data

(defn doc* [sym]
  (get (deref *doc-registry*) sym))

(defmacro doc (sym)
  `(doc* (quote ,sym)))

(defn find-doc [query]
  (let [registry (deref *doc-registry*)
        matches (atom [])]
    (loop [ks (keys registry) idx 0]
      (when (not (= idx (count ks)))
        (let [k (nth ks idx)
              meta (get registry k)
              doc-str (get meta :doc "")]
          (when (string-contains? doc-str query)
            (swap! matches conj k)))
        (recur ks (inc idx))))
    (deref matches)))
''';

const String _specs = r'''
;; Donjure gradual specs — validate at boundaries

(def *spec-registry* (atom {}))

(defn def-spec* [spec-key spec]
  (swap! *spec-registry* assoc spec-key spec))

(defmacro def-spec (spec-key spec)
  `(def-spec* ,spec-key ,spec))

(defn coll-of [pred]
  (fn [coll]
    (if (not (vector? coll))
      false
      (every? pred coll))))

(defn valid? [spec-key val]
  (let [spec (get (deref *spec-registry*) spec-key)]
    (if (nil? spec)
      false
      (if (fn? spec)
        (spec val)
        (if (map? spec)
          (every? (fn [k]
            (let [pred (get spec k)]
              (if (nil? pred)
                true
                (pred (get val k)))))
            (keys spec))
          false)))))

(defn explain [spec-key val]
  (let [spec (get (deref *spec-registry*) spec-key)]
    (if (nil? spec)
      [{:error "unknown spec" :spec spec-key}]
      (if (fn? spec)
        (if (spec val)
          nil
          [{:error "failed predicate" :value val}])
        (if (map? spec)
          (let [errors (atom [])]
            (loop [ks (keys spec) idx 0]
              (when (not (= idx (count ks)))
                (let [k (nth ks idx)
                      pred (get spec k)
                      v (get val k)]
                  (when (not (pred v))
                    (swap! errors conj
                      (hash-map :key k :predicate (str pred) :got v))))
                (recur ks (inc idx))))
            (let [result (deref errors)]
              (if (empty? result) nil result)))
          nil)))))
''';
