# Donjure Graphics: From Impeller to 3D Scene Graphs

## Overview

Donjure has a complete graphics stack — from raw GPU shaders up to
high-level 2D/3D scene graphs. Every layer is built on Donjure's
persistent data primitives: scenes are immutable values, rendering
changes are structural deltas, and the entire visual history is
time-travelable through Git.

## The Stack

```
Layer 6:  donjure/scene3d    Meshes, cameras, lighting, instancing
Layer 5:  donjure/scene2d    Sprites, physics, particles, tilemaps
Layer 4:  donjure/viz        Charts, graphs, data visualization
Layer 3:  donjure/anim       Declarative animations as data
Layer 2:  donjure/render     Layout + paint directly on Impeller
Layer 1:  defshader          s-expr → GLSL fragment shaders
Layer 1:  defcompute         s-expr → Metal/Vulkan compute shaders
Layer 0:  donjure/gpu        Direct Metal/Vulkan API (bypasses Impeller)

Each layer uses the ones below it.
All layers operate on persistent data.
All layers are time-travelable.
All layers fed by the unified write pipeline (see Donjure-Fabric.md).
```

---

## Layer 0: defshader — S-Expression → GLSL Compiler

Fragment shaders are pure functions: `(position, uniforms) → color`.
Donjure compiles s-expressions to GLSL at build time. The LLM writes
shader logic without knowing GLSL syntax.

### Shader Language

```clojure
(defshader ripple
  {:uniforms [time :float
              center :vec2
              resolution :vec2
              color :vec4]}
  (let [uv (/ (frag-coord) resolution)
        d  (distance uv center)
        wave (sin (- (* d 40.0) (* time 6.0)))
        intensity (* wave (/ 1.0 (+ 1.0 (* d 20.0))))]
    (+ color (vec4 intensity intensity intensity 0.0))))
```

Compiles to:
```glsl
#include <flutter/runtime_effect.glsl>
uniform float time;
uniform vec2 center;
uniform vec2 resolution;
uniform vec4 color;
out vec4 fragColor;
void main() {
  vec2 uv = FlutterFragCoord().xy / resolution;
  float d = distance(uv, center);
  float wave = sin(d * 40.0 - time * 6.0);
  float intensity = wave * (1.0 / (1.0 + d * 20.0));
  fragColor = color + vec4(intensity, intensity, intensity, 0.0);
}
```

### Compilation Table

```
Donjure                       GLSL
═══════                       ════
(+ a b)                       (a + b)
(* a b c)                     (a * b * c)
(let [x expr] body)           float x = expr; body
(if c t e)                    c ? t : e
(vec2 x y)                    vec2(x, y)
(vec4 r g b a)                vec4(r, g, b, a)
(.xy v)                       v.xy
(.r v)                        v.r
(sin x)                       sin(x)
(distance a b)                distance(a, b)
(mix a b t)                   mix(a, b, t)
(smoothstep e0 e1 x)          smoothstep(e0, e1, x)
(texture sampler uv)          texture(sampler, uv)
(frag-coord)                  FlutterFragCoord().xy
(defn name [args] body)       float/vec name(args) { return body; }
```

### Shader Composition

Shader effects compose via `comp`. The compiler fuses them into
a single shader pass — no intermediate render targets.

```clojure
(def blur (shader/gaussian-blur 3.0))
(def vignette (shader/vignette 0.8 0.2))
(def color-grade (shader/lut "cinematic.png"))

(defshader post-process
  {:uniforms [resolution :vec2 texture :sampler2D]}
  (comp blur vignette color-grade))
;; → ONE GLSL shader. Three effects fused. Zero intermediate textures.
```

### Reactive Uniforms

Uniforms are controlled by Donjure atoms. The shader reacts to state
changes automatically:

```clojure
(def shader-state (atom {:time 0.0
                         :center [0.5 0.5]
                         :color [0.2 0.1 0.8 1.0]}))

(ui/shader-canvas :shader "ripple"
                  :uniforms @shader-state
                  :on-tap #(swap! shader-state assoc :center %))
;; Tap anywhere → ripple emanates from tap point
```

### Shader Library (built-in)

