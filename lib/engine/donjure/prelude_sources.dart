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
          (kw-args (syms-to-keywords args-vec))
          (body-cell (cons 'do fn-body))
          (calls (extract-calls body-cell))
          (reads (extract-reads body-cell))
          (effects (extract-effects body-cell))
          (is-pure (and (empty? reads) (empty? effects)))
          (auto-meta (assoc (assoc (assoc (assoc
            (assoc (hash-map) :args-list kw-args)
            :calls calls) :reads reads) :effects effects) :pure is-pure)))
      `(do
         (def ,fname (fn ,args-vec ,@fn-body))
         (swap! *doc-registry* assoc (quote ,fname)
           (merge ,auto-meta ,first-arg))))
    (let ((kw-args (syms-to-keywords first-arg))
          (body-cell (cons 'do rest-body))
          (calls (extract-calls body-cell))
          (reads (extract-reads body-cell))
          (effects (extract-effects body-cell))
          (is-pure (and (empty? reads) (empty? effects)))
          (auto-meta (assoc (assoc (assoc (assoc
            (assoc (hash-map) :args-list kw-args)
            :calls calls) :reads reads) :effects effects) :pure is-pure)))
      `(do
         (def ,fname (fn ,first-arg ,@rest-body))
         (swap! *doc-registry* assoc (quote ,fname) ,auto-meta)))))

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

