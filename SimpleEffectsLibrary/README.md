# Simple Effects shader library

This folder contains the complete 104-effect collection, organized in the same
categories shown by Oceanode's New Node menu.

Copy the category folders and `SimpleEffectCommon.inc` into the application's
`bin/data/Effects/` directory while preserving the folder structure. The
`.inc` file is shared implementation and is not registered as a node.

User-connected secondary textures use normalized coordinates and stretch to the
primary `tSource` canvas. Effects that require these textures return `tSource`
unchanged while they are disconnected. Optical Flow instead uses automatic
input history and emits neutral motion until its previous frame is available.
Feedback uses automatic previous-output storage and seeds its first frame from
the current input.

## Color and tone

- `Exposure`, `BrightnessContrast`, `LevelsPro`, `LiftGammaGain`, `HSVAdjust`, `HSLAdjust`
- `Vibrance`, `TemperatureTint`, `Tint`, `Tritone`, `ChannelMixer`
- `SelectiveChannel`, `Posterize`, `Solarize`, `ClampRange`, `ColorWrap`

`HSLAdjust` changes saturation and lightness in HSL space, which produces a
different result from `HSVAdjust` around bright and dark colours. `ColorWrap`
cycles multiplied or offset RGB values back through zero instead of clipping.

## Keying, matte, and alpha

- `ChromaKey`, `DifferenceKey`, `InvertedLumaKey`, `LumaRangeKey`
- `LumaKey`, `Minimax`, `AlphaFromChannel`, `MatteChoker`, `MatteBlur`
- `WipeMask`, `PolarMap`
- `AlphaPremultiply`, `AlphaUnpremultiply`

`WipeMask` emits an opaque grayscale matte: `Progress` zero is black and one is
white, with circular, directional, and symmetric-linear modes. `PolarMap`
emits inward radial falloff in red, wrapped polar angle in green, zero in blue,
and one in alpha. Both use the input only to establish output dimensions.

## Compositing and multi-texture processing

- `Crossfade`, `BlendAdd`, `BlendMultiply`, `BlendScreen`, `BlendOverlay`
- `BlendSoftLight`, `BlendDifference`, `BlendExclusion`, `BlendMin`, `BlendMax`
- `MaskedBlend`, `SetMatte`, `SetColorKeepAlpha`, `InjectAlpha`, `LightWrap`
- `GradientMap`, `LUT2D`, `TextureRemap`

## Transform and distortion

- `Transform2D`, `TextureOffset`, `CropFeather`, `Mirror`, `TileOffset`, `Kaleidoscope`
- `DiagonalBend`, `Flip&Rotate`
- `Twirl`, `BulgePinch`, `WaveWarp`, `Ripple`, `LensDistortion`
- `CornerPin`, `ChromaticAberration`, `DisplacementMap`, `VectorWarp`

`TextureOffset` translates the complete source image and wraps anything that
leaves one edge back through the opposite edge. `OffsetX` and `OffsetY` are
normalized fractions of the texture dimensions: `0.5` moves by half the width
or height, while `1` and `-1` make a full wrap and therefore reproduce the
original image. Positive X moves the visible image right. Positive Y follows
increasing texture V and can appear vertically reversed by display flips. The
existing `TileOffset` can produce the same basic wrap with one tile, but also
adds repetition, mirrored tiles, and mixing; use `TextureOffset` when only a
two-axis wrapped translation is needed.

`DiagonalBend` defines its crease with normalized `TopX` and `BottomX`
positions, so the same setup scales to every input resolution. Its border mode
can return transparent pixels, clamp to the source edge, or wrap coordinates.

`Flip&Rotate` provides three boolean checkboxes: `FlipX`, `FlipY`, and
`Rotate90`, all off by default. Flips act on the source axes before a clockwise
quarter-turn. Rotation exchanges output width and height (1920x1080 becomes
1080x1920), preserving proportions and every RGBA texel without cropping or
interpolation. `Transform2D` already supports rotation inside a fixed canvas,
but its scales are positive; `Mirror` reflects one side across an axis rather
than reversing the complete image. Rebuild with the updated `simpleEffect.h`,
copy `Transform and distortion/Flip&Rotate.glsl` to the matching folder under
`bin/data/Effects/`, and restart. The node appears at
`Modules/Effects/Transform and distortion/Flip&Rotate`.

## Blur and detail

- `BoxBlur`, `GaussianBlur`, `DirectionalBlur`, `RadialBlur`, `ZoomBlur`
- `Sharpen`, `UnsharpMask`, `HighPass`, `SobelEdge`, `Emboss`, `Outline`

## Stylize

- `Pixelate`, `PixelStretch`, `Halftone`, `Dither`, `Grain`, `Scanlines`, `RGBSplit`
- `BadTVGlitch`, `QuantizeColor`, `DuotonePosterize`, `Vignette`
- `DropShadow`, `InnerShadow`, `GlowExtract`, `FilmLook`

`PixelStretch` repeats a single row or column from `Position` toward the edge
selected by `Direction`. Position is normalized, so the effect behaves the
same at every input resolution. Directions zero through three are Negative X,
Positive X, Negative Y, and Positive Y; vertical direction follows texture
coordinates and can appear reversed by display flips.

## Motion analysis

- `OpticalFlow`: dense, single-scale Lucas-Kanade motion estimation with
  automatic previous-input storage. Appears at
  `Modules/Effects/Motion analysis/OpticalFlow`.

Connect a camera/video texture to `Input`; no external buffer is necessary.
Start with `Texture Resizer` upstream at roughly 320x180, `WindowRadius = 2`,
and `OutputMode = 1` to inspect direction and speed. The default 5x5 window
uses 250 luminance texture reads per interior output pixel; increase resolution
or radius only after measuring performance. Larger radii increase cost and
blend motion across object boundaries.

| OutputMode | Output | Encoding |
| --- | --- | --- |
| 0 (default) | Raw Flow | R = signed X displacement, G = signed Y displacement, B = confidence, A = 1 |
| 1 | Direction Colour | Hue = direction; brightness = speed / DisplayScale |
| 2 | Magnitude | Grayscale speed / DisplayScale, clamped to 0..1 |
| 3 | Motion Mask | White for motion surviving the confidence and motion thresholds; black otherwise |
| 4 | Confidence | Grayscale local texture confidence, independent of Gain and motion gating |
| 5 | Vector Overlay | Source image with a grid of direction-coloured arrows |

Only the selected mode is emitted through the single `Output` socket. With
`Gain = 1`, raw vectors describe forward motion from the previous image to the
current image in **source pixels per processed Input update**. Positive X/Y
follow increasing texture U/V, before display flips. `MaxMotion` caps vector
length before `Gain`; `MotionThreshold` also uses pre-gain pixels.
Data modes use alpha 1, while Vector Overlay preserves source alpha.

For distortion, connect Raw Flow to `VectorWarp.VectorMap`, set `Center = 0`,
and start with `AmountX = AmountY = 1` at matching resolutions. VectorWarp
samples at `uv + displacement`; use negative amounts to move visible features
along the measured forward direction. If the warped image is larger than the
analysis image, multiply AmountX/Y by the respective width/height ratios.
Raw vectors can also drive a future fluid or particle node; this shader does
not implement fluid simulation.