```clojure
;; Provided out of the box — composable building blocks
(shader/gaussian-blur radius)
(shader/box-blur radius)
(shader/vignette inner outer)
(shader/chromatic-aberration offset)
(shader/noise :simplex scale)
(shader/noise :voronoi scale)
(shader/gradient :linear start end colors)
(shader/gradient :radial center radius colors)
(shader/sdf-circle center radius)
(shader/sdf-rect center size corner-radius)
(shader/sdf-union a b)
(shader/sdf-subtract a b)
(shader/sdf-intersect a b)
(shader/glow intensity falloff)
(shader/color-matrix matrix)
(shader/lut texture)
(shader/displacement texture scale)
(shader/pixelate size)
(shader/wave frequency amplitude speed)
```

---

## Layer 0: defcompute — S-Expression → GPU Compute

Bulk numerical operations on GPU. Same s-expression compiler as
defshader, different targets: Metal (macOS/iOS), Vulkan (Android),
WebGPU (web).

### What GPU Can and Cannot Do

```
CAN:  f(numbers) → numbers, applied to 10,000+ elements in parallel
      Particle physics, image transforms, audio DSP, vector math,
      collision detection, spatial hashing, fluid simulation

CANNOT: eval, dynamic dispatch, recursion, string ops, persistent
        data traversal, anything needing variable types or heap
```

### defcompute

```clojure
;; Pure function on typed buffers → compiled to GPU compute
(defcompute physics-step
  [positions :buffer<vec2>
   velocities :buffer<vec2>
   dt :float
   gravity :vec2]
  (fn [i :uint]
    (let [vel (+ (nth velocities i) (* gravity dt))
          pos (+ (nth positions i) (* vel dt))]
      (set! (nth positions i) pos)
      (set! (nth velocities i) vel))))

;; Auto-dispatch by size
;; < 1000 elements → CPU (GPU dispatch overhead not worth it)
;; > 1000 elements → GPU
```

### Compilation Targets

```
Donjure s-expr → GLSL fragment  (defshader, Flutter FragmentProgram)
Donjure s-expr → MSL compute    (defcompute, Metal via FFI, macOS/iOS)
Donjure s-expr → Vulkan compute (defcompute, Vulkan via FFI, Android)
Donjure s-expr → WGSL compute   (defcompute, WebGPU, web, future)
```

The compiler is shared between defshader and defcompute (~500 lines
Dart). Same AST walk, different code emission backend.

### Use Cases

```clojure
;; Particle system — 100k particles at 120fps
(defcompute particle-update
  [pos :buffer<vec2> vel :buffer<vec2> life :buffer<float> dt :float]
  (fn [i :uint]
    (let [l (- (nth life i) dt)]
      (if (> l 0.0)
        (do (set! (nth pos i) (+ (nth pos i) (* (nth vel i) dt)))
            (set! (nth life i) l))
        (do (set! (nth pos i) (rand-vec2))    ;; respawn
            (set! (nth vel i) (rand-vec2))
            (set! (nth life i) 1.0))))))

;; Batch cosine similarity — ML embedding search
(defcompute batch-cosine-sim
  [query :buffer<float32>[384]
   corpus :buffer<float32>[n 384]
   scores :buffer<float32>[n]]
  (fn [i :uint]
    (set! (nth scores i) (dot (nth-row corpus i) query))))

;; Image processing — per-pixel transform
(defcompute brightness
  [pixels :buffer<vec4> factor :float]
  (fn [i :uint]
    (let [p (nth pixels i)]
      (set! (nth pixels i)
            (vec4 (* (.rgb p) factor) (.a p))))))

;; Audio synthesis — generate waveform buffer
(defcompute sine-wave
  [output :buffer<float> freq :float sample-rate :float]
  (fn [i :uint]
    (set! (nth output i)
          (sin (* 2.0 3.14159 freq (/ (float i) sample-rate))))))
```

---

## Layer 1: donjure/render — Direct Impeller Rendering

Replaces Flutter's Widget/Element/RenderObject tree. Donjure layouts
and paints directly to Impeller's Scene API.

### Why Skip Flutter's Widget Layer

```
Flutter: swap! → setState → rebuild widget tree → diff → elements
         → render objects → layout → paint → Impeller
         O(subtree-size) per change

Donjure: swap! → watch fires → re-layout exactly what changed
         → paint → Impeller
         O(1) per change, regardless of UI size
```