;; Register macro docs (macros don't go through defn, so manual registration)
;; Use (quote sym) to get the symbol, not the macro value.
(do
  (swap! *doc-registry* assoc (quote when) {:doc "Evaluate body when test is truthy" :args-list [:test :body] :tags [:control]})
  (swap! *doc-registry* assoc (quote when-not) {:doc "Evaluate body when test is falsy" :args-list [:test :body] :tags [:control]})
  (swap! *doc-registry* assoc (quote if-let) {:doc "Bind expr, evaluate then if truthy, else otherwise" :args-list [:bindings :then :else] :tags [:control :binding]})
  (swap! *doc-registry* assoc (quote when-let) {:doc "Bind expr, evaluate body if truthy" :args-list [:bindings :body] :tags [:control :binding]})
  (swap! *doc-registry* assoc (quote cond%) {:doc "Multi-branch conditional: (cond test1 expr1 :else default)" :args-list [:clauses] :tags [:control]})
  (swap! *doc-registry* assoc (quote doseq) {:doc "Iterate over collection: (doseq [x coll] body)" :args-list [:bindings :body] :tags [:control :iteration]})
  (swap! *doc-registry* assoc (quote dotimes) {:doc "Repeat n times: (dotimes [i n] body)" :args-list [:bindings :body] :tags [:control :iteration]})
  (swap! *doc-registry* assoc (quote ->) {:doc "Thread-first: insert x as first arg in each form" :args-list [:x :forms] :tags [:threading]})
  (swap! *doc-registry* assoc (quote ->>) {:doc "Thread-last: insert x as last arg in each form" :args-list [:x :forms] :tags [:threading]})
  (swap! *doc-registry* assoc (quote as->) {:doc "Thread with named binding: (as-> expr sym forms)" :args-list [:expr :sym :forms] :tags [:threading]})
  (swap! *doc-registry* assoc (quote some->) {:doc "Nil-safe thread-first: short-circuit on nil" :args-list [:x :forms] :tags [:threading]}))
''';

const String _sequences = r'''
;; Donjure sequence operations — higher-order functions on collections

(defn map {:doc "Apply f to each element, return vector of results" :tags [:sequence :pure]} [f coll]
  (loop [idx 0 result []]
    (if (= idx (count coll))
      result
      (recur (inc idx) (conj result (f (nth coll idx)))))))

(defn filter {:doc "Return elements where pred is truthy" :tags [:sequence :pure]} [pred coll]
  (loop [idx 0 result []]
    (if (= idx (count coll))
      result
      (let [item (nth coll idx)]
        (recur (inc idx)
               (if (pred item) (conj result item) result))))))

(defn remove {:doc "Return elements where pred is falsy" :tags [:sequence :pure] :see-also [:filter]} [pred coll]
  (filter (fn [x] (not (pred x))) coll))

(defn reduce
  {:doc "Reduce coll with f. Two arities: (reduce f coll) or (reduce f init coll)" :tags [:sequence :pure]}
  ([f coll]
    (if (empty? coll)
      (f)
      (reduce f (first coll) (rest coll))))
  ([f init coll]
    (loop [acc init idx 0]
      (if (= idx (count coll))
        acc
        (recur (f acc (nth coll idx)) (inc idx))))))

(defn map-indexed {:doc "Apply f(index, item) to each element" :tags [:sequence :pure] :see-also [:map]} [f coll]
  (loop [idx 0 result []]
    (if (= idx (count coll))
      result
      (recur (inc idx) (conj result (f idx (nth coll idx)))))))

(defn keep {:doc "Apply f to each element, keep non-nil results" :tags [:sequence :pure] :see-also [:map :filter]} [f coll]
  (loop [idx 0 result []]
    (if (= idx (count coll))
      result
      (let [val (f (nth coll idx))]
        (recur (inc idx)
               (if (nil? val) result (conj result val)))))))

(defn take {:doc "Return first n elements" :tags [:sequence :pure]} [n coll]
  (let [len (count coll)
        end (if (< n len) n len)]
    (loop [idx 0 result []]
      (if (= idx end)
        result
        (recur (inc idx) (conj result (nth coll idx)))))))

(defn drop {:doc "Return all but first n elements" :tags [:sequence :pure]} [n coll]
  (let [len (count coll)
        start (if (< n len) n len)]
    (loop [idx start result []]
      (if (= idx len)
        result
        (recur (inc idx) (conj result (nth coll idx)))))))

(defn take-while {:doc "Return leading elements while pred is truthy" :tags [:sequence :pure]} [pred coll]
  (loop [idx 0 result []]
    (if (= idx (count coll))
      result
      (let [item (nth coll idx)]
        (if (pred item)
          (recur (inc idx) (conj result item))
          result)))))

(defn drop-while {:doc "Drop leading elements while pred is truthy" :tags [:sequence :pure]} [pred coll]
  (loop [idx 0]
    (if (= idx (count coll))
      []
      (if (pred (nth coll idx))
        (recur (inc idx))
        (drop idx coll)))))

(defn some {:doc "Return first truthy result of (pred item), or nil" :tags [:sequence :pure]} [pred coll]
  (loop [idx 0]
    (if (= idx (count coll))
      nil
      (let [result (pred (nth coll idx))]
        (if result result (recur (inc idx)))))))

(defn every? {:doc "True if pred is truthy for all elements" :tags [:sequence :predicate :pure]} [pred coll]
  (loop [idx 0]
    (if (= idx (count coll))
      true
      (if (pred (nth coll idx))
        (recur (inc idx))
        false))))

(defn not-any? {:doc "True if pred is falsy for all elements" :tags [:sequence :predicate :pure] :see-also [:some :every?]} [pred coll]
  (not (some pred coll)))

(defn not-every? {:doc "True if pred is falsy for at least one element" :tags [:sequence :predicate :pure] :see-also [:every?]} [pred coll]
  (not (every? pred coll)))

(defn sort {:doc "Sort collection in ascending order" :tags [:sequence :pure]} [coll]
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

(defn sort-by {:doc "Sort by key function" :tags [:sequence :pure] :see-also [:sort]} [keyfn coll]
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

(defn group-by {:doc "Group elements by (f item), return map of key to vector" :tags [:sequence :collection :pure]} [f coll]
  (reduce
    (fn [acc item]
      (let [k (f item)
            existing (get acc k [])]
        (assoc acc k (conj existing item))))
    {}
    coll))

(defn frequencies {:doc "Return map of element to occurrence count" :tags [:sequence :collection :pure]} [coll]
  (reduce
    (fn [acc item]
      (assoc acc item (inc (get acc item 0))))
    {}
    coll))

(defn distinct {:doc "Return elements with duplicates removed" :tags [:sequence :pure]} [coll]
  (let [seen (atom #{})]
    (filter
      (fn [x]
        (if (contains? (deref seen) x)
          false
          (do (swap! seen conj x) true)))
      coll)))

(defn flatten {:doc "Recursively flatten nested collections" :tags [:sequence :pure]} [coll]
  (reduce
    (fn [acc item]
      (if (or (vector? item) (sequential? item))
        (concat acc (flatten item))
        (conj acc item)))
    []
    coll))

(defn interpose {:doc "Insert sep between elements" :tags [:sequence :pure]} [sep coll]
  (if (empty? coll)
    []
    (loop [idx 1 result [(first coll)]]
      (if (= idx (count coll))
        result
        (recur (inc idx) (conj (conj result sep) (nth coll idx)))))))

(defn interleave {:doc "Interleave elements from two collections" :tags [:sequence :pure]} [c1 c2]
  (let [len (min (count c1) (count c2))]
    (loop [idx 0 result []]
      (if (= idx len)
        result
        (recur (inc idx) (conj (conj result (nth c1 idx)) (nth c2 idx)))))))

(defn zipmap {:doc "Create map from keys and values vectors" :tags [:collection :pure]} [ks vs]
  (loop [idx 0 result {}]
    (if (or (= idx (count ks)) (= idx (count vs)))
      result
      (recur (inc idx) (assoc result (nth ks idx) (nth vs idx))))))

(defn mapcat {:doc "Map f over coll and concatenate results" :tags [:sequence :pure] :see-also [:map :concat]} [f coll]
  (reduce (fn [acc item] (concat acc (f item))) [] coll))

(defn partition {:doc "Partition coll into groups of n (drops incomplete)" :tags [:sequence :pure] :see-also [:partition-all]} [n coll]
  (loop [idx 0 result []]
    (if (> (+ idx n) (count coll))
      result
      (recur (+ idx n)
             (conj result (loop [j 0 part []]
                            (if (= j n)
                              part
                              (recur (inc j) (conj part (nth coll (+ idx j)))))))))))

(defn partition-all {:doc "Partition coll into groups of n (includes incomplete)" :tags [:sequence :pure] :see-also [:partition]} [n coll]
  (loop [idx 0 result []]
    (if (>= idx (count coll))
      result
      (let [end (min (+ idx n) (count coll))]
        (recur end
               (conj result (loop [j idx part []]
                              (if (= j end)
                                part
                                (recur (inc j) (conj part (nth coll j)))))))))))

(defn keep-indexed {:doc "Apply f(index, item), keep non-nil results" :tags [:sequence :pure] :see-also [:keep :map-indexed]} [f coll]
  (loop [idx 0 result []]
    (if (= idx (count coll))
      result
      (let [val (f idx (nth coll idx))]
        (recur (inc idx)
               (if (nil? val) result (conj result val)))))))

(defn partition-by {:doc "Split coll at boundaries where f changes value" :tags [:sequence :pure] :see-also [:group-by]} [f coll]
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

(defn partial {:doc "Return fn with initial args pre-applied" :tags [:functional :pure]} [f &rest initial-args]
  (fn [&rest more-args]
    (apply f (concat initial-args more-args))))

(defn comp {:doc "Compose functions right-to-left: ((comp f g) x) = (f (g x))" :tags [:functional :pure]} [&rest fns]
  (if (empty? fns)
    identity
    (let [reversed-fns (reverse fns)]
      (fn [&rest args]
        (let [first-result (apply (first reversed-fns) args)]
          (reduce (fn [acc f] (f acc)) first-result (rest reversed-fns)))))))

(defn complement {:doc "Return fn that negates f's result" :tags [:functional :pure]} [f]
  (fn [&rest args]
    (not (apply f args))))

(defn juxt {:doc "Return fn that applies each f and collects results in vector" :tags [:functional :pure]} [&rest fns]
  (fn [&rest args]
    (map (fn [f] (apply f args)) fns)))

(defn constantly {:doc "Return fn that always returns val" :tags [:functional :pure]} [val]
  (fn [&rest args] val))

(defn fnil {:doc "Return fn that replaces nil first arg with default-val" :tags [:functional :pure]} [f default-val]
  (fn [x &rest args]
    (apply f (conj [(if (nil? x) default-val x)] args))))

(defn memoize {:doc "Return cached version of f (by args vector)" :tags [:functional :stateful]} [f]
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

(defn get-in {:doc "Get value at nested key path" :tags [:collection :pure] :see-also [:assoc-in :update-in]} [m ks]
  (reduce (fn [acc k] (get acc k)) m ks))

(defn assoc-in {:doc "Set value at nested key path, creating maps as needed" :tags [:collection :pure] :see-also [:get-in :update-in]} [m ks v]
  (let [k (first ks)
        rest-ks (rest ks)]
    (if (empty? rest-ks)
      (assoc m k v)
      (assoc m k (assoc-in (get m k {}) rest-ks v)))))

(defn update {:doc "Update value at key by applying f" :tags [:collection :pure] :see-also [:update-in :assoc]} [m k f &rest args]
  (if (nil? args)
    (assoc m k (f (get m k)))
    (assoc m k (apply f (get m k) args))))

(defn update-in {:doc "Update value at nested key path by applying f" :tags [:collection :pure] :see-also [:get-in :assoc-in]} [m ks f &rest args]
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

(defn effect {:doc "Create an effect descriptor" :tags [:effect :pure]} [type data]
  {:type type :data data})

(defn run-with-effects {:doc "Execute effects by dispatching to handler map, returns vector of handler results" :tags [:effect]} [effects handlers]
  (loop [idx 0 results []]
    (if (= idx (count effects))
      results
      (let [e (nth effects idx)
            handler (get handlers (:type e))
            result (if handler (handler (:data e)) nil)]
        (recur (inc idx) (conj results result))))))

(defn test-effects {:doc "Assert on collected effects without executing them" :tags [:effect :testing :pure]} [effects pred]
  (pred effects))
''';

const String _docs = r'''
;; Donjure structured docs — docs as data
;; Standard metadata keys:
;;   :doc      — description string
;;   :args     — {:name "desc"} per-arg docs
;;   :args-list — auto-derived [:x :y] (set by defn)
;;   :returns  — return description string
;;   :examples — vector of example strings
;;   :tags     — vector of keywords (:pure :collection :sequence etc.)
;;   :see-also — vector of related function keywords (e.g. [:map :filter])

(defn doc* [sym]
  (get (deref *doc-registry*) sym))

(defmacro doc (sym)
  `(doc* (quote ,sym)))

;; find-doc — search by string or map query
;; (find-doc "greeting")         → search :doc field
;; (find-doc {:tags :pure})      → find fns tagged :pure
;; (find-doc {:tags :collection})→ find collection fns
(defn find-doc [query]
  (let [registry (deref *doc-registry*)
        matches (atom [])]
    (loop [ks (keys registry) idx 0]
      (when (not (= idx (count ks)))
        (let [k (nth ks idx)
              meta (get registry k)]
          (if (string? query)
            ;; String search: match against :doc field
            (when (string-contains? (get meta :doc "") query)
              (swap! matches conj k))
            ;; Map search: each query key/value must match
            (when (map? query)
              (let [all-match (atom true)]
                (doseq [qk (keys query)]
                  (let [qv (get query qk)
                        mv (get meta qk)]
                    (when (not (if (set? mv)
                                 (contains? mv qv)
                                 (if (vector? mv)
                                   (some (fn [x] (= x qv)) mv)
                                   (= mv qv))))
                      (reset! all-match false))))
                (when (deref all-match)
                  (swap! matches conj k))))))
        (recur ks (inc idx))))
    (deref matches)))

;; print-doc — pretty-print function documentation
(defn print-doc* [sym]
  (let [meta (doc* sym)]
    (if (nil? meta)
      (println "No docs for" (str sym))
      (do
        (println (str sym) "—" (get meta :doc "(no description)"))
        (when (get meta :args-list)
          (println "  Args:" (get meta :args-list)))
        (when (get meta :args)
          (doseq [k (keys (get meta :args))]
            (println "   " (str k) "—" (get (get meta :args) k))))
        (when (get meta :returns)
          (println "  Returns:" (get meta :returns)))
        (when (get meta :tags)
          (println "  Tags:" (get meta :tags)))
        (when (get meta :examples)
          (println "  Examples:")
          (doseq [ex (get meta :examples)]
            (println "   " ex)))
        (when (get meta :see-also)
          (println "  See also:" (get meta :see-also)))))))

(defmacro print-doc (sym)
  `(print-doc* (quote ,sym)))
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

;; ── Instrumentation ──

(def *original-fns* (atom {}))

(defn instrument* [fname]
  (let [meta-map (get (deref *doc-registry*) fname)
        spec-in-key (get meta-map :spec-in)
        spec-out-key (get meta-map :spec-out)
        original (resolve fname)]
    (when (nil? original)
      (throw (str "Cannot instrument undefined: " fname)))
    (when (and (nil? spec-in-key) (nil? spec-out-key))
      (throw (str "No :spec-in or :spec-out for " fname)))
    (swap! *original-fns* assoc fname original)
    (redef! fname
      (fn [& args]
        (when spec-in-key
          (let [errors (explain spec-in-key (first args))]
            (when (not (nil? errors))
              (throw (str "spec-in failed for " fname ": " (pr-str errors))))))
        (let [result (apply original args)]
          (when spec-out-key
            (let [errors (explain spec-out-key result)]
              (when (not (nil? errors))
                (throw (str "spec-out failed for " fname ": " (pr-str errors))))))
          result)))
    :instrumented))

(defmacro instrument (fname)
  `(instrument* (quote ,fname)))

(defn unstrument* [fname]
  (let [orig (get (deref *original-fns*) fname)]
    (when (not (nil? orig))
      (redef! fname orig)
      (swap! *original-fns* dissoc fname))
    :unstrumented))

(defmacro unstrument (fname)
  `(unstrument* (quote ,fname)))
''';
