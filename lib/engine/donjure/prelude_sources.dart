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
  _primitiveDocs,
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
  (swap! *doc-registry* assoc (quote when) {:doc "Evaluate body when test is truthy" :args-list [:test :body] :tags [:control] :module :control})
  (swap! *doc-registry* assoc (quote when-not) {:doc "Evaluate body when test is falsy" :args-list [:test :body] :tags [:control] :module :control})
  (swap! *doc-registry* assoc (quote if-let) {:doc "Bind expr, evaluate then if truthy, else otherwise" :args-list [:bindings :then :else] :tags [:control :binding] :module :control})
  (swap! *doc-registry* assoc (quote when-let) {:doc "Bind expr, evaluate body if truthy" :args-list [:bindings :body] :tags [:control :binding] :module :control})
  (swap! *doc-registry* assoc (quote cond%) {:doc "Multi-branch conditional: (cond test1 expr1 :else default)" :args-list [:clauses] :tags [:control] :module :control})
  (swap! *doc-registry* assoc (quote doseq) {:doc "Iterate over collection: (doseq [x coll] body)" :args-list [:bindings :body] :tags [:control :iteration] :module :control})
  (swap! *doc-registry* assoc (quote dotimes) {:doc "Repeat n times: (dotimes [i n] body)" :args-list [:bindings :body] :tags [:control :iteration] :module :control})
  (swap! *doc-registry* assoc (quote ->) {:doc "Thread-first: insert x as first arg in each form" :args-list [:x :forms] :tags [:threading] :module :threading})
  (swap! *doc-registry* assoc (quote ->>) {:doc "Thread-last: insert x as last arg in each form" :args-list [:x :forms] :tags [:threading] :module :threading})
  (swap! *doc-registry* assoc (quote as->) {:doc "Thread with named binding: (as-> expr sym forms)" :args-list [:expr :sym :forms] :tags [:threading] :module :threading})
  (swap! *doc-registry* assoc (quote some->) {:doc "Nil-safe thread-first: short-circuit on nil" :args-list [:x :forms] :tags [:threading] :module :threading}))
''';

const String _sequences = r'''
;; Donjure sequence operations — higher-order functions on collections

(defn map {:doc "Apply f to each element, return vector of results" :tags [:sequence :pure] :module :sequences} [f coll]
  (loop [idx 0 result []]
    (if (= idx (count coll))
      result
      (recur (inc idx) (conj result (f (nth coll idx)))))))

(defn filter {:doc "Return elements where pred is truthy" :tags [:sequence :pure] :module :sequences} [pred coll]
  (loop [idx 0 result []]
    (if (= idx (count coll))
      result
      (let [item (nth coll idx)]
        (recur (inc idx)
               (if (pred item) (conj result item) result))))))

(defn remove {:doc "Return elements where pred is falsy" :tags [:sequence :pure] :see-also [:filter] :module :sequences} [pred coll]
  (filter (fn [x] (not (pred x))) coll))

(defn reduce
  {:doc "Reduce coll with f. Two arities: (reduce f coll) or (reduce f init coll)" :tags [:sequence :pure] :module :sequences}
  ([f coll]
    (if (empty? coll)
      (f)
      (reduce f (first coll) (rest coll))))
  ([f init coll]
    (loop [acc init idx 0]
      (if (= idx (count coll))
        acc
        (recur (f acc (nth coll idx)) (inc idx))))))

(defn map-indexed {:doc "Apply f(index, item) to each element" :tags [:sequence :pure] :see-also [:map] :module :sequences} [f coll]
  (loop [idx 0 result []]
    (if (= idx (count coll))
      result
      (recur (inc idx) (conj result (f idx (nth coll idx)))))))

(defn keep {:doc "Apply f to each element, keep non-nil results" :tags [:sequence :pure] :see-also [:map :filter] :module :sequences} [f coll]
  (loop [idx 0 result []]
    (if (= idx (count coll))
      result
      (let [val (f (nth coll idx))]
        (recur (inc idx)
               (if (nil? val) result (conj result val)))))))

(defn take {:doc "Return first n elements" :tags [:sequence :pure] :module :sequences} [n coll]
  (let [len (count coll)
        end (if (< n len) n len)]
    (loop [idx 0 result []]
      (if (= idx end)
        result
        (recur (inc idx) (conj result (nth coll idx)))))))

(defn drop {:doc "Return all but first n elements" :tags [:sequence :pure] :module :sequences} [n coll]
  (let [len (count coll)
        start (if (< n len) n len)]
    (loop [idx start result []]
      (if (= idx len)
        result
        (recur (inc idx) (conj result (nth coll idx)))))))

(defn take-while {:doc "Return leading elements while pred is truthy" :tags [:sequence :pure] :module :sequences} [pred coll]
  (loop [idx 0 result []]
    (if (= idx (count coll))
      result
      (let [item (nth coll idx)]
        (if (pred item)
          (recur (inc idx) (conj result item))
          result)))))

(defn drop-while {:doc "Drop leading elements while pred is truthy" :tags [:sequence :pure] :module :sequences} [pred coll]
  (loop [idx 0]
    (if (= idx (count coll))
      []
      (if (pred (nth coll idx))
        (recur (inc idx))
        (drop idx coll)))))

(defn some {:doc "Return first truthy result of (pred item), or nil" :tags [:sequence :pure] :module :sequences} [pred coll]
  (loop [idx 0]
    (if (= idx (count coll))
      nil
      (let [result (pred (nth coll idx))]
        (if result result (recur (inc idx)))))))