Flutter's three trees exist for mutable state management. Donjure
has immutable data + watches. We KNOW what changed.

### Architecture

```
donjure/render (pure Dart, no Flutter widget layer)
├── layout.dart      — constraint-based layout engine
│                      Pure function: data + constraints → positioned boxes
├── paint.dart       — emits Impeller draw commands
│                      Uses defshader for custom effects
├── input.dart       — gesture recognition + hit testing
├── text.dart        — text layout (wraps dart:ui Paragraph)
└── compose.dart     — layer management for scrolling, clipping
```

### API

```clojure
(ns my.app
  (:require [donjure.render :as r]))

;; Layout is a pure function: data → positioned boxes
(defn user-card [user]
  (r/vbox {:padding 16 :gap 8}
    (r/text (:name user) {:size 18 :weight :bold})
    (r/text (str (:age user) " years") {:size 14 :color :gray})
    (r/hbox {:gap 12}
      (r/button "Edit" {:on-tap #(edit-user (:id user))})
      (r/button "Delete" {:on-tap #(delete-user (:id user))}))))

;; Virtual list — only renders visible items
(defn user-list [users viewport]
  (r/scroll-view {:direction :vertical}
    (r/virtual-list
      :items users
      :item-height 80
      :viewport viewport
      :render-fn user-card)))
```

### Compatibility Path

```
Phase 9 (today):   (ui/text "Hello")  → Flutter Text widget → Impeller
Phase 29 (future): (r/text "Hello")   → Donjure paint cmd → Impeller direct

Same s-expression API. Different backend. 2-10x faster for complex UIs.
```

### Composable UI: Transducers on UI Data

UI in Donjure is DATA (maps), not objects. This means transducers
transform UI the same way they transform any other data.

```clojure
;; A UI element is just a map
(heading "Hello")
;; → {:tag :text :content "Hello" :size 28 :bold true :font :display}

;; A theme is a transducer on UI maps
(def dark-mode
  (map (fn [node]
    (cond-> node
      (:bg node)    (update :bg invert-color)
      (:color node) (update :color invert-color)))))

(def large-text
  (map (fn [node]
    (cond-> node
      (:size node) (update :size * 1.5)))))

(def phone-layout
  (map (fn [node]
    (cond-> node
      (= (:tag node) :row) (assoc :tag :column)))))

;; Compose with comp — like any transducer
(deflive ui-pipeline
  (comp
    (when* @dark-mode    dark-mode)
    (when* @large-text   large-text)
    (when* @phone?       phone-layout)
    screen-reader))

;; Apply to any UI tree
(defn user-screen [user]
  (ui/transform @ui-pipeline
    (ui/column :padding 16
      (heading (:name user))
      (body (:bio user)))))
```

No CSS. No stylesheet. No :role layer. No separate theming system.
Theming = transducer composition. Responsive = transducer composition.
Accessibility = transducer composition. Debug borders = transducer.
All composable with `comp`. All live via `deflive`.

Semantic naming comes from functions, not from a role system:
`(heading "Hello")` — the function name IS the semantics,
the function body IS the visuals. One thing, not two.

### LLM Stream → Transducer → Live UI

The LLM streams s-expressions token by token. Because UI is data
and transducers process streams, the UI renders LIVE as the LLM
generates — not after.

```
LLM stream:   "(ui/column"
              "(ui/column (heading"
              "(ui/column (heading \"Hello\")"
              "(ui/column (heading \"Hello\") (body"
              ...

Each parseable chunk:
  → parse to partial UI data
  → flow through theme/responsive transducer pipeline
  → render what exists so far
  → next chunk arrives → structural diff (persistent data!)
  → re-render only what changed

User sees the UI APPEAR piece by piece.
Not "Loading..." then sudden pop. Gradual, live, streaming.
```

This requires no special streaming infrastructure. The same
transducer pipeline that handles theme changes handles LLM
streaming. It's all the same: data flowing through transforms.

---

## Layer 2: donjure/anim — Declarative Animations

Animations as data. The LLM describes motion, Donjure executes.