`Regularization` stabilizes the solve. `ConfidenceThreshold` suppresses regions
without enough two-dimensional texture, and `MotionThreshold` removes weak
motion. Flat regions and isolated edges cannot reliably determine both motion
components. Confidence measures local texture conditioning, not the probability
that a vector is correct. The estimator assumes approximately constant
brightness, RGB in 0..1, and small inter-frame motion; lighting changes,
occlusion, and large/fast motion can produce wrong vectors. Raising `MaxMotion`
does not add a coarse-to-fine search.

The first input after a reset yields zero motion and confidence. History advances
on Input notifications, not on slider changes or redraws, so a slow video source
keeps its latest flow between updates. With `Draw On Event` off, notifications
between draws are coalesced; turn it on to process each notification immediately.
Use `Clear` after seeking or changing content within the same source
node. Reconnection, resizing, bypass changes, successful reload, and deactivation
reset history automatically. Optical Flow uses input history; recursive image
feedback uses the separate previous-output support described below.

## Temporal

- `Feedback`: recursive previous-output accumulation with fading, zoom,
  rotation, translation, inversion, and Mix / Lighten / Add modes. Appears at
  `Modules/Effects/Temporal/Feedback`.
- `HistoryScan`: slit-scan history that moves the previous output and inserts a
  selected row or column from the current source at the entering edge. Its
  normalized `Speed` advances once per render, and `Clear` resets its history.