(defn every? {:doc "True if pred is truthy for all elements" :tags [:sequence :predicate :pure] :module :sequences} [pred coll]
  (loop [idx 0]
    (if (= idx (count coll))
      true
      (if (pred (nth coll idx))
        (recur (inc idx))
        false))))

(defn not-any? {:doc "True if pred is falsy for all elements" :tags [:sequence :predicate :pure] :see-also [:some :every?] :module :sequences} [pred coll]
  (not (some pred coll)))

(defn not-every? {:doc "True if pred is falsy for at least one element" :tags [:sequence :predicate :pure] :see-also [:every?] :module :sequences} [pred coll]
  (not (every? pred coll)))

(defn sort {:doc "Sort collection in ascending order" :tags [:sequence :pure] :module :sequences} [coll]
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

(defn sort-by {:doc "Sort by key function" :tags [:sequence :pure] :see-also [:sort] :module :sequences} [keyfn coll]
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

(defn group-by {:doc "Group elements by (f item), return map of key to vector" :tags [:sequence :collection :pure] :module :sequences} [f coll]
  (reduce
    (fn [acc item]
      (let [k (f item)
            existing (get acc k [])]
        (assoc acc k (conj existing item))))
    {}
    coll))

(defn frequencies {:doc "Return map of element to occurrence count" :tags [:sequence :collection :pure] :module :sequences} [coll]
  (reduce
    (fn [acc item]
      (assoc acc item (inc (get acc item 0))))
    {}
    coll))

(defn distinct {:doc "Return elements with duplicates removed" :tags [:sequence :pure] :module :sequences} [coll]
  (let [seen (atom #{})]
    (filter
      (fn [x]
        (if (contains? (deref seen) x)
          false
          (do (swap! seen conj x) true)))
      coll)))

(defn flatten {:doc "Recursively flatten nested collections" :tags [:sequence :pure] :module :sequences} [coll]
  (reduce
    (fn [acc item]
      (if (or (vector? item) (sequential? item))
        (concat acc (flatten item))
        (conj acc item)))
    []
    coll))

(defn interpose {:doc "Insert sep between elements" :tags [:sequence :pure] :module :sequences} [sep coll]
  (if (empty? coll)
    []
    (loop [idx 1 result [(first coll)]]
      (if (= idx (count coll))
        result
        (recur (inc idx) (conj (conj result sep) (nth coll idx)))))))

(defn interleave {:doc "Interleave elements from two collections" :tags [:sequence :pure] :module :sequences} [c1 c2]
  (let [len (min (count c1) (count c2))]
    (loop [idx 0 result []]
      (if (= idx len)
        result
        (recur (inc idx) (conj (conj result (nth c1 idx)) (nth c2 idx)))))))

(defn zipmap {:doc "Create map from keys and values vectors" :tags [:collection :pure] :module :sequences} [ks vs]
  (loop [idx 0 result {}]
    (if (or (= idx (count ks)) (= idx (count vs)))
      result
      (recur (inc idx) (assoc result (nth ks idx) (nth vs idx))))))

(defn mapcat {:doc "Map f over coll and concatenate results" :tags [:sequence :pure] :see-also [:map :concat] :module :sequences} [f coll]
  (reduce (fn [acc item] (concat acc (f item))) [] coll))

(defn partition {:doc "Partition coll into groups of n (drops incomplete)" :tags [:sequence :pure] :see-also [:partition-all] :module :sequences} [n coll]
  (loop [idx 0 result []]
    (if (> (+ idx n) (count coll))
      result
      (recur (+ idx n)
             (conj result (loop [j 0 part []]
                            (if (= j n)
                              part
                              (recur (inc j) (conj part (nth coll (+ idx j)))))))))))

(defn partition-all {:doc "Partition coll into groups of n (includes incomplete)" :tags [:sequence :pure] :see-also [:partition] :module :sequences} [n coll]
  (loop [idx 0 result []]
    (if (>= idx (count coll))
      result
      (let [end (min (+ idx n) (count coll))]
        (recur end
               (conj result (loop [j idx part []]
                              (if (= j end)
                                part
                                (recur (inc j) (conj part (nth coll j)))))))))))

(defn keep-indexed {:doc "Apply f(index, item), keep non-nil results" :tags [:sequence :pure] :see-also [:keep :map-indexed] :module :sequences} [f coll]
  (loop [idx 0 result []]
    (if (= idx (count coll))
      result
      (let [val (f idx (nth coll idx))]
        (recur (inc idx)
               (if (nil? val) result (conj result val)))))))

(defn partition-by {:doc "Split coll at boundaries where f changes value" :tags [:sequence :pure] :see-also [:group-by] :module :sequences} [f coll]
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

(defn partial {:doc "Return fn with initial args pre-applied" :tags [:functional :pure] :module :functional} [f &rest initial-args]
  (fn [&rest more-args]
    (apply f (concat initial-args more-args))))

(defn comp {:doc "Compose functions right-to-left: ((comp f g) x) = (f (g x))" :tags [:functional :pure] :module :functional} [&rest fns]
  (if (empty? fns)
    identity
    (let [reversed-fns (reverse fns)]
      (fn [&rest args]
        (let [first-result (apply (first reversed-fns) args)]
          (reduce (fn [acc f] (f acc)) first-result (rest reversed-fns)))))))

(defn complement {:doc "Return fn that negates f's result" :tags [:functional :pure] :module :functional} [f]
  (fn [&rest args]
    (not (apply f args))))

(defn juxt {:doc "Return fn that applies each f and collects results in vector" :tags [:functional :pure] :module :functional} [&rest fns]
  (fn [&rest args]
    (map (fn [f] (apply f args)) fns)))

(defn constantly {:doc "Return fn that always returns val" :tags [:functional :pure] :module :functional} [val]
  (fn [&rest args] val))

(defn fnil {:doc "Return fn that replaces nil first arg with default-val" :tags [:functional :pure] :module :functional} [f default-val]
  (fn [x &rest args]
    (apply f (conj [(if (nil? x) default-val x)] args))))

(defn memoize {:doc "Return cached version of f (by args vector)" :tags [:functional :stateful] :module :functional} [f]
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

(defn get-in {:doc "Get value at nested key path" :tags [:collection :pure] :see-also [:assoc-in :update-in] :module :nested} [m ks]
  (reduce (fn [acc k] (get acc k)) m ks))

(defn assoc-in {:doc "Set value at nested key path, creating maps as needed" :tags [:collection :pure] :see-also [:get-in :update-in] :module :nested} [m ks v]
  (let [k (first ks)
        rest-ks (rest ks)]
    (if (empty? rest-ks)
      (assoc m k v)
      (assoc m k (assoc-in (get m k {}) rest-ks v)))))

(defn update {:doc "Update value at key by applying f" :tags [:collection :pure] :see-also [:update-in :assoc] :module :nested} [m k f &rest args]
  (if (nil? args)
    (assoc m k (f (get m k)))
    (assoc m k (apply f (get m k) args))))

(defn update-in {:doc "Update value at nested key path by applying f" :tags [:collection :pure] :see-also [:get-in :assoc-in] :module :nested} [m ks f &rest args]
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

(defn effect {:doc "Create an effect descriptor" :tags [:effect :pure] :module :effects} [type data]
  {:type type :data data})

;; do-effects — collect effect descriptors into a vector
(defmacro do-effects (&rest effect-forms)
  `(vector ,@effect-forms))

;; Register do-effects macro docs (macros don't go through defn)
(swap! *doc-registry* assoc (quote do-effects)
  {:doc "Macro: collect effect descriptors into a vector"
   :args-list [:&effect-forms]
   :tags [:effect :pure]
   :module :effects})

(defn run-with-effects {:doc "Execute effects by dispatching to handler map, returns vector of handler results" :tags [:effect] :module :effects} [effects handlers]
  (loop [idx 0 results []]
    (if (= idx (count effects))
      results
      (let [e (nth effects idx)
            handler (get handlers (:type e))
            result (if handler (handler (:data e)) nil)]
        (recur (inc idx) (conj results result))))))

(defn test-effects {:doc "Assert on collected effects without executing them" :tags [:effect :testing :pure] :module :effects} [effects pred]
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

(defn doc* {:doc "Return metadata map for sym from doc registry" :args-list [:sym] :tags [:docs :pure] :module :docs} [sym]
  (get (deref *doc-registry*) sym))

(defmacro doc (sym)
  `(doc* (quote ,sym)))

;; find-doc — search by string or map query
;; (find-doc "greeting")         → search :doc field
;; (find-doc {:tags :pure})      → find fns tagged :pure
;; (find-doc {:module :effects}) → find all effect-system fns
(defn find-doc {:doc "Search docs. String matches :doc text. Map matches fields: {:tags :pure}, {:module :effects}" :args-list [:query] :tags [:docs :pure] :module :docs} [query]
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
(defn print-doc* {:doc "Pretty-print documentation for sym" :args-list [:sym] :tags [:docs :io] :module :docs} [sym]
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

;; Register doc macro docs
(do
  (swap! *doc-registry* assoc (quote doc) {:doc "Macro: return metadata map for symbol" :args-list [:sym] :tags [:docs :pure] :module :docs})
  (swap! *doc-registry* assoc (quote print-doc) {:doc "Macro: pretty-print documentation for symbol" :args-list [:sym] :tags [:docs :io] :module :docs}))

;; list-all-docs — return all registered symbols sorted by module
(defn list-all-docs {:doc "Return all documented symbols as vector of {:sym :doc :module}" :tags [:docs :pure] :module :docs} []
  (let [registry (deref *doc-registry*)
        ks (keys registry)]
    (loop [idx 0 result []]
      (if (= idx (count ks))
        result
        (let [k (nth ks idx)
              meta (get registry k)]
          (recur (inc idx)
                 (conj result {:sym k :doc (get meta :doc) :module (get meta :module)})))))))

;; list-modules — return map of module keyword → vector of symbols in that module
(defn list-modules {:doc "Return map of module keyword to vector of symbols in that module" :tags [:docs :pure] :module :docs} []
  (let [registry (deref *doc-registry*)
        ks (keys registry)
        result (atom {})]
    (loop [idx 0]
      (when (not (= idx (count ks)))
        (let [k (nth ks idx)
              meta (get registry k)
              mod (get meta :module)]
          (when mod
            (swap! result (fn [r]
              (assoc r mod (conj (get r mod []) k))))))
        (recur (inc idx))))
    (deref result)))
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

;; Register spec function docs
(do
  (swap! *doc-registry* assoc (quote def-spec*) {:doc "Register a spec predicate or map under spec-key" :args-list [:spec-key :spec] :tags [:spec] :module :specs})
  (swap! *doc-registry* assoc (quote def-spec) {:doc "Macro: register a spec — (def-spec :key pred-or-map)" :args-list [:spec-key :spec] :tags [:spec] :module :specs})
  (swap! *doc-registry* assoc (quote coll-of) {:doc "Return a spec predicate that validates every element with pred" :args-list [:pred] :tags [:spec :pure] :module :specs})
  (swap! *doc-registry* assoc (quote valid?) {:doc "Check if val satisfies the spec registered under spec-key" :args-list [:spec-key :val] :tags [:spec :pure] :module :specs})
  (swap! *doc-registry* assoc (quote explain) {:doc "Return vector of error maps if val fails spec, nil if valid" :args-list [:spec-key :val] :tags [:spec :pure] :module :specs})
  (swap! *doc-registry* assoc (quote instrument*) {:doc "Wrap function fname with spec-in/spec-out validation" :args-list [:fname] :tags [:spec :stateful] :module :specs})
  (swap! *doc-registry* assoc (quote instrument) {:doc "Macro: instrument a defn for spec validation" :args-list [:fname] :tags [:spec :stateful] :module :specs})
  (swap! *doc-registry* assoc (quote unstrument*) {:doc "Remove spec instrumentation, restore original function" :args-list [:fname] :tags [:spec :stateful] :module :specs})
  (swap! *doc-registry* assoc (quote unstrument) {:doc "Macro: remove spec instrumentation" :args-list [:fname] :tags [:spec :stateful] :module :specs}))
''';

const String _primitiveDocs = r'''
;; Register documentation for all Dart-level primitives.
;; These are defined in core_primitives.dart but need *doc-registry* entries.

;; ── Module defs ──

(do
  ;; Module descriptors — queryable via (find-doc {:module :xyz})
  (swap! *doc-registry* assoc (quote module:predicates) {:doc "Type predicates — test the type of a value" :module :predicates :tags [:module]})
  (swap! *doc-registry* assoc (quote module:collections) {:doc "Core collection operations — count, conj, get, assoc, dissoc, etc." :module :collections :tags [:module]})
  (swap! *doc-registry* assoc (quote module:sequences) {:doc "Higher-order sequence operations — map, filter, reduce, sort, etc." :module :sequences :tags [:module]})
  (swap! *doc-registry* assoc (quote module:functional) {:doc "Functional programming — partial, comp, juxt, memoize, etc." :module :functional :tags [:module]})
  (swap! *doc-registry* assoc (quote module:nested) {:doc "Nested data structure operations — get-in, assoc-in, update-in" :module :nested :tags [:module]})
  (swap! *doc-registry* assoc (quote module:strings) {:doc "String operations — str, subs, name, keyword, symbol" :module :strings :tags [:module]})
  (swap! *doc-registry* assoc (quote module:atoms) {:doc "Mutable state — atom, deref, reset!, swap!, watches" :module :atoms :tags [:module]})
  (swap! *doc-registry* assoc (quote module:math) {:doc "Math and numeric operations — inc, dec, abs, pos?, neg?" :module :math :tags [:module]})
  (swap! *doc-registry* assoc (quote module:comparison) {:doc "Comparison and equality — =, not=, <, >, <=, >=" :module :comparison :tags [:module]})
  (swap! *doc-registry* assoc (quote module:effects) {:doc "Effect system — effects as data, separating WHAT from HOW" :module :effects :tags [:module]})
  (swap! *doc-registry* assoc (quote module:docs) {:doc "Structured documentation — doc, find-doc, print-doc" :module :docs :tags [:module]})
  (swap! *doc-registry* assoc (quote module:specs) {:doc "Gradual specs — def-spec, valid?, explain, instrument" :module :specs :tags [:module]})
  (swap! *doc-registry* assoc (quote module:control) {:doc "Control flow macros — when, cond, if-let, doseq, dotimes" :module :control :tags [:module]})
  (swap! *doc-registry* assoc (quote module:threading) {:doc "Threading macros — ->, ->>, as->, some->" :module :threading :tags [:module]})
  (swap! *doc-registry* assoc (quote module:conversion) {:doc "Type conversion — vec, set, hash-map, hash-set, int, double" :module :conversion :tags [:module]})
  (swap! *doc-registry* assoc (quote module:io) {:doc "I/O — println, prn" :module :io :tags [:module]})
  (swap! *doc-registry* assoc (quote module:testing) {:doc "Test framework — register-test, assert-true, assert-throws, run-all-tests" :module :testing :tags [:module]})

  ;; ── Type predicates ──
  (swap! *doc-registry* assoc (quote nil?) {:doc "True if x is nil" :args-list [:x] :tags [:predicate :pure] :module :predicates})
  (swap! *doc-registry* assoc (quote some?) {:doc "True if x is not nil" :args-list [:x] :tags [:predicate :pure] :module :predicates})
  (swap! *doc-registry* assoc (quote true?) {:doc "True if x is exactly true" :args-list [:x] :tags [:predicate :pure] :module :predicates})
  (swap! *doc-registry* assoc (quote false?) {:doc "True if x is exactly false" :args-list [:x] :tags [:predicate :pure] :module :predicates})
  (swap! *doc-registry* assoc (quote boolean?) {:doc "True if x is true or false" :args-list [:x] :tags [:predicate :pure] :module :predicates})
  (swap! *doc-registry* assoc (quote number?) {:doc "True if x is a number (int or double)" :args-list [:x] :tags [:predicate :pure] :module :predicates})
  (swap! *doc-registry* assoc (quote integer?) {:doc "True if x is an integer" :args-list [:x] :tags [:predicate :pure] :module :predicates})
  (swap! *doc-registry* assoc (quote float?) {:doc "True if x is a double" :args-list [:x] :tags [:predicate :pure] :module :predicates})
  (swap! *doc-registry* assoc (quote string?) {:doc "True if x is a string" :args-list [:x] :tags [:predicate :pure] :module :predicates})
  (swap! *doc-registry* assoc (quote keyword?) {:doc "True if x is a keyword" :args-list [:x] :tags [:predicate :pure] :module :predicates})
  (swap! *doc-registry* assoc (quote symbol?) {:doc "True if x is a symbol (not a keyword)" :args-list [:x] :tags [:predicate :pure] :module :predicates})
  (swap! *doc-registry* assoc (quote vector?) {:doc "True if x is a vector" :args-list [:x] :tags [:predicate :pure] :module :predicates})
  (swap! *doc-registry* assoc (quote map?) {:doc "True if x is a hash-map" :args-list [:x] :tags [:predicate :pure] :module :predicates})
  (swap! *doc-registry* assoc (quote set?) {:doc "True if x is a hash-set" :args-list [:x] :tags [:predicate :pure] :module :predicates})
  (swap! *doc-registry* assoc (quote list?) {:doc "True if x is a cons list or nil" :args-list [:x] :tags [:predicate :pure] :module :predicates})
  (swap! *doc-registry* assoc (quote coll?) {:doc "True if x is any collection (vector, map, set, list)" :args-list [:x] :tags [:predicate :pure] :module :predicates})
  (swap! *doc-registry* assoc (quote sequential?) {:doc "True if x is ordered (vector or list)" :args-list [:x] :tags [:predicate :pure] :module :predicates})
  (swap! *doc-registry* assoc (quote associative?) {:doc "True if x supports key-value lookup (map or vector)" :args-list [:x] :tags [:predicate :pure] :module :predicates})
  (swap! *doc-registry* assoc (quote fn?) {:doc "True if x is callable (function, closure, or multi-fn)" :args-list [:x] :tags [:predicate :pure] :module :predicates})
  (swap! *doc-registry* assoc (quote atom?) {:doc "True if x is an atom (mutable reference)" :args-list [:x] :tags [:predicate :pure] :module :predicates})

  ;; ── Collection operations ──
  (swap! *doc-registry* assoc (quote count) {:doc "Return element count. Works on vectors, maps, sets, strings, lists. Nil returns 0" :args-list [:coll] :tags [:collection :pure] :module :collections})
  (swap! *doc-registry* assoc (quote empty?) {:doc "True if coll has no elements. Nil is empty" :args-list [:coll] :tags [:collection :predicate :pure] :module :collections})
  (swap! *doc-registry* assoc (quote conj) {:doc "Add items to collection. Vectors append, maps take [k v] pairs, sets add, lists prepend" :args-list [:coll :&items] :tags [:collection :pure] :module :collections})
  (swap! *doc-registry* assoc (quote first) {:doc "Return first element, or nil if empty" :args-list [:coll] :tags [:collection :pure] :module :collections})
  (swap! *doc-registry* assoc (quote rest) {:doc "Return all elements after first. Empty coll returns empty" :args-list [:coll] :tags [:collection :pure] :module :collections})
  (swap! *doc-registry* assoc (quote next) {:doc "Like rest but returns nil instead of empty" :args-list [:coll] :tags [:collection :pure] :module :collections})
  (swap! *doc-registry* assoc (quote last) {:doc "Return last element" :args-list [:coll] :tags [:collection :pure] :module :collections})
  (swap! *doc-registry* assoc (quote nth) {:doc "Return element at index. Throws on out-of-bounds" :args-list [:coll :idx] :tags [:collection :pure] :module :collections})
  (swap! *doc-registry* assoc (quote get) {:doc "Lookup key in map/vector/set. Returns default (nil) if missing" :args-list [:coll :key :&default] :tags [:collection :pure] :module :collections})
  (swap! *doc-registry* assoc (quote assoc) {:doc "Associate key-value pairs. Works on maps (any keys) and vectors (integer indices)" :args-list [:coll :&kvs] :tags [:collection :pure] :module :collections})
  (swap! *doc-registry* assoc (quote dissoc) {:doc "Remove keys from map" :args-list [:map :&keys] :tags [:collection :pure] :module :collections})
  (swap! *doc-registry* assoc (quote merge) {:doc "Merge maps left to right. Later values win" :args-list [:&maps] :tags [:collection :pure] :module :collections})
  (swap! *doc-registry* assoc (quote keys) {:doc "Return vector of map keys" :args-list [:map] :tags [:collection :pure] :module :collections})
  (swap! *doc-registry* assoc (quote vals) {:doc "Return vector of map values" :args-list [:map] :tags [:collection :pure] :module :collections})
  (swap! *doc-registry* assoc (quote contains?) {:doc "True if key exists. Maps check keys, sets check membership, vectors check index bounds" :args-list [:coll :key] :tags [:collection :predicate :pure] :module :collections})
  (swap! *doc-registry* assoc (quote disj) {:doc "Remove items from set" :args-list [:set :&items] :tags [:collection :pure] :module :collections})
  (swap! *doc-registry* assoc (quote select-keys) {:doc "Return map with only the specified keys" :args-list [:map :keys-vec] :tags [:collection :pure] :module :collections})
  (swap! *doc-registry* assoc (quote find) {:doc "Return [key value] entry from map, or nil if key absent" :args-list [:map :key] :tags [:collection :pure] :module :collections})
  (swap! *doc-registry* assoc (quote merge-with) {:doc "Merge maps, resolving conflicts with (f old new)" :args-list [:f :&maps] :tags [:collection :pure] :module :collections})
  (swap! *doc-registry* assoc (quote into) {:doc "Pour source elements into target collection" :args-list [:target :source] :tags [:collection :pure] :module :collections})
  (swap! *doc-registry* assoc (quote concat) {:doc "Concatenate sequences into a vector" :args-list [:&seqs] :tags [:collection :pure] :module :collections})
  (swap! *doc-registry* assoc (quote reverse) {:doc "Reverse a sequence" :args-list [:coll] :tags [:collection :pure] :module :collections})

  ;; ── Conversion ──
  (swap! *doc-registry* assoc (quote vec) {:doc "Convert to vector" :args-list [:x] :tags [:conversion :pure] :module :conversion})
  (swap! *doc-registry* assoc (quote set) {:doc "Convert to hash-set" :args-list [:x] :tags [:conversion :pure] :module :conversion})
  (swap! *doc-registry* assoc (quote hash-map) {:doc "Create hash-map from key-value pairs" :args-list [:&kvs] :tags [:conversion :pure] :module :conversion})
  (swap! *doc-registry* assoc (quote hash-set) {:doc "Create hash-set from items" :args-list [:&items] :tags [:conversion :pure] :module :conversion})
  (swap! *doc-registry* assoc (quote vector) {:doc "Create vector from items" :args-list [:&items] :tags [:conversion :pure] :module :conversion})
  (swap! *doc-registry* assoc (quote int) {:doc "Convert to integer (from double or string)" :args-list [:x] :tags [:conversion :pure] :module :conversion})
  (swap! *doc-registry* assoc (quote double) {:doc "Convert to double (from int or string)" :args-list [:x] :tags [:conversion :pure] :module :conversion})

  ;; ── String operations ──
  (swap! *doc-registry* assoc (quote str) {:doc "Concatenate args as strings. Nil becomes empty string" :args-list [:&args] :tags [:string :pure] :module :strings})
  (swap! *doc-registry* assoc (quote pr-str) {:doc "Print-representation: concatenate args with spaces, strings quoted" :args-list [:&args] :tags [:string :pure] :module :strings})
  (swap! *doc-registry* assoc (quote subs) {:doc "Substring: (subs s start) or (subs s start end)" :args-list [:s :start :&end] :tags [:string :pure] :module :strings})
  (swap! *doc-registry* assoc (quote name) {:doc "Return name string of keyword, symbol, or string" :args-list [:x] :tags [:string :pure] :module :strings})
  (swap! *doc-registry* assoc (quote namespace) {:doc "Return namespace of keyword, or nil" :args-list [:x] :tags [:string :pure] :module :strings})
  (swap! *doc-registry* assoc (quote keyword) {:doc "Convert string or symbol to keyword" :args-list [:x] :tags [:string :conversion :pure] :module :strings})
  (swap! *doc-registry* assoc (quote symbol) {:doc "Convert string to symbol" :args-list [:x] :tags [:string :conversion :pure] :module :strings})
  (swap! *doc-registry* assoc (quote string-contains?) {:doc "True if string s contains substring sub" :args-list [:s :sub] :tags [:string :predicate :pure] :module :strings})

  ;; ── Atoms ──
  (swap! *doc-registry* assoc (quote atom) {:doc "Create a mutable atom holding initial value" :args-list [:val] :tags [:atom :stateful] :module :atoms})
  (swap! *doc-registry* assoc (quote deref) {:doc "Read current value of atom. Also available as @atom" :args-list [:atom] :tags [:atom :pure] :module :atoms})
  (swap! *doc-registry* assoc (quote reset!) {:doc "Set atom to new value, return new value" :args-list [:atom :val] :tags [:atom :stateful] :module :atoms})
  (swap! *doc-registry* assoc (quote swap!) {:doc "Apply f to current atom value (+ extra args), set result. (swap! a f) or (swap! a f x y)" :args-list [:atom :f :&args] :tags [:atom :stateful] :module :atoms})
  (swap! *doc-registry* assoc (quote compare-and-set!) {:doc "Set atom to new if current equals old. Returns true/false" :args-list [:atom :old :new] :tags [:atom :stateful] :module :atoms})
  (swap! *doc-registry* assoc (quote add-watch) {:doc "Add watcher fn called on atom change: (add-watch a :key (fn [k a old new] ...))" :args-list [:atom :key :f] :tags [:atom :stateful] :module :atoms})
  (swap! *doc-registry* assoc (quote remove-watch) {:doc "Remove watcher by key" :args-list [:atom :key] :tags [:atom :stateful] :module :atoms})

  ;; ── Comparison & equality ──
  (swap! *doc-registry* assoc (quote =) {:doc "Deep equality. Works on all types including collections" :args-list [:&args] :tags [:comparison :pure] :module :comparison})
  (swap! *doc-registry* assoc (quote not=) {:doc "Not equal" :args-list [:a :b] :tags [:comparison :pure] :module :comparison})
  (swap! *doc-registry* assoc (quote >) {:doc "Greater than" :args-list [:a :b] :tags [:comparison :pure] :module :comparison})
  (swap! *doc-registry* assoc (quote >=) {:doc "Greater than or equal" :args-list [:a :b] :tags [:comparison :pure] :module :comparison})
  (swap! *doc-registry* assoc (quote <) {:doc "Less than" :args-list [:a :b] :tags [:comparison :pure] :module :comparison})
  (swap! *doc-registry* assoc (quote <=) {:doc "Less than or equal" :args-list [:a :b] :tags [:comparison :pure] :module :comparison})
  (swap! *doc-registry* assoc (quote max) {:doc "Return largest of args" :args-list [:&args] :tags [:comparison :pure] :module :comparison})
  (swap! *doc-registry* assoc (quote min) {:doc "Return smallest of args" :args-list [:&args] :tags [:comparison :pure] :module :comparison})

  ;; ── Math ──
  (swap! *doc-registry* assoc (quote inc) {:doc "Increment by 1" :args-list [:n] :tags [:math :pure] :module :math})
  (swap! *doc-registry* assoc (quote dec) {:doc "Decrement by 1" :args-list [:n] :tags [:math :pure] :module :math})
  (swap! *doc-registry* assoc (quote abs) {:doc "Absolute value" :args-list [:n] :tags [:math :pure] :module :math})
  (swap! *doc-registry* assoc (quote pos?) {:doc "True if n > 0" :args-list [:n] :tags [:math :predicate :pure] :module :math})
  (swap! *doc-registry* assoc (quote neg?) {:doc "True if n < 0" :args-list [:n] :tags [:math :predicate :pure] :module :math})
  (swap! *doc-registry* assoc (quote zero?) {:doc "True if n = 0" :args-list [:n] :tags [:math :predicate :pure] :module :math})
  (swap! *doc-registry* assoc (quote even?) {:doc "True if integer is even" :args-list [:n] :tags [:math :predicate :pure] :module :math})
  (swap! *doc-registry* assoc (quote odd?) {:doc "True if integer is odd" :args-list [:n] :tags [:math :predicate :pure] :module :math})

  ;; ── Logic ──
  (swap! *doc-registry* assoc (quote not) {:doc "Logical negation. nil and false are falsy, everything else truthy" :args-list [:x] :tags [:logic :pure] :module :comparison})
  (swap! *doc-registry* assoc (quote identical?) {:doc "True if a and b are the same object (reference equality)" :args-list [:a :b] :tags [:logic :pure] :module :comparison})

  ;; ── Identity ──
  (swap! *doc-registry* assoc (quote identity) {:doc "Return x unchanged" :args-list [:x] :tags [:functional :pure] :module :functional})
  (swap! *doc-registry* assoc (quote apply) {:doc "Call f with args, spreading the last arg: (apply f [1 2 3]) or (apply f 0 [1 2])" :args-list [:f :&args] :tags [:functional :pure] :module :functional})

  ;; ── Seq operations (Dart-level) ──
  (swap! *doc-registry* assoc (quote range) {:doc "Generate integer vector. (range n), (range start end), or (range start end step)" :args-list [:&args] :tags [:sequence :pure] :module :sequences})
  (swap! *doc-registry* assoc (quote repeat) {:doc "Create vector of n copies of val" :args-list [:n :val] :tags [:sequence :pure] :module :sequences})
  (swap! *doc-registry* assoc (quote repeatedly) {:doc "Call f n times, collect results in vector" :args-list [:n :f] :tags [:sequence :stateful] :module :sequences})

  ;; ── I/O ──
  (swap! *doc-registry* assoc (quote println) {:doc "Print args separated by spaces, followed by newline" :args-list [:&args] :tags [:io :side-effect] :module :io})
  (swap! *doc-registry* assoc (quote prn) {:doc "Print args in readable form (strings quoted), followed by newline" :args-list [:&args] :tags [:io :side-effect] :module :io})

  ;; do-effects is now a Donjure macro (documented in _effects section)

  ;; ── Meta / eval ──
  (swap! *doc-registry* assoc (quote resolve) {:doc "Look up a global binding by symbol or keyword name" :args-list [:sym] :tags [:meta :pure] :module :docs})
  (swap! *doc-registry* assoc (quote fn-args) {:doc "Return vector of arg keywords for a function" :args-list [:f] :tags [:meta :pure] :module :docs})
  (swap! *doc-registry* assoc (quote eval) {:doc "Evaluate a Donjure expression at runtime" :args-list [:expr] :tags [:meta :stateful] :module :docs})
  (swap! *doc-registry* assoc (quote throw) {:doc "Throw an error. Value is preserved through catch" :args-list [:val] :tags [:error :control] :module :control})
  (swap! *doc-registry* assoc (quote redef!) {:doc "Rebind a global symbol to a new value (used by instrument)" :args-list [:sym :val] :tags [:meta :stateful] :module :docs})

  ;; ── AST analysis ──
  (swap! *doc-registry* assoc (quote extract-calls) {:doc "Walk AST, return vector of called function keywords (excluding special forms)" :args-list [:expr] :tags [:meta :pure] :module :docs})
  (swap! *doc-registry* assoc (quote extract-reads) {:doc "Walk AST, return vector of deref'd atom name keywords" :args-list [:expr] :tags [:meta :pure] :module :docs})
  (swap! *doc-registry* assoc (quote extract-effects) {:doc "Walk AST, return vector of effect type keywords" :args-list [:expr] :tags [:meta :pure] :module :docs})
  (swap! *doc-registry* assoc (quote syms-to-keywords) {:doc "Convert vector of symbols to keywords" :args-list [:v] :tags [:meta :pure] :module :docs})

  ;; ── defn macro ──
  (swap! *doc-registry* assoc (quote defn) {:doc "Define a named function with optional metadata: (defn name {:doc ...} [args] body)" :args-list [:name :&body] :tags [:special :definition] :module :control})

  ;; ── Special forms (not functions, but documentable) ──
  (swap! *doc-registry* assoc (quote if) {:doc "Conditional: (if test then else). Nil and false are falsy" :args-list [:test :then :else] :tags [:special :control] :module :control})
  (swap! *doc-registry* assoc (quote do) {:doc "Evaluate forms in sequence, return last" :args-list [:&body] :tags [:special :control] :module :control})
  (swap! *doc-registry* assoc (quote let) {:doc "Local bindings: (let [x 1 y 2] body)" :args-list [:bindings :&body] :tags [:special :binding] :module :control})
  (swap! *doc-registry* assoc (quote loop) {:doc "Loop with recur: (loop [i 0] (when (< i 10) (recur (inc i))))" :args-list [:bindings :&body] :tags [:special :iteration] :module :control})
  (swap! *doc-registry* assoc (quote recur) {:doc "Jump back to enclosing loop/fn with new bindings" :args-list [:&args] :tags [:special :iteration] :module :control})
  (swap! *doc-registry* assoc (quote fn) {:doc "Create anonymous function: (fn [x y] body) or multi-arity (fn ([x] x) ([x y] (+ x y)))" :args-list [:args :&body] :tags [:special :definition] :module :control})
  (swap! *doc-registry* assoc (quote def) {:doc "Define or rebind a global variable" :args-list [:name :val] :tags [:special :definition] :module :control})
  (swap! *doc-registry* assoc (quote quote) {:doc "Return form unevaluated: (quote x) or 'x" :args-list [:form] :tags [:special :meta] :module :control})
  (swap! *doc-registry* assoc (quote try) {:doc "Error handling: (try body (catch e handler)). Catches host exceptions" :args-list [:&body] :tags [:special :error] :module :control})

  ;; ── Internal atoms/globals ──
  (swap! *doc-registry* assoc (quote *doc-registry*) {:doc "Atom holding the global documentation registry (map of symbol → metadata)" :tags [:internal :stateful] :module :docs})
  (swap! *doc-registry* assoc (quote *spec-registry*) {:doc "Atom holding the spec registry (map of spec-key → predicate)" :tags [:internal :stateful] :module :specs})
  (swap! *doc-registry* assoc (quote *original-fns*) {:doc "Atom holding original functions before instrument wrapped them" :tags [:internal :stateful] :module :specs})
  (swap! *doc-registry* assoc (quote *gensym-counter*) {:doc "Internal counter for generating unique symbol names" :tags [:internal :stateful] :module :docs})
  (swap! *doc-registry* assoc (quote *special-forms*) {:doc "Set of special form symbols excluded from :calls extraction" :tags [:internal :pure] :module :docs})

  ;; ── Low-level / meta primitives ──
  (swap! *doc-registry* assoc (quote gensym) {:doc "Generate a unique symbol, optionally with prefix: (gensym) or (gensym \"tmp\")" :args-list [:&prefix] :tags [:meta :stateful] :module :docs})
  (swap! *doc-registry* assoc (quote dump) {:doc "Return a list of all global symbol names (for introspection)" :args-list [] :tags [:meta :pure] :module :docs})
  (swap! *doc-registry* assoc (quote make-symbol) {:doc "Create a non-interned symbol from a string" :args-list [:name] :tags [:meta :pure] :module :docs})
  (swap! *doc-registry* assoc (quote intern) {:doc "Create or retrieve an interned symbol from a string" :args-list [:name] :tags [:meta :pure] :module :docs})
  (swap! *doc-registry* assoc (quote symbol-name) {:doc "Return the name string of a symbol" :args-list [:sym] :tags [:meta :pure] :module :docs})

  ;; ── Collection access ──
  (swap! *doc-registry* assoc (quote peek) {:doc "Returns the first element of a list or last element of a vector without removing it. Returns nil for nil." :args-list [:coll] :tags [:collection :pure] :module :collections})
  (swap! *doc-registry* assoc (quote pop) {:doc "Returns the vector without its last element. Throws on non-vector." :args-list [:coll] :tags [:collection :pure] :module :collections})

  ;; ── Transients ──
  (swap! *doc-registry* assoc (quote transient) {:doc "Create a transient (mutable) version of a persistent vector or hash-map for batch mutations" :args-list [:coll] :tags [:collection :transient] :module :collections})
  (swap! *doc-registry* assoc (quote persistent!) {:doc "Convert a transient collection back to a persistent (immutable) one. The transient should not be used after this." :args-list [:tcoll] :tags [:collection :transient] :module :collections})
  (swap! *doc-registry* assoc (quote conj!) {:doc "Add a value to a transient collection. Returns the modified transient." :args-list [:tcoll :val] :tags [:collection :transient :mutating] :module :collections})
  (swap! *doc-registry* assoc (quote assoc!) {:doc "Associate key-value pairs in a transient collection. Returns the modified transient." :args-list [:tcoll :key :val :&kvs] :tags [:collection :transient :mutating] :module :collections})
  (swap! *doc-registry* assoc (quote dissoc!) {:doc "Remove a key from a transient hash-map. Returns the modified transient." :args-list [:tcoll :key] :tags [:collection :transient :mutating] :module :collections})

  ;; ── Nukata math ops (inherited) ──
  (swap! *doc-registry* assoc (quote +) {:doc "Add numbers" :args-list [:&args] :tags [:math :pure] :module :math})
  (swap! *doc-registry* assoc (quote -) {:doc "Subtract numbers" :args-list [:&args] :tags [:math :pure] :module :math})
  (swap! *doc-registry* assoc (quote *) {:doc "Multiply numbers" :args-list [:&args] :tags [:math :pure] :module :math})
  (swap! *doc-registry* assoc (quote /) {:doc "Divide numbers" :args-list [:&args] :tags [:math :pure] :module :math})
  (swap! *doc-registry* assoc (quote %) {:doc "Modulo / remainder" :args-list [:a :b] :tags [:math :pure] :module :math})
)
''';