```clojure
;; Simple
(ui/animate :opacity
  {:from 0.0 :to 1.0 :duration 300 :easing :ease-out})

;; Sequenced with stagger
(ui/animate-seq
  [(ui/animate :opacity {:from 0 :to 1 :duration 200})
   (ui/animate :translate-y {:from 50 :to 0 :duration 300 :easing :spring})]
  :stagger 100)

;; Reactive — tied to atom
(def scroll-y (atom 0))
(ui/animate :scale
  {:value (ui/interpolate @scroll-y [0 500] [1.0 0.5])
   :duration 0})

;; Physics-based spring
(ui/spring :translate-x
  {:to @target-x :stiffness 200 :damping 20 :mass 1.0})

;; Keyframes
(ui/keyframes :color
  {0.0  (rgb 255 0 0)
   0.5  (rgb 0 255 0)
   1.0  (rgb 0 0 255)}
  :duration 2000
  :repeat :infinite)

;; Combined with defshader
(ui/shader-canvas
  :shader glow-shader
  :uniforms {:time     (ui/elapsed-seconds)
             :intensity (ui/spring-value @hover-state 0.0 1.0)})
```

---

## Layer 3: donjure/viz — Data Visualization

Charts and graphs as s-expressions. GPU-accelerated for large datasets.

```clojure
(ns my.app
  (:require [donjure.viz :as viz]))

;; Declarative charts
(viz/line-chart
  {:data   @time-series
   :x      :timestamp
   :y      :value
   :color  :category
   :title  "Revenue Over Time"})

(viz/scatter-plot
  {:data   @embeddings
   :x      #(nth % 0)
   :y      #(nth % 1)
   :color  :cluster
   :size   :importance
   :on-tap (fn [point] (ui/navigate :detail point))})

;; Large datasets — GPU-accelerated via defshader
(viz/heatmap
  {:data       @matrix-10000x10000
   :color-map  :viridis
   :gpu        true})

;; Network graph — physics layout via defcompute
(viz/force-graph
  {:nodes  @entities
   :edges  @relationships
   :layout :force-directed
   :on-tap (fn [node] ...)})

;; Dashboard — composable
(viz/dashboard
  {:layout [[line-chart scatter-plot]
            [heatmap   force-graph]]
   :sync-zoom true})
```

---

## Layer 4: donjure/scene2d — 2D Scene Graph

For games, simulations, creative coding, and Bret-Victor-style
interactive explorations. Built on donjure/render with defshader
for effects and defcompute for physics.

### Core Principle: The Scene is Persistent Data

The scene graph is an atom holding an immutable tree. `swap!` returns
a new scene. Old scenes persist for time-travel. Provenance tracks
which game event caused which state change.

### Scene Definition

```clojure
(ns my.game
  (:require [donjure.scene2d :as s2d]))

(def world (atom
  (s2d/scene {:width 800 :height 600}
    (s2d/layer :background
      (s2d/sprite :sky {:texture "sky.png" :fill true}))
    (s2d/layer :entities
      (s2d/group :player
        (s2d/sprite :body {:texture "hero.png" :x 100 :y 300})
        (s2d/collider :hitbox {:shape :rect :w 32 :h 48}))
      (s2d/group :enemies
        (for [i (range 10)]
          (s2d/sprite (keyword (str "enemy-" i))
            {:texture "enemy.png"
             :x (* i 80) :y 100
             :collider {:shape :circle :r 16}}))))
    (s2d/layer :ui
      (s2d/text :score {:text "Score: 0" :x 10 :y 10 :size 24})))))
```

### Transforms

```clojure
;; Transform node — returns NEW scene (persistent!)
(swap! world s2d/transform :player
  {:x 150 :y 280 :rotation 0.1})
;; Old world still exists. Structural sharing.
```

### Physics (GPU-accelerated)

```clojure
(s2d/add-physics world
  {:gravity [0 9.81]
   :collision-pairs [[:player :enemies] [:enemies :walls]]
   :on-collision (fn [a b contact]
                   (cond
                     (= (:tag a) :player) (effect :game/damage {:amount 1})
                     :else nil))})
;; Physics step uses defcompute for >1000 bodies
```

### Camera

```clojure
(s2d/camera world
  {:follow :player
   :zoom 2.0
   :bounds {:min [0 0] :max [3200 600]}
   :smoothing 0.1})
```

### Particles (GPU-rendered)