- [Morphogen](EffectsLibrary/Temporal/Morphogen.glsl) combines two views of the previous
  output with independent filters, zoom and rotation. It takes inspiration from
  [MorphogenCV](https://github.com/jmcastelo/MorphogenCV).

### Growing patterns with Morphogen

Copy just `Morphogen.glsl` into `bin/data/Effects/Temporal/` and restart the
app, or use **Load Shader** in the Shader node. Connect any 512 × 512
`GL_TEXTURE_2D` image to Input and send Output to Texture Display. Leave
**Draw On Event** off. The default grey noise evolves into an eightfold
pattern. **Pause** holds the image and **Clear** repeats the seed.

- For colour, set `SeedMode = 1` and press **Clear**. Try `Hue = 0.5`.
- For camera feedback, use `SeedMode = 0`, press **Clear** and start with
  `Inject = 0.03`. A stationary source works too. Use **Paint** to add a
  circle, then turn it off to let the mark evolve.
- To isolate A or B, set `Blend` to 0 or 1. Start a new filter with radius
  and amount both at 1. The node description lists modes 0–21.
- For a custom kernel or RGB mix, connect a 3 × 3 **Vector to Texture** to
  `Kernel` (mode 17) or `Channels`. The shader reads nine red values in row
  order. The centre tap alone is the identity kernel. For an identity colour
  matrix set the three diagonal entries to 1 and the rest to 0.
- To chain operations in a [patchable loop](#patchable-feedback-loop),
  set `ProcessInput = true` and **Draw On Event** on for each stage. Use
  **Texture Feedback Delay** for the seed, pause, step and reset controls.

The shader processes RGB in the 0–1 range. Alpha stays at the original pixel
unless injection or painting changes it. Modes 19–21 use a local 3 × 3 Wiener
filter, 5 × 5 histogram equalization and thin edges with one-step linking.
These differ from full-image deconvolution, global equalization and Canny.
Open, close and both hats can cost up to 625 samples per branch before
bilinear interpolation. Start at radius 1 or enable **Nearest**.

### Install and connect a camera

1. Rebuild your Oceanode application with the updated `src/simpleEffect.h`.
2. Copy `Temporal/Feedback.glsl` into the application's
   `bin/data/Effects/Temporal/Feedback.glsl`. Ensure `SimpleEffectCommon.inc`
   exists directly in `bin/data/Effects/`. Copying the complete library while
   preserving its folders also works. Restart the application to register the
   new node; `Reload Shader` alone does not discover new files.
3. Use your application's existing camera capture node/source, select its camera,
   and enable capture. Connect its texture output to `Texture Resizer.Input`.
   Set the resizer to `Width = 640`, `Height = 360` for a 16:9 camera, or
   `640 x 480` for a 4:3 camera. The resizer supplies a `GL_TEXTURE_2D` texture.
   If your application includes `ofxOceanodeNDI`, you can use `NDI Camera`:
   select the sender in `Device` and connect its `Output` to the resizer.
4. Connect `Texture Resizer.Output` to `Feedback.Input`, then `Feedback.Output`
   to the left input pin of `Texture Display` (`Texture In`). A second display
   on the resizer's output makes the live/processed comparison easy.
5. In Feedback's inspector, leave `Draw On Event = false`, keep `Bypass = false`,
   and check `Shader Valid = true` and `Shader Status = OK`. `Clear` is
   on the node directly after `Bypass`. There is no history socket to wire and
   no need to connect Output back to Input.

```text
Camera texture -> Texture Resizer -> Feedback.Input
                        |               |
                        v               v
                 Texture Display   Texture Display
                    (live)           (feedback)
```

### Example: expanding, rotating light trails

The shader's defaults leave the input unchanged: `Persistence = 0`,
`InputGain = 1`, `Zoom = 1`, `AncZoomX = AncZoomY = 0.5`, `Rotation = 0`,
`AncRotX = AncRotY = 0.5`, zero offsets, `BlendMode = 0`,
and `InvertHistory = 0`. Feedback renders into its own texture, but the output
pixels retain the source RGBA values, including HDR or signed channels.

To create expanding, rotating trails, use a dark background and move a bright
hand, object, or small light in front of the camera. Set:

| Parameter | Value | Effect |
| --- | --- | --- |
| Persistence | 0.96 | Retains 96% of the previous result each render |
| InputGain | 1 | Fresh camera image at normal brightness |
| Zoom | 1.01 | Previous image expands by 1% per render |
| AncZoomX / AncZoomY | 0.5 / 0.5 | Zoom around the image centre |
| Rotation | 0.3 | Previous image rotates by 0.3 degrees per render |
| AncRotX / AncRotY | 0.5 / 0.5 | Rotate around the image centre |
| OffsetX / OffsetY | 0 / 0 | No translation |
| BlendMode | 1 | Lighten: retains the brighter of input and fading history |
| BorderMode | 0 | Transparent black outside the transformed history |
| InvertHistory | 0 | Ordinary feedback without colour inversion |

The moving bright object should leave fading trails that expand and curl.
At 60 renders/second, `Persistence = 0.96` gives approximately a 0.28-second
half-life before accounting for transforms; at 30 renders/second it is about
0.57 seconds. Try `0.985` for longer trails. Set `Rotation = 0` and `Zoom = 1`
for simple afterimages, or add `OffsetX = 0.002` for horizontal drift.

For soft full-image ghosts, use `BlendMode = 0` (Mix), `Persistence = 0.90`,
`Zoom = 1`, and `Rotation = 0`. Mix computes
`current * (1 - Persistence) + previous * Persistence`; large persistence also
reduces how strongly new imagery enters. For luminous accumulation, try
`BlendMode = 2` (Add), `InputGain = 0.08`, and `Persistence = 0.94`. Add can
quickly saturate bright areas. When feedback is active, the final blended result
is clamped to 0..1; zero-persistence passthrough and first-frame seeding preserve
the input's full RGBA range.

Lighten computes a per-channel maximum, so bright stationary backgrounds can
hide trails. Add sums RGB and takes the maximum of current and decayed history
alpha; Mix and Lighten apply their respective operation to RGBA. InputGain
affects only fresh RGB. All transforms affect history only, in pixel space.
Zoom acts around the anchor set by `AncZoomX`/`AncZoomY` and preserves aspect
ratio; Rotation acts around the anchor set by `AncRotX`/`AncRotY`. Anchors are
in image widths/heights (0 and 1 = edges, 0.5 = centre) and range from -4 to 4,
so they can sit outside the image. Rotation ranges from -32 to 32 degrees. Order per render: zoom, rotate, offset. Zoom ranges from 0.01 to 4. Offset values are in
canvas widths/heights and range from -4 to 4. Vertical and rotation directions follow texture coordinates
and can appear reversed by display flips. `BorderMode = 1` wraps the history.

### Example: invert inside the loop

A separate `Solarize` node after Feedback only changes what you see; Feedback
would still store its own result. Set `InvertHistory` to invert the sampled
previous output **before** Feedback blends and stores the next result. A value
between zero and one partially inverts it. Alpha stays unchanged, and
transparent transformed borders stay black.

For a pure white/black loop, connect an opaque white texture to `Feedback.Input`.
Use `Persistence = 1`, `BlendMode = 0` (Mix), `InvertHistory = 1`, `Zoom = 1`,
`Rotation = 0`, `OffsetX = 0`, and `OffsetY = 0`. Set `InputGain = 1` and leave
`Draw On Event` off. Press `Clear`: the first render seeds white, the
second is black, the third white, and so on. Mix at persistence one ignores
the input after the seed. The switching happens every application draw and can
look grey or flicker at normal frame rates. For a camera rather than a white
source, Clear seeds from the current camera frame, then flips that
frozen image's colours on alternate renders.

For an evolving inverted trail, start with `InvertHistory = 1`,
`Persistence = 0.9`, `BlendMode = 0`, and a live camera input. New camera imagery
enters on every render while the stored image is inverted before blending.
With `BlendMode = 1` or `2`, the inversion is also applied before Lighten/Add,
but those blend modes need not alternate between exact negatives.

If you add `InvertHistory` to an existing installed Feedback shader, copy this
updated GLSL to `bin/data/Effects/Temporal/Feedback.glsl` and restart the
application: node parameters come from the first metadata line at registration,
so `Reload Shader` alone cannot add the new control.

### Manual verification after rebuilding

- With the new defaults (`Persistence = 0`, `InputGain = 1`), output should match
  the input exactly, including alpha and values outside 0..1. Transform and
  invert settings should have no visible effect until persistence is raised.
- Restore the light-trail example and move a bright object: old positions should
  survive across many frames, rather than only the previous camera frame.
- Set `InputGain = 0`: existing RGB trails should continue transforming and
  fade to black. Restore it to 1 to inject the camera again.
- In Mix mode with `Persistence = 1`, `Zoom = 1`, `Rotation = 0`, and zero
  offsets, press `Clear`: the current camera frame should seed a frozen
  image. Moving the camera afterwards should not change it. Restore persistence
  below 1 to blend new frames again.
- Press `Clear` with normal settings: accumulated trails disappear and
  the next render starts with the current input. Toggle Bypass on then off, reconnect
  Input, change resizer dimensions, or successfully reload the shader to check
  the same reset behavior. Disconnecting input should clear the output.
- Add a second Feedback instance with different settings: histories should be
  independent. Optical Flow should continue comparing input snapshots as before.

These are runtime checks for the rebuilt application; source and numerical
validation alone do not establish GPU correctness or performance.

## Patchable feedback loop

`Texture Feedback Delay` is a separate C++ node in `Modules/Textures`. It lets
you place any processing nodes between its `Output` and `Return` sockets. The
delay copies the returned texture into a separate RGBA32F buffer and publishes
that image on the next application update. It never republishes directly from
its Return callback, which prevents the patch cable from creating immediate
recursive computation. Its `Output` texture pointer stays stable as the two
internal buffers alternate.

Rebuild and restart your application with the updated addon to register the
node. No new GLSL installation is needed for the delay node itself. Individual
shaders such as `Solarize` still need to be installed under `bin/data/Effects/`.

For the white/invert example:

```text
Color Texture.Output (white) ---> Texture Feedback Delay.Seed
Texture Feedback Delay.Output ---> Solarize.Input
Solarize.Output -------------> Texture Feedback Delay.Return
Texture Feedback Delay.Output ---> Texture Display.Texture In
```

Set `Color Texture` to an opaque white colour at the desired resolution, for
example `640 x 360`. Set `Solarize.Threshold = 0`, `Softness = 0`, and `Mix = 1`
for complete RGB inversion. Set Solarize's inspector `Draw On Event = true` so
it processes the new delayed image as soon as it is published. Leave the delay
node's `Run` on, then press `Reset`. The first published image is the white
seed; each returned image becomes the next iteration: white, black, white, and
so on. The direct branch to Texture Display shows the **stored** loop image.
Connect the display to Solarize instead if you want to see the inverted image
going into `Return`. At normal frame rates the alternating image can appear
grey or flicker.

Replace Solarize with a chain such as `Solarize -> Transform2D -> GlowExtract`,
or insert compositing nodes fed by a camera. Connect only the last node's
output to `Return`. Set `Draw On Event = true` on every Simple Effect in the
chain for immediate propagation. Nodes that calculate only during their own
`draw()` may add one or more frames of latency depending on the graph's draw
order; the delay still prevents immediate recursion. Inspect their output with
Texture Display if the loop appears to stall. The returned texture's resolution
becomes the next iteration's resolution, so put a Texture Resizer in the chain
if you want to keep a fixed canvas size. Seed and Return must be `GL_TEXTURE_2D`.

`Run = false` holds the current output. While paused, `Step` sends that image
through the chain once; press `Step` again to publish the returned result.
`Reset` discards the stored images and copies the current Seed on the next
update. `Iteration` in the inspector counts returned images that have been
published. The Seed is used again only after Reset or node deactivation.

The original `Feedback.glsl` remains useful for a compact all-in-one effect.
Use `Texture Feedback Delay` when you need to edit the loop with patch cables.

### Filtering Feedback's loop with other effects

`Feedback` has an optional `History` texture input. Unconnected, Feedback uses
its built-in loop. Connected, that texture replaces the previous output, so
other nodes can process the image between passes while Feedback keeps its own
transform, persistence, and blend controls:

```text
Camera texture ---------------> Feedback.Input
Camera texture ---------------> Texture Feedback Delay.Seed
Feedback.Output -> Blur -> ... -> Texture Feedback Delay.Return
Texture Feedback Delay.Output -> Feedback.History
Feedback.Output --------------> Texture Display.Texture In
```

The delay node must stay in the cable: it is what prevents the patch from
recursing within one frame. The Seed is only the first "previous frame"; use
the source image or a black `Color Texture` of the same size. Set
`Draw On Event = true` on Feedback and on every Simple Effect in the chain for
immediate propagation; otherwise the loop still runs but can lag by a frame or
more depending on draw order.

While `History` is connected, Feedback's `Clear` button does not empty the loop;
use the delay node's `Reset`. `History` must be a `GL_TEXTURE_2D` and may have a
different resolution from the input. Effects in the chain render in the
application's colour format: in an 8-bit application the loop passes through
8-bit buffers, so faint trails can stop fading instead of reaching black.

## Transitions

- `LinearWipe`, `RadialWipe`, `IrisTransition`, `LumaDissolve`
- `DisplacementTransition`, `NoiseDissolve`, `PixelSortTransition`
- `RGBSplitTransition`, `BurnLightTransition`

## Parameter conventions

Every shader begins with SimpleEffect metadata, then provides `@description`
and `@param` comments used by the node Description field.

The relative folder becomes the registration category. For example,
`Transform and distortion/Transform2D.glsl` appears at
`Modules/Effects/Transform and distortion/Transform2D`.

Continuous float controls normally declare optional `NameTex` and
`NameTexConnected` uniforms. A connected control texture is interpreted as a
normalized zero-to-one value and mapped into the parameter's documented range.
Discrete selectors and sampling-count controls deliberately remain scalar to
avoid unstable per-pixel branching and variable rendering cost.
Optical Flow also keeps `Regularization` scalar for a consistent solver baseline.

<!-- oceanode-shaders:start -->
## Shader catalog

- [AngleColor](AngleColor.glsl)
- [Blur](Blur%20and%20detail/Blur.glsl)
- [BlurHorizontal](Blur%20and%20detail/BlurHorizontal.glsl)
- [BlurVertical](Blur%20and%20detail/BlurVertical.glsl)
- [BoxBlur](Blur%20and%20detail/BoxBlur.glsl) — Averages a square pixel neighborhood for a fast, graphic blur.
- [DirectionalBlur](Blur%20and%20detail/DirectionalBlur.glsl) — Blurs the image along a chosen direction using up to seventeen samples.
- [Emboss](Blur%20and%20detail/Emboss.glsl) — Converts directional luminance differences into a raised or engraved relief.
- [GaussianBlur](Blur%20and%20detail/GaussianBlur.glsl) — Applies a soft two-dimensional Gaussian-style blur with adjustable sampling quality.
- [HighPass](Blur%20and%20detail/HighPass.glsl) — Isolates image detail around middle gray using a local radial average.
- [Outline](Blur%20and%20detail/Outline.glsl) — Draws a colored outline from local luminance and optional alpha discontinuities.
- [RadialBlur](Blur%20and%20detail/RadialBlur.glsl) — Smears pixels around a center through an adjustable angular arc.
- [Sharpen](Blur%20and%20detail/Sharpen.glsl) — Increases local edge contrast using four neighboring samples.
- [SobelEdge](Blur%20and%20detail/SobelEdge.glsl) — Extracts luminance edges using a three-by-three Sobel convolution.
- [UnsharpMask](Blur%20and%20detail/UnsharpMask.glsl) — Sharpens detail by subtracting a soft radial blur with an edge threshold.
- [ZoomBlur](Blur%20and%20detail/ZoomBlur.glsl) — Smears pixels toward or away from a configurable center to suggest rapid zoom.
- [Blur](Blur.glsl)
- [BlurHorizontal](BlurHorizontal.glsl)
- [BlurVertical](BlurVertical.glsl)
- [CircularGradient Extended](CircularGradient%20Extended.glsl)
- [CircularGradient](CircularGradient.glsl)
- [CircularGradientEx2](CircularGradientEx2.glsl)
- [CircularGradientEx3](CircularGradientEx3.glsl)
- [BrightnessContrast](Color%20and%20tone/BrightnessContrast.glsl) — Adjusts linear brightness and contrast around a configurable tonal pivot.
- [ChannelMixer](Color%20and%20tone/ChannelMixer.glsl) — Remixes RGB channels through a configurable three-by-three matrix.
- [ClampRange](Color%20and%20tone/ClampRange.glsl) — Clamps arbitrary float RGB values and optionally normalizes the selected range.
- [ColorBalance](Color%20and%20tone/ColorBalance.glsl)
- [ColorWrap](Color%20and%20tone/ColorWrap.glsl) — Wraps RGB values cyclically instead of clipping them, producing repeating colour bands and overflow effects.
- [Exposure](Color%20and%20tone/Exposure.glsl) — Adjusts image brightness using photographic exposure stops and a linear offset.
- [HSLAdjust](Color%20and%20tone/HSLAdjust.glsl) — Adjusts hue, HSL saturation, and HSL lightness while preserving source alpha.
- [HSLFilter](Color%20and%20tone/HSLFilter.glsl)
- [HSVAdjust](Color%20and%20tone/HSVAdjust.glsl) — Adjusts hue, HSV saturation, and HSV value while preserving source alpha.
- [Invert](Color%20and%20tone/Invert.glsl)
- [Levels](Color%20and%20tone/Levels.glsl)
- [LevelsPro](Color%20and%20tone/LevelsPro.glsl) — Remaps the input tonal range with gamma correction and a configurable output range.
- [LiftGammaGain](Color%20and%20tone/LiftGammaGain.glsl) — Provides compact color grading controls for shadows, midtones, highlights, and saturation.
- [Posterize](Color%20and%20tone/Posterize.glsl) — Reduces each RGB channel to a chosen number of discrete levels.
- [SelectiveChannel](Color%20and%20tone/SelectiveChannel.glsl) — Extracts red, green, blue, luminance, or alpha as a grayscale image.
- [Solarize](Color%20and%20tone/Solarize.glsl) — Inverts values above a luminance threshold with optional tonal softness.
- [TemperatureTint](Color%20and%20tone/TemperatureTint.glsl) — Applies an approximate warm-cool and green-magenta white-balance adjustment.
- [Tint](Color%20and%20tone/Tint.glsl) — Maps luminance between selected black and white colors.
- [Tritone](Color%20and%20tone/Tritone.glsl) — Maps source luminance through independently chosen shadow, midtone, and highlight colors.
- [Vibrance](Color%20and%20tone/Vibrance.glsl) — Adjusts muted colors more strongly than already saturated colors.
- [ColorBalance](ColorBalance.glsl)
- [BlendAdd](Compositing%20and%20multi-texture/BlendAdd.glsl) — Adds a second texture to the source with optional HDR-preserving output.
- [BlendDifference](Compositing%20and%20multi-texture/BlendDifference.glsl) — Shows absolute RGB differences between the source and a second texture.
- [BlendExclusion](Compositing%20and%20multi-texture/BlendExclusion.glsl) — Applies the lower-contrast Exclusion difference blend mode.
- [BlendMax](Compositing%20and%20multi-texture/BlendMax.glsl) — Keeps the lighter per-channel value from two textures.
- [BlendMin](Compositing%20and%20multi-texture/BlendMin.glsl) — Keeps the darker per-channel value from two textures.
- [BlendMultiply](Compositing%20and%20multi-texture/BlendMultiply.glsl) — Multiplies the source with a second texture, producing a darker composite.
- [BlendOverlay](Compositing%20and%20multi-texture/BlendOverlay.glsl) — Applies the Overlay blend mode using a second texture.
- [BlendScreen](Compositing%20and%20multi-texture/BlendScreen.glsl) — Screens the source with a second texture, producing a lighter composite.
- [BlendSoftLight](Compositing%20and%20multi-texture/BlendSoftLight.glsl) — Applies a smooth Soft Light contrast blend using a second texture.
- [Crossfade](Compositing%20and%20multi-texture/Crossfade.glsl) — Crossfades RGBA between the source and a second texture.
- [GradientMap](Compositing%20and%20multi-texture/GradientMap.glsl) — Replaces source colors by looking up luminance along a horizontal gradient texture.
- [InjectAlpha](Compositing%20and%20multi-texture/InjectAlpha.glsl) — Replaces source alpha using a channel from another texture.
- [LUT2D](Compositing%20and%20multi-texture/LUT2D.glsl) — Applies a horizontal-strip two-dimensional lookup table to source RGB.
- [LightWrap](Compositing%20and%20multi-texture/LightWrap.glsl) — Wraps blurred background color into translucent foreground edges for softer integration.
- [MaskedBlend](Compositing%20and%20multi-texture/MaskedBlend.glsl) — Composites a second texture through the luminance or alpha of a mask texture.
- [SetColorKeepAlpha](Compositing%20and%20multi-texture/SetColorKeepAlpha.glsl) — Replaces source RGB from another texture while preserving source alpha.
- [SetMatte](Compositing%20and%20multi-texture/SetMatte.glsl) — Applies luminance or alpha from a second texture to the source alpha.
- [TextureRemap](Compositing%20and%20multi-texture/TextureRemap.glsl) — Remaps source coordinates from the red and green channels of a second texture.
- [CurtainWipe](CurtainWipe.glsl)
- [Test](Development/Test.glsl)
- [BoxBlur](EffectsLibrary/Blur%20and%20detail/BoxBlur.glsl) — Averages a square pixel neighborhood for a fast, graphic blur.
- [DirectionalBlur](EffectsLibrary/Blur%20and%20detail/DirectionalBlur.glsl) — Blurs the image along a chosen direction using up to seventeen samples.
- [Emboss](EffectsLibrary/Blur%20and%20detail/Emboss.glsl) — Converts directional luminance differences into a raised or engraved relief.
- [GaussianBlur](EffectsLibrary/Blur%20and%20detail/GaussianBlur.glsl) — Applies a soft two-dimensional Gaussian-style blur with adjustable sampling quality.
- [HighPass](EffectsLibrary/Blur%20and%20detail/HighPass.glsl) — Isolates image detail around middle gray using a local radial average.
- [Outline](EffectsLibrary/Blur%20and%20detail/Outline.glsl) — Draws a colored outline from local luminance and optional alpha discontinuities.
- [RadialBlur](EffectsLibrary/Blur%20and%20detail/RadialBlur.glsl) — Smears pixels around a center through an adjustable angular arc.
- [Sharpen](EffectsLibrary/Blur%20and%20detail/Sharpen.glsl) — Increases local edge contrast using four neighboring samples.
- [SobelEdge](EffectsLibrary/Blur%20and%20detail/SobelEdge.glsl) — Extracts luminance edges using a three-by-three Sobel convolution.
- [UnsharpMask](EffectsLibrary/Blur%20and%20detail/UnsharpMask.glsl) — Sharpens detail by subtracting a soft radial blur with an edge threshold.
- [ZoomBlur](EffectsLibrary/Blur%20and%20detail/ZoomBlur.glsl) — Smears pixels toward or away from a configurable center to suggest rapid zoom.
- [BrightnessContrast](EffectsLibrary/Color%20and%20tone/BrightnessContrast.glsl) — Adjusts linear brightness and contrast around a configurable tonal pivot.
- [ChannelMixer](EffectsLibrary/Color%20and%20tone/ChannelMixer.glsl) — Remixes RGB channels through a configurable three-by-three matrix.
- [ClampRange](EffectsLibrary/Color%20and%20tone/ClampRange.glsl) — Clamps arbitrary float RGB values and optionally normalizes the selected range.
- [ColorWrap](EffectsLibrary/Color%20and%20tone/ColorWrap.glsl) — Wraps RGB values cyclically instead of clipping them, producing repeating colour bands and overflow effects.
- [Exposure](EffectsLibrary/Color%20and%20tone/Exposure.glsl) — Adjusts image brightness using photographic exposure stops and a linear offset.
- [HSLAdjust](EffectsLibrary/Color%20and%20tone/HSLAdjust.glsl) — Adjusts hue, HSL saturation, and HSL lightness while preserving source alpha.
- [HSVAdjust](EffectsLibrary/Color%20and%20tone/HSVAdjust.glsl) — Adjusts hue, HSV saturation, and HSV value while preserving source alpha.
- [LevelsPro](EffectsLibrary/Color%20and%20tone/LevelsPro.glsl) — Remaps the input tonal range with gamma correction and a configurable output range.
- [LiftGammaGain](EffectsLibrary/Color%20and%20tone/LiftGammaGain.glsl) — Provides compact color grading controls for shadows, midtones, highlights, and saturation.
- [Posterize](EffectsLibrary/Color%20and%20tone/Posterize.glsl) — Reduces each RGB channel to a chosen number of discrete levels.
- [SelectiveChannel](EffectsLibrary/Color%20and%20tone/SelectiveChannel.glsl) — Extracts red, green, blue, luminance, or alpha as a grayscale image.
- [Solarize](EffectsLibrary/Color%20and%20tone/Solarize.glsl) — Inverts values above a luminance threshold with optional tonal softness.
- [TemperatureTint](EffectsLibrary/Color%20and%20tone/TemperatureTint.glsl) — Applies an approximate warm-cool and green-magenta white-balance adjustment.
- [Tint](EffectsLibrary/Color%20and%20tone/Tint.glsl) — Maps luminance between selected black and white colors.
- [Tritone](EffectsLibrary/Color%20and%20tone/Tritone.glsl) — Maps source luminance through independently chosen shadow, midtone, and highlight colors.
- [Vibrance](EffectsLibrary/Color%20and%20tone/Vibrance.glsl) — Adjusts muted colors more strongly than already saturated colors.
- [BlendAdd](EffectsLibrary/Compositing%20and%20multi-texture/BlendAdd.glsl) — Adds a second texture to the source with optional HDR-preserving output.
- [BlendDifference](EffectsLibrary/Compositing%20and%20multi-texture/BlendDifference.glsl) — Shows absolute RGB differences between the source and a second texture.
- [BlendExclusion](EffectsLibrary/Compositing%20and%20multi-texture/BlendExclusion.glsl) — Applies the lower-contrast Exclusion difference blend mode.
- [BlendMax](EffectsLibrary/Compositing%20and%20multi-texture/BlendMax.glsl) — Keeps the lighter per-channel value from two textures.
- [BlendMin](EffectsLibrary/Compositing%20and%20multi-texture/BlendMin.glsl) — Keeps the darker per-channel value from two textures.
- [BlendMultiply](EffectsLibrary/Compositing%20and%20multi-texture/BlendMultiply.glsl) — Multiplies the source with a second texture, producing a darker composite.
- [BlendOverlay](EffectsLibrary/Compositing%20and%20multi-texture/BlendOverlay.glsl) — Applies the Overlay blend mode using a second texture.
- [BlendScreen](EffectsLibrary/Compositing%20and%20multi-texture/BlendScreen.glsl) — Screens the source with a second texture, producing a lighter composite.
- [BlendSoftLight](EffectsLibrary/Compositing%20and%20multi-texture/BlendSoftLight.glsl) — Applies a smooth Soft Light contrast blend using a second texture.
- [Crossfade](EffectsLibrary/Compositing%20and%20multi-texture/Crossfade.glsl) — Crossfades RGBA between the source and a second texture.
- [GradientMap](EffectsLibrary/Compositing%20and%20multi-texture/GradientMap.glsl) — Replaces source colors by looking up luminance along a horizontal gradient texture.
- [InjectAlpha](EffectsLibrary/Compositing%20and%20multi-texture/InjectAlpha.glsl) — Replaces source alpha using a channel from another texture.
- [LUT2D](EffectsLibrary/Compositing%20and%20multi-texture/LUT2D.glsl) — Applies a horizontal-strip two-dimensional lookup table to source RGB.
- [LightWrap](EffectsLibrary/Compositing%20and%20multi-texture/LightWrap.glsl) — Wraps blurred background color into translucent foreground edges for softer integration.
- [MaskedBlend](EffectsLibrary/Compositing%20and%20multi-texture/MaskedBlend.glsl) — Composites a second texture through the luminance or alpha of a mask texture.
- [SetColorKeepAlpha](EffectsLibrary/Compositing%20and%20multi-texture/SetColorKeepAlpha.glsl) — Replaces source RGB from another texture while preserving source alpha.
- [SetMatte](EffectsLibrary/Compositing%20and%20multi-texture/SetMatte.glsl) — Applies luminance or alpha from a second texture to the source alpha.
- [TextureRemap](EffectsLibrary/Compositing%20and%20multi-texture/TextureRemap.glsl) — Remaps source coordinates from the red and green channels of a second texture.
- [AlphaFromChannel](EffectsLibrary/Keying%2C%20matte%20and%20alpha/AlphaFromChannel.glsl) — Builds output alpha from a selected source channel or luminance.
- [AlphaPremultiply](EffectsLibrary/Keying%2C%20matte%20and%20alpha/AlphaPremultiply.glsl) — Multiplies RGB by source alpha for premultiplied-alpha compositing.
- [AlphaUnpremultiply](EffectsLibrary/Keying%2C%20matte%20and%20alpha/AlphaUnpremultiply.glsl) — Divides RGB by alpha to recover straight color while safely handling transparent pixels.
- [ChromaKey](EffectsLibrary/Keying%2C%20matte%20and%20alpha/ChromaKey.glsl) — Removes pixels close to a selected chroma color and optionally suppresses color spill.
- [DifferenceKey](EffectsLibrary/Keying%2C%20matte%20and%20alpha/DifferenceKey.glsl) — Creates a matte from the RGB difference between the source and a reference texture.
- [InvertedLumaKey](EffectsLibrary/Keying%2C%20matte%20and%20alpha/InvertedLumaKey.glsl) — Keeps dark luminance values and removes bright values with a controllable soft rolloff.
- [LumaKey](EffectsLibrary/Keying%2C%20matte%20and%20alpha/LumaKey.glsl) — Produces a controlled soft luminance key that turns low-luminance values black.
- [LumaRangeKey](EffectsLibrary/Keying%2C%20matte%20and%20alpha/LumaRangeKey.glsl) — Creates a matte from a selectable luminance band with soft lower and upper boundaries.
- [MatteBlur](EffectsLibrary/Keying%2C%20matte%20and%20alpha/MatteBlur.glsl) — Softens source alpha with a radial blur while leaving color detail untouched.
- [MatteChoker](EffectsLibrary/Keying%2C%20matte%20and%20alpha/MatteChoker.glsl) — Contracts positive or expands negative alpha mattes using a radial neighborhood.
- [Minimax](EffectsLibrary/Keying%2C%20matte%20and%20alpha/Minimax.glsl) — Applies After Effects-style minimum and maximum channel morphology to expand, contract, open, or close image regions and mattes.
- [PolarMap](EffectsLibrary/Keying%2C%20matte%20and%20alpha/PolarMap.glsl) — Generates an aspect-correct polar control map with inward radial falloff in red and wrapped angle in green.
- [WipeMask](EffectsLibrary/Keying%2C%20matte%20and%20alpha/WipeMask.glsl) — Generates a reusable circular or directional wipe matte without requiring a second image.
- [OpticalFlow](EffectsLibrary/Motion%20analysis/OpticalFlow.glsl) — Estimates dense small-motion Lucas-Kanade optical flow between consecutive input updates. Input history is supplied automatically by simpleEffect. Raw output stores signed forward displacement in RG, confidence in B, and one in A. Start with a resized input for interactive performance.
- [BadTVGlitch](EffectsLibrary/Stylize/BadTVGlitch.glsl) — Combines block jitter, noise, RGB separation, and scanlines into an animated damaged-video look.
- [Dither](EffectsLibrary/Stylize/Dither.glsl) — Quantizes color with a stable four-by-four ordered dither pattern.
- [DropShadow](EffectsLibrary/Stylize/DropShadow.glsl) — Composites a colored, offset, softened copy of source alpha behind the image.
- [DuotonePosterize](EffectsLibrary/Stylize/DuotonePosterize.glsl) — Posterizes luminance and maps it between two selected colors.
- [FilmLook](EffectsLibrary/Stylize/FilmLook.glsl) — Combines faded contrast, warm tint, animated grain, flicker, and vignette into a compact film treatment.
- [GlowExtract](EffectsLibrary/Stylize/GlowExtract.glsl) — Extracts bright pixels, softens them radially, and optionally adds the glow over the source.
- [Grain](EffectsLibrary/Stylize/Grain.glsl) — Adds scalable monochrome or colored procedural grain with optional temporal motion.
- [Halftone](EffectsLibrary/Stylize/Halftone.glsl) — Converts luminance into a rotatable grid of dots, lines, or square halftone cells.
- [InnerShadow](EffectsLibrary/Stylize/InnerShadow.glsl) — Shades the inside of source alpha edges with an offset, softened color.
- [PixelStretch](EffectsLibrary/Stylize/PixelStretch.glsl) — Extends one source row or column from a chosen position to an image edge.
- [Pixelate](EffectsLibrary/Stylize/Pixelate.glsl) — Divides the image into rectangular cells and samples one color per cell.
- [QuantizeColor](EffectsLibrary/Stylize/QuantizeColor.glsl) — Reduces RGB channels to independent level counts with optional noise dithering.
- [RGBSplit](EffectsLibrary/Stylize/RGBSplit.glsl) — Offsets red and blue channels independently for graphic RGB separation.
- [Scanlines](EffectsLibrary/Stylize/Scanlines.glsl) — Overlays animated horizontal scanlines with optional display flicker.
- [Vignette](EffectsLibrary/Stylize/Vignette.glsl) — Darkens or brightens image edges using a soft adjustable elliptical mask.
- [Feedback](EffectsLibrary/Temporal/Feedback.glsl) — Recursive image feedback with fading, aspect-correct zoom, rotation, translation, and optional inversion of the previous output. Defaults pass the source through unchanged. History is automatic; connect only a source image. Feedback advances once per render, so speed and decay depend on rendering cadence.
- [HistoryScan](EffectsLibrary/Temporal/HistoryScan.glsl) — Builds a slit-scan history by shifting the previous output and inserting a row or column from the current source on every render.
- [Morphogen](EffectsLibrary/Temporal/Morphogen.glsl) — Two filtered views of the last output feed a shared colour stage. Connect any texture for size, leave Draw On Event off and press Clear to reseed. Inspired by MorphogenCV.
- [BulgePinch](EffectsLibrary/Transform%20and%20distortion/BulgePinch.glsl) — Produces a radial bulge for positive values and pinch for negative values.
- [ChromaticAberration](EffectsLibrary/Transform%20and%20distortion/ChromaticAberration.glsl) — Separates red and blue samples linearly or radially for lens-like color fringing.
- [CornerPin](EffectsLibrary/Transform%20and%20distortion/CornerPin.glsl) — Bilinearly maps the output rectangle through four configurable source corners.
- [CropFeather](EffectsLibrary/Transform%20and%20distortion/CropFeather.glsl) — Crops each image edge independently and feathers the resulting alpha boundary.
- [DiagonalBend](EffectsLibrary/Transform%20and%20distortion/DiagonalBend.glsl) — Bends one side of a crease running between normalized positions on the top and bottom image edges.
- [DisplacementMap](EffectsLibrary/Transform%20and%20distortion/DisplacementMap.glsl) — Offsets source sampling coordinates using red and green channels from a second texture.
- [Flip&Rotate](EffectsLibrary/Transform%20and%20distortion/Flip%26Rotate.glsl) — Flips the complete source on either axis, then optionally rotates it 90 degrees clockwise. Rotation swaps output width and height without stretching or cropping. Preserves every source texel, including alpha. All controls off is identity.
- [Kaleidoscope](EffectsLibrary/Transform%20and%20distortion/Kaleidoscope.glsl) — Folds polar image sectors into a centered kaleidoscopic repetition.
- [LensDistortion](EffectsLibrary/Transform%20and%20distortion/LensDistortion.glsl) — Applies barrel or pincushion lens distortion with optional radial color separation.
- [Mirror](EffectsLibrary/Transform%20and%20distortion/Mirror.glsl) — Reflects one side of an image across a vertical, horizontal, or diagonal axis.
- [Ripple](EffectsLibrary/Transform%20and%20distortion/Ripple.glsl) — Sends concentric animated waves outward from a configurable center.
- [TextureOffset](EffectsLibrary/Transform%20and%20distortion/TextureOffset.glsl) — Moves the source texture horizontally and vertically, wrapping pixels across opposite edges.
- [TileOffset](EffectsLibrary/Transform%20and%20distortion/TileOffset.glsl) — Repeats, offsets, and optionally alternates mirrored image tiles.
- [Transform2D](EffectsLibrary/Transform%20and%20distortion/Transform2D.glsl) — Applies an inverse-sampled two-dimensional transform inside the source canvas.
- [Twirl](EffectsLibrary/Transform%20and%20distortion/Twirl.glsl) — Rotates pixels progressively around a center to create a twirl distortion.
- [VectorWarp](EffectsLibrary/Transform%20and%20distortion/VectorWarp.glsl) — Displaces source pixels using red and green vectors from a second texture.
- [WaveWarp](EffectsLibrary/Transform%20and%20distortion/WaveWarp.glsl) — Displaces image coordinates with independent horizontal and vertical sine waves.
- [BurnLightTransition](EffectsLibrary/Transitions/BurnLightTransition.glsl) — Dissolves into a second texture through noise with a bright colored burn front.
- [DisplacementTransition](EffectsLibrary/Transitions/DisplacementTransition.glsl) — Crossfades two textures while a map pushes them in opposite directions.
- [IrisTransition](EffectsLibrary/Transitions/IrisTransition.glsl) — Reveals a second texture through an expanding circular or rectangular iris.
- [LinearWipe](EffectsLibrary/Transitions/LinearWipe.glsl) — Reveals a second texture using an angle-controlled linear transition.
- [LumaDissolve](EffectsLibrary/Transitions/LumaDissolve.glsl) — Reveals a second texture according to a luminance map with an optional colored burn edge.
- [NoiseDissolve](EffectsLibrary/Transitions/NoiseDissolve.glsl) — Reveals a second texture through scalable procedural noise with an optional colored edge.
- [PixelSortTransition](EffectsLibrary/Transitions/PixelSortTransition.glsl) — Creates a pixel-sort-inspired transition using luminance-gated horizontal streaks.
- [RGBSplitTransition](EffectsLibrary/Transitions/RGBSplitTransition.glsl) — Crossfades two textures while their red and blue channels separate around the midpoint.
- [RadialWipe](EffectsLibrary/Transitions/RadialWipe.glsl) — Reveals a second texture around a configurable center like a clock wipe.
- [CircularGradientPro](Generate/CircularGradientPro.glsl) — CircularGradientPro generates an aspect-corrected circular radial gradient centered anywhere on the frame and composites it over the incoming texture, or over a transparent black background when UseSource is off. Its principal controls are the gradient center position (X/Y), radius Scale, Color (whose alpha sets peak center opacity), a Pow exponent shaping the falloff from linear to a tight bright center, an Amount blend strength, and an optional Mask texture that limits where the gradient appears. As with other simpleEffect parameters, the scalar controls can each be driven by an external texture connection for animation or modulation.
- [HSLFilter](HSLFilter.glsl)
- [Invert](Invert.glsl)
- [AlphaFromChannel](Keying%2C%20matte%20and%20alpha/AlphaFromChannel.glsl) — Builds output alpha from a selected source channel or luminance.
- [AlphaPremultiply](Keying%2C%20matte%20and%20alpha/AlphaPremultiply.glsl) — Multiplies RGB by source alpha for premultiplied-alpha compositing.
- [AlphaUnpremultiply](Keying%2C%20matte%20and%20alpha/AlphaUnpremultiply.glsl) — Divides RGB by alpha to recover straight color while safely handling transparent pixels.
- [ChromaKey](Keying%2C%20matte%20and%20alpha/ChromaKey.glsl) — Removes pixels close to a selected chroma color and optionally suppresses color spill.
- [DifferenceKey](Keying%2C%20matte%20and%20alpha/DifferenceKey.glsl) — Creates a matte from the RGB difference between the source and a reference texture.
- [InvertedLumaKey](Keying%2C%20matte%20and%20alpha/InvertedLumaKey.glsl) — Keeps dark luminance values and removes bright values with a controllable soft rolloff.
- [Luma](Keying%2C%20matte%20and%20alpha/Luma.glsl)
- [Luma2](Keying%2C%20matte%20and%20alpha/Luma2.glsl)
- [Luma3](Keying%2C%20matte%20and%20alpha/Luma3.glsl)
- [LumaKey](Keying%2C%20matte%20and%20alpha/LumaKey.glsl) — Produces a controlled soft luminance key that turns low-luminance values black.
- [LumaRangeKey](Keying%2C%20matte%20and%20alpha/LumaRangeKey.glsl) — Creates a matte from a selectable luminance band with soft lower and upper boundaries.
- [MatteBlur](Keying%2C%20matte%20and%20alpha/MatteBlur.glsl) — Softens source alpha with a radial blur while leaving color detail untouched.
- [MatteChoker](Keying%2C%20matte%20and%20alpha/MatteChoker.glsl) — Contracts positive or expands negative alpha mattes using a radial neighborhood.
- [Minimax](Keying%2C%20matte%20and%20alpha/Minimax.glsl) — Applies After Effects-style minimum and maximum channel morphology to expand, contract, open, or close image regions and mattes.
- [PolarMap](Keying%2C%20matte%20and%20alpha/PolarMap.glsl) — Generates an aspect-correct polar control map with inward radial falloff in red and wrapped angle in green.
- [WipeMask](Keying%2C%20matte%20and%20alpha/WipeMask.glsl) — Generates a reusable circular or directional wipe matte without requiring a second image.
- [maskUpLeftRight](Keying%2C%20matte%20and%20alpha/maskUpLeftRight.glsl)
- [maskUpLeftRightFast](Keying%2C%20matte%20and%20alpha/maskUpLeftRightFast.glsl)
- [Levels](Levels.glsl)
- [Luma](Luma.glsl)
- [MaxBlend](MaxBlend.glsl)
- [OpticalFlow](Motion%20analysis/OpticalFlow.glsl) — Estimates dense small-motion Lucas-Kanade optical flow between consecutive input updates. Input history is supplied automatically by simpleEffect. Raw output stores signed forward displacement in RG, confidence in B, and one in A. Start with a resized input for interactive performance.
- [NvidiaSkyGradient](NvidiaSkyGradient.glsl)
- [Overflow](Overflow.glsl)
- [SimpleEffectTemplate](SimpleEffectTemplate.glsl) — Demonstrates the standard Simple Effect shader structure.
- [SkyBoxDayNight\_OK\_2 copy 2](SkyBoxDayNight_OK_2%20copy%202.glsl)
- [SkyBoxDayNight\_OK\_2](SkyBoxDayNight_OK_2.glsl)
- [SkyBoxDayNight\_OK\_2\_ORIGINAL](SkyBoxDayNight_OK_2_ORIGINAL.glsl)
- [SkyBoxDayNight\_OK\_3](SkyBoxDayNight_OK_3.glsl)
- [SkyBoxDayNight\_OK\_4 copy 2](SkyBoxDayNight_OK_4%20copy%202.glsl)
- [SkyBoxDayNight\_OK\_4 copy](SkyBoxDayNight_OK_4%20copy.glsl)
- [SkyBoxDayNight\_OK\_4](SkyBoxDayNight_OK_4.glsl)
- [SkyGradient1](SkyGradient1.glsl)
- [SkyGradientColors](SkyGradientColors.glsl)
- [BadTVGlitch](Stylize/BadTVGlitch.glsl) — Combines block jitter, noise, RGB separation, and scanlines into an animated damaged-video look.
- [Dither](Stylize/Dither.glsl) — Quantizes color with a stable four-by-four ordered dither pattern.
- [DropShadow](Stylize/DropShadow.glsl) — Composites a colored, offset, softened copy of source alpha behind the image.
- [DuotonePosterize](Stylize/DuotonePosterize.glsl) — Posterizes luminance and maps it between two selected colors.
- [FilmLook](Stylize/FilmLook.glsl) — Combines faded contrast, warm tint, animated grain, flicker, and vignette into a compact film treatment.
- [GlowExtract](Stylize/GlowExtract.glsl) — Extracts bright pixels, softens them radially, and optionally adds the glow over the source.
- [Grain](Stylize/Grain.glsl) — Adds scalable monochrome or colored procedural grain with optional temporal motion.
- [Halftone](Stylize/Halftone.glsl) — Converts luminance into a rotatable grid of dots, lines, or square halftone cells.
- [InnerShadow](Stylize/InnerShadow.glsl) — Shades the inside of source alpha edges with an offset, softened color.
- [Overflow](Stylize/Overflow.glsl)
- [PixelStretch](Stylize/PixelStretch.glsl) — Extends one source row or column from a chosen position to an image edge.
- [Pixelate](Stylize/Pixelate.glsl) — Divides the image into rectangular cells and samples one color per cell.
- [QuantizeColor](Stylize/QuantizeColor.glsl) — Reduces RGB channels to independent level counts with optional noise dithering.
- [RGBSplit](Stylize/RGBSplit.glsl) — Offsets red and blue channels independently for graphic RGB separation.
- [Scanlines](Stylize/Scanlines.glsl) — Overlays animated horizontal scanlines with optional display flicker.
- [Vignette](Stylize/Vignette.glsl) — Darkens or brightens image edges using a soft adjustable elliptical mask.
- [preGlow](Stylize/preGlow.glsl)
- [Feedback](Temporal/Feedback.glsl) — Recursive image feedback with fading, aspect-correct zoom, rotation, translation, and optional inversion of the previous output. Defaults pass the source through unchanged. History is automatic; connect only a source image. Feedback advances once per render, so speed and decay depend on rendering cadence.
- [HistoryScan](Temporal/HistoryScan.glsl) — Builds a slit-scan history by shifting the previous output and inserting a row or column from the current source on every render.
- [Test](Test.glsl)
- [BulgePinch](Transform%20and%20distortion/BulgePinch.glsl) — Produces a radial bulge for positive values and pinch for negative values.
- [ChromaticAberration](Transform%20and%20distortion/ChromaticAberration.glsl) — Separates red and blue samples linearly or radially for lens-like color fringing.
- [CornerPin](Transform%20and%20distortion/CornerPin.glsl) — Bilinearly maps the output rectangle through four configurable source corners.
- [CropFeather](Transform%20and%20distortion/CropFeather.glsl) — Crops each image edge independently and feathers the resulting alpha boundary.
- [DiagonalBend](Transform%20and%20distortion/DiagonalBend.glsl) — Bends one side of a crease running between normalized positions on the top and bottom image edges.
- [DisplacementMap](Transform%20and%20distortion/DisplacementMap.glsl) — Offsets source sampling coordinates using red and green channels from a second texture.
- [Flip&Rotate](Transform%20and%20distortion/Flip%26Rotate.glsl) — Flips the complete source on either axis, then optionally rotates it 90 degrees clockwise. Rotation swaps output width and height without stretching or cropping. Preserves every source texel, including alpha. All controls off is identity.
- [Kaleidoscope](Transform%20and%20distortion/Kaleidoscope.glsl) — Folds polar image sectors into a centered kaleidoscopic repetition.
- [LensDistortion](Transform%20and%20distortion/LensDistortion.glsl) — Applies barrel or pincushion lens distortion with optional radial color separation.
- [Mirror](Transform%20and%20distortion/Mirror.glsl) — Reflects one side of an image across a vertical, horizontal, or diagonal axis.
- [Ripple](Transform%20and%20distortion/Ripple.glsl) — Sends concentric animated waves outward from a configurable center.
- [TextureOffset](Transform%20and%20distortion/TextureOffset.glsl) — Moves the source texture horizontally and vertically, wrapping pixels across opposite edges.
- [TileOffset](Transform%20and%20distortion/TileOffset.glsl) — Repeats, offsets, and optionally alternates mirrored image tiles.
- [Transform2D](Transform%20and%20distortion/Transform2D.glsl) — Applies an inverse-sampled two-dimensional transform inside the source canvas.
- [Twirl](Transform%20and%20distortion/Twirl.glsl) — Rotates pixels progressively around a center to create a twirl distortion.
- [VectorWarp](Transform%20and%20distortion/VectorWarp.glsl) — Displaces source pixels using red and green vectors from a second texture.
- [WaveWarp](Transform%20and%20distortion/WaveWarp.glsl) — Displaces image coordinates with independent horizontal and vertical sine waves.
- [BurnLightTransition](Transitions/BurnLightTransition.glsl) — Dissolves into a second texture through noise with a bright colored burn front.
- [DisplacementTransition](Transitions/DisplacementTransition.glsl) — Crossfades two textures while a map pushes them in opposite directions.
- [IrisTransition](Transitions/IrisTransition.glsl) — Reveals a second texture through an expanding circular or rectangular iris.
- [LinearWipe](Transitions/LinearWipe.glsl) — Reveals a second texture using an angle-controlled linear transition.
- [LumaDissolve](Transitions/LumaDissolve.glsl) — Reveals a second texture according to a luminance map with an optional colored burn edge.
- [NoiseDissolve](Transitions/NoiseDissolve.glsl) — Reveals a second texture through scalable procedural noise with an optional colored edge.
- [PixelSortTransition](Transitions/PixelSortTransition.glsl) — Creates a pixel-sort-inspired transition using luminance-gated horizontal streaks.
- [RGBSplitTransition](Transitions/RGBSplitTransition.glsl) — Crossfades two textures while their red and blue channels separate around the midpoint.
- [RadialWipe](Transitions/RadialWipe.glsl) — Reveals a second texture around a configurable center like a clock wipe.
- [metaballs](metaballs.glsl)
<!-- oceanode-shaders:end -->