```clojure
(s2d/particles :explosion
  {:count 200
   :emitter {:shape :point :position [400 300]}
   :velocity {:min [-100 -200] :max [100 -50]}
   :lifetime [0.5 1.5]
   :color {:start [1 0.8 0 1] :end [1 0 0 0]}
   :shader :glow})
;; 200 particles rendered via defcompute + defshader
```

### Tilemaps

```clojure
(s2d/tilemap :level
  {:tileset "tiles.png"
   :tile-size 16
   :data [[1 1 1 1 1]
          [1 0 0 0 1]
          [1 0 0 0 1]
          [1 1 1 1 1]]
   :collision-layer [1]})
```

### Spatial Index

```clojure
;; Quadtree — persistent data structure
(s2d/query-region world {:x 100 :y 100 :w 200 :h 200})
;; → all entities in that rectangle, O(log n)

;; Nearest entity
(s2d/nearest world :enemies [player-x player-y])
```

### Game Loop

```clojure
(s2d/run-loop world
  {:update-hz 60
   :render-hz 120
   :update (fn [scene dt]
             (-> scene
                 (s2d/step-physics dt)
                 (s2d/update-ai dt)
                 (s2d/check-collisions)))
   :render (fn [scene interp]
             ;; Impeller direct rendering
             ;; Only changed nodes repainted (watches!)
             )})
```

### Bret Victor Mode

```clojure
;; Time-travel through game history
(s2d/replay world
  {:snapshots (git/log :path "atoms/world")
   :speed 2.0        ;; 2x fast forward
   :on-pause (fn [snapshot]
               ;; Change gravity, resume, see butterfly effect
               (swap! world assoc-in [:physics :gravity] [0 4.0]))})

;; Scrub slider: drag through entire game history
;; Every frame is a git snapshot
;; Change any parameter at any point → fork and see divergence
```

---

## Layer 5: donjure/scene3d — 3D Scene Graph

3D rendering via Impeller's Metal/Vulkan backend. For data
visualization, creative coding, architectural prototypes,
and educational simulations. Not for AAA games.

### Scene

```clojure
(ns my.viz
  (:require [donjure.scene3d :as s3d]))

(def scene (atom
  (s3d/scene
    (s3d/camera :main
      {:position [0 5 10] :look-at [0 0 0] :fov 60})
    (s3d/light :sun
      {:type :directional :direction [1 -1 -1] :color [1 1 0.9]})
    (s3d/mesh :floor
      {:geometry (s3d/plane 20 20)
       :material {:color [0.3 0.3 0.3]}}))))
```

### Instanced Rendering (100k+ points)

```clojure
;; Visualize embedding space — 100k points, GPU-instanced
(s3d/instanced-mesh :scatter
  {:geometry (s3d/sphere 0.05)
   :instances @embeddings-3d
   :color-fn :cluster})
;; One draw call for 100k spheres. defcompute positions them.
```

### Camera Controls

```clojure
(s3d/orbit-controls :main
  {:target [0 0 0]
   :min-distance 5
   :max-distance 50})
```

### Custom 3D Shaders

```clojure
;; Vertex shader for point cloud
(defshader point-cloud-vert
  {:uniforms [mvp :mat4 point-size :float]}
  :vertex
  (fn [position :vec3]
    {:gl-position (* mvp (vec4 position 1.0))
     :gl-point-size point-size}))

;; Fragment shader for soft particles
(defshader point-cloud-frag
  {:uniforms [color :vec4]}
  :fragment
  (fn []
    (let [d (distance (gl-point-coord) (vec2 0.5 0.5))]
      (if (> d 0.5) :discard
        (* color (- 1.0 (* d 2.0)))))))
```

### Primitives

```clojure
(s3d/plane width height)
(s3d/box width height depth)
(s3d/sphere radius :segments 32)
(s3d/cylinder radius height :segments 32)
(s3d/torus major-radius minor-radius)
(s3d/extrude path depth)
(s3d/lathe points :segments 32)
(s3d/mesh-from-data {:vertices [...] :indices [...] :normals [...]})
```

### Materials

```clojure
(s3d/material
  {:color [1 0 0]           ;; base color
   :metallic 0.5            ;; PBR metallic
   :roughness 0.3           ;; PBR roughness
   :emissive [0.1 0 0]      ;; self-illumination
   :shader custom-shader     ;; or use defshader
   :texture "texture.png"
   :normal-map "normals.png"})
```

### Use Cases

```
Embedding space visualization    100k points, colored by cluster
Network/knowledge graph 3D       Force-directed in 3D via defcompute
Architectural walkthrough        Camera fly-through of 3D model
Physics simulation               Rigid body, cloth, fluid (defcompute)
Creative coding                  Generative art, procedural geometry
Educational                      Solar system, molecular structures
```

---

## Audio Layer: donjure/audio

Sound synthesis via defcompute. Pure functions on sample buffers.

```clojure
(ns my.app
  (:require [donjure.audio :as audio]))

;; Oscillators — pure functions
(defn sine-osc [freq]
  (fn [t] (sin (* 2.0 PI freq t))))

(defn saw-osc [freq]
  (fn [t] (- (* 2.0 (mod (* freq t) 1.0)) 1.0)))

;; Synth — composition of oscillators + filter + envelope
(def my-synth
  (audio/synth
    {:osc1     (sine-osc 440)
     :osc2     (saw-osc 220)
     :mix      (fn [o1 o2] (* 0.5 (+ o1 o2)))
     :filter   (audio/low-pass 1000 0.7)
     :envelope (audio/adsr 0.01 0.1 0.7 0.3)}))

;; Play — defcompute generates samples on GPU
(audio/play my-synth :duration 2.0)

;; Reactive — parameters tied to UI atoms
(def cutoff (atom 1000))
(audio/play-reactive my-synth {:filter-cutoff @cutoff})
;; Slider → changes cutoff → sound changes in real-time
```

---

## Cross-Cutting: Everything is Persistent Data

The revolutionary part: every layer operates on persistent data.

```clojure
;; A game scene is an atom
(def world (atom (s2d/scene ...)))

;; Every frame is a new immutable value
;; Old frames exist via structural sharing
;; Git captures snapshots automatically

;; Time-travel works across ALL layers:
(git/checkout "5 minutes ago")
;; → Scene restored: sprites at old positions
;; → Shaders restored: old uniform values
;; → Audio restored: old synth parameters
;; → Animations restored: old keyframe positions
;; → Everything exactly as it was

;; Provenance works across ALL layers:
(provenance (:position (s2d/get-entity @world :player)))
;; → physics-step #1234 applied gravity
;; → which was called by game-loop #567
;; → which was triggered by user-input #890
;; → tap at [320, 480] at 18:30:05

;; Bret Victor mode: change constants, see effects
(git/branch "experiment/low-gravity")
(swap! world assoc-in [:physics :gravity] [0 2.0])
;; → game continues with half gravity
;; → compare branch vs main at any point
;; → merge if you like the result
```

---

## Implementation Phases (within main Donjure spec)

```
Phase 9:   defshader in donjure/flonj       s-expr → GLSL compiler
Phase 12:  defcompute                        s-expr → Metal/Vulkan compute
Phase 19:  donjure/anim                      declarative animations
Phase 20:  donjure/audio                     sound synthesis via GPU
Phase 21:  donjure/viz                       charts, graphs, dashboards
Phase 29:  donjure/render                    direct Impeller rendering
Phase 30:  donjure/scene2d                   2D scene graph + physics
Phase 31:  donjure/scene3d                   3D scene graph + instancing
```

The s-expression → GLSL/MSL compiler (Phase 9/12) is the foundation.
Everything above it uses defshader for visual effects and defcompute
for bulk numerical work.

---

## Performance Targets

```
Layer          Operation                Target        GPU/CPU
═════          ═════════                ══════        ═══════
gpu            Direct Metal/Vulkan      120fps        GPU (no Impeller)
gpu            100k particles compute   <1ms/frame    GPU direct
defshader      Fragment shader          60-120fps     GPU
defcompute     100k particles step      <2ms/frame    GPU
render         Layout + paint           <8ms/frame    CPU+GPU
anim           Spring physics           <0.1ms        CPU
viz            10M point heatmap        60fps         GPU (defshader)
scene2d        1000 sprites + physics   120fps        CPU+GPU
scene2d        100k particles           120fps        GPU (defcompute)
scene3d        100k instanced meshes    60fps         GPU
scene3d        Basic PBR lighting       60fps         GPU (defshader)
audio          44.1kHz synthesis        real-time     GPU (defcompute)
```
