//SeedMode:2:0:3, Seed:1:0:65535, Pause:bool, Every:1:1:60, ProcessInput:bool, Inject:0:0:1, Memory:0.1:0:1, Blend:0.32:0:1, FilterA:1:0:21, RadiusA:7:1:16, AmountA:0.4:0:4, ZoomA:1.006:0.5:2, RotationA:0.25:-180:180, FilterB:0:0:21, RadiusB:1:1:16, AmountB:1:0:4, ZoomB:0.989:0.5:2, RotationB:45.25:-180:180, Radial:0:-64:64, Curve:0:0:3, Border:0:0:2, Nearest:bool, Shape:0:0:2, Threshold:0.1:0:1, Kernel:texture, Gain:1:0:3, Bias:0:-1:1, Gamma:1:0.05:4, Invert:bool, Hue:0:-180:180, Saturation:1:0:3, SatBias:0:-1:1, Swap:0:0:5, Channels:texture, Paint:bool, BrushX:0.5:0:1, BrushY:0.5:0:1, BrushRadius:12:0:512, Thickness:-1:-1:64, Ink:color:1:1:1:1
// @description Two filtered views of the last output feed a shared colour stage. Connect any texture for size, leave Draw On Event off and press Clear to reseed. Inspired by MorphogenCV.
// @param SeedMode: On Clear use 0 input, 1 colour noise, 2 grey noise or 3 black. Noise and black are opaque.
// @param Seed: Whole-number noise key. Change it and press Clear for a different starting pattern.
// @param Pause: Hold the last output, including alpha. Clear still initializes the canvas.
// @param Every: Advance on application frames divisible by this integer. Use 1 for event-driven patches.
// @param ProcessInput: Filter the current input directly instead of starting an internal loop. Use for chaining stages with Texture Feedback Delay.
// @param Inject: Mix live input into each completed iteration. One replaces the result with the input.
// @param Memory: Mix back the untransformed previous frame. One holds it before injection and painting.
// @param Blend: Branch B weight. Zero runs only A and one runs only B.
// @param FilterA: 0 transform only, 1 cells, 2 Gaussian, 3 box, 4 median, 5 bilateral, 6 sharpen, 7 absolute Laplacian, 8 Sobel edges.
// @param FilterB: Same options on both branches. 9 erode, 10 dilate, 11 open, 12 close, 13 gradient, 14 top hat, 15 black hat, 16 pixelate, 17 custom kernel, 18 local contrast, 19 local Wiener deblur, 20 local equalization, 21 thin edges.
// @param RadiusA: Cell surround distance, tap spacing or block size in pixels. Morphology radius caps at 5, or 2 for open, close and hats.
// @param RadiusB: Independent distance for the second branch.
// @param AmountA: Cell inhibition or sharpening strength. Otherwise mixes in the filter, up to one.
// @param AmountB: Same strength control for branch B.
// @param ZoomA: Per-step scale around the centre. Above one expands.
// @param ZoomB: Independent scale for branch B.
// @param RotationA: Degrees per step in texture coordinates.
// @param RotationB: Try 45, 60 or 90 degrees relative to A for rotational symmetry.
// @param Radial: Signed outward displacement in pixels.
// @param Curve: Radial profile, 0 linear rising, 1 linear falling, 2 cosine rising, 3 cosine falling.
// @param Border: 0 black, 1 clamp, 2 repeat.
// @param Nearest: Use nearest sampling instead of bilinear for transforms.
// @param Shape: Morphology footprint, 0 square, 1 cross, 2 disk.
// @param Threshold: Colour sigma for bilateral, minimum detail for sharpen, edge cutoff, minimum range for local contrast or noise-to-signal power ratio for deblur.
// @param Kernel: Optional 3x3 texture of signed red weights for filter 17. Defaults to identity.
// @param Gain: RGB multiplier after mixing.
// @param Bias: RGB offset after gain.
// @param Gamma: RGB exponent. Below one lightens shadows.
// @param Invert: Negate RGB before HSV controls.
// @param Hue: Hue step in OpenCV units. 180 equals one full turn.
// @param Saturation: HSV saturation multiplier.
// @param SatBias: Offset after saturation gain.
// @param Swap: Output order, 0 RGB, 1 RBG, 2 GRB, 3 GBR, 4 BRG, 5 BGR.
// @param Channels: Optional 3x3 red weights after swap. Rows specify the contributions to R, G and B respectively.
// @param Paint: Draw into the loop after injection. Turn off to release the mark.
// @param BrushX: Normalized horizontal centre.
// @param BrushY: Normalized vertical centre in texture coordinates.
// @param BrushRadius: Circle radius in pixels.
// @param Thickness: Negative fills the disk. Otherwise sets ring width in pixels.
// @param Ink: Brush colour and opacity.
#version 410

uniform sampler2D tSource;
uniform sampler2D tPreviousOutput;
uniform int tPreviousOutputConnected;
uniform vec2 uResolution;
uniform int uFrame;
uniform float SeedMode;
uniform float Seed;
uniform bool Pause;
uniform float Every;
uniform bool ProcessInput;
uniform float Inject; uniform sampler2D InjectTex; uniform int InjectTexConnected;
uniform float Memory; uniform sampler2D MemoryTex; uniform int MemoryTexConnected;
uniform float Blend; uniform sampler2D BlendTex; uniform int BlendTexConnected;
uniform float FilterA;
uniform float RadiusA;
uniform float AmountA; uniform sampler2D AmountATex; uniform int AmountATexConnected;
uniform float ZoomA; uniform sampler2D ZoomATex; uniform int ZoomATexConnected;
uniform float RotationA; uniform sampler2D RotationATex; uniform int RotationATexConnected;
uniform float FilterB;
uniform float RadiusB;
uniform float AmountB; uniform sampler2D AmountBTex; uniform int AmountBTexConnected;
uniform float ZoomB; uniform sampler2D ZoomBTex; uniform int ZoomBTexConnected;
uniform float RotationB; uniform sampler2D RotationBTex; uniform int RotationBTexConnected;
uniform float Radial; uniform sampler2D RadialTex; uniform int RadialTexConnected;
uniform float Curve;
uniform float Border;
uniform bool Nearest;
uniform float Shape;
uniform float Threshold;
uniform sampler2D Kernel; uniform int KernelConnected;
uniform float Gain; uniform sampler2D GainTex; uniform int GainTexConnected;
uniform float Bias;
uniform float Gamma;
uniform bool Invert;
uniform float Hue; uniform sampler2D HueTex; uniform int HueTexConnected;
uniform float Saturation;
uniform float SatBias;
uniform float Swap;
uniform sampler2D Channels; uniform int ChannelsConnected;
uniform bool Paint;
uniform float BrushX;
uniform float BrushY;
uniform float BrushRadius;
uniform float Thickness;
uniform vec4 Ink;
out vec4 out_color;

const float PI = 3.14159265359;
const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);

float control(sampler2D map, int connected, float value, float lo, float hi)
{
    if(connected == 0) return clamp(value, lo, hi);
    return mix(lo, hi, clamp(textureLod(map, gl_FragCoord.xy / uResolution, 0.0).r, 0.0, 1.0));
}

vec4 initial(vec4 source)
{
    int mode = int(round(SeedMode));
    if(mode == 0) return source;
    if(mode == 3) return vec4(0, 0, 0, 1);
    // Integer noise keeps resets independent of time and render cadence.
    uvec3 h = uvec3(gl_FragCoord.xy, round(Seed));
    h = h * 1664525u + 1013904223u;
    for(int i = 0; i < 2; ++i){
        h.x += h.y * h.z;
        h.y += h.z * h.x;
        h.z += h.x * h.y;
        h ^= h >> 16u;
    }
    vec3 n = vec3(h >> 8u) / 16777215.0;
    return vec4(mode == 2 ? n.rrr : n, 1.0);
}

// Coordinates here are in pixels with integer texel centres. Both inputs
// match the canvas, and the host's feedback textures are nearest-filtered.
vec3 fetchPixel(ivec2 p)
{
    ivec2 size = ivec2(uResolution);
    if(any(lessThan(p, ivec2(0))) || any(greaterThanEqual(p, size))){
        if(Border < 0.5) return vec3(0);
        if(Border < 1.5) p = clamp(p, ivec2(0), size - 1);
        else p = ivec2(mod(vec2(p), uResolution));
    }
    return ProcessInput ? texelFetch(tSource, p, 0).rgb : texelFetch(tPreviousOutput, p, 0).rgb;
}

vec3 atPixel(vec2 p)
{
    if(Nearest) return fetchPixel(ivec2(floor(p + 0.5)));
    ivec2 i = ivec2(floor(p));
    vec2 f = fract(p);
    return mix(mix(fetchPixel(i), fetchPixel(i + ivec2(1,0)), f.x),
               mix(fetchPixel(i + ivec2(0,1)), fetchPixel(i + ivec2(1,1)), f.x), f.y);
}

vec2 remap(vec2 d)
{
    float amplitude = control(RadialTex, RadialTexConnected, Radial, -64.0, 64.0);
    float r = length(d);
    if(amplitude == 0.0 || r == 0.0) return d;
    float t = clamp(2.0 * r / length(uResolution), 0.0, 1.0);
    int curve = int(round(Curve));
    if(curve >= 2) t = 0.5 - 0.5 * cos(PI * t);
    if(curve == 1 || curve == 3) t = 1.0 - t;
    return d * (1.0 - amplitude * t / r);
}

vec3 blockMean(vec2 p, int side)
{
    ivec2 origin = ivec2(floor((p + 0.5) / float(side))) * side;
    vec3 sum = vec3(0);
    for(int y = 0; y < side; ++y)
        for(int x = 0; x < side; ++x)
            sum += fetchPixel(origin + ivec2(x,y));
    return sum / float(side * side);
}

bool inShape(ivec2 offset, int radius, int shape)
{
    if(shape == 1) return offset.x == 0 || offset.y == 0;
    if(shape == 2) return dot(vec2(offset), vec2(offset)) <= float(radius * radius);
    return true;
}

vec3 morphology(vec2 p, vec3 centre, int mode, int radius)
{
    int shape = int(round(Shape));
    bool compound = mode == 11 || mode == 12 || mode >= 14;
    bool opening = mode == 11 || mode == 14;
    vec3 low = vec3(1), high = vec3(0);
    for(int y = -radius; y <= radius; ++y){
        for(int x = -radius; x <= radius; ++x){
            if(!inShape(ivec2(x,y), radius, shape)) continue;
            vec2 q = p + vec2(x,y);
            vec3 v;
            if(compound){
                // Fuse the two extrema passes without a second framebuffer.
                v = opening ? vec3(1) : vec3(0);
                for(int j = -radius; j <= radius; ++j){
                    for(int i = -radius; i <= radius; ++i){
                        if(!inShape(ivec2(i,j), radius, shape)) continue;
                        vec3 tap = atPixel(q + vec2(i,j));
                        v = opening ? min(v, tap) : max(v, tap);
                    }
                }
            }else v = atPixel(q);
            low = min(low, v);
            high = max(high, v);
        }
    }
    if(mode == 13) return high - low;
    if(mode == 14) return centre - high;
    if(mode == 15) return low - centre;
    return mode == 9 || mode == 12 ? low : high;
}

vec3 localEqualize(vec2 p, vec3 c, float spacing)
{
    // Evaluate the 5x5 cumulative histogram only at the centre colour.
    vec3 count = vec3(0), lowest = c, atLowest = vec3(0);
    for(int y = -2; y <= 2; ++y){
        for(int x = -2; x <= 2; ++x){
            vec3 v = atPixel(p + spacing * vec2(x,y));
            count += step(v, c);
            atLowest = mix(atLowest, vec3(0), lessThan(v, lowest)) + step(v, lowest);
            lowest = min(lowest, v);
        }
    }
    vec3 span = 25.0 - atLowest;
    return mix(c, (count - atLowest) / max(span, vec3(1)), greaterThan(span, vec3(0)));
}

vec2 sobel(vec3 tap[9])
{
    float x = dot(tap[2] + 2.0*tap[5] + tap[8] - tap[0] - 2.0*tap[3] - tap[6], LUMA);
    float y = dot(tap[6] + 2.0*tap[7] + tap[8] - tap[0] - 2.0*tap[1] - tap[2], LUMA);
    return vec2(x,y);
}

float gradientAt(vec2 p, float spacing)
{
    vec3 taps[9];
    for(int k = 0; k < 9; ++k)
        taps[k] = atPixel(p + vec2(k % 3 - 1, k / 3 - 1) * spacing);
    return length(sobel(taps));
}

// Non-maximum suppression and one-hop weak-edge linking. Full hysteresis
// would need propagation along the edge beyond this fragment's neighbourhood.
float thinEdge(vec2 p, vec2 gradient, float spacing)
{
    float g = length(gradient);
    if(g <= Threshold * 0.4) return 0.0;
    vec2 n = gradient * (spacing / g);
    if(g <= gradientAt(p - n, spacing) || g < gradientAt(p + n, spacing)) return 0.0;
    if(g > Threshold) return 1.0;
    vec2 tangent = vec2(-n.y, n.x);
    return max(gradientAt(p - tangent, spacing), gradientAt(p + tangent, spacing)) > Threshold ? 1.0 : 0.0;
}

vec3 filtered(vec2 p, int mode, float radius, float amount)
{
    vec3 c = atPixel(p);
    if(mode == 0 || amount <= 0.0) return c;
    float wet = min(amount, 1.0);
    if(mode == 16) return mix(c, blockMean(p, int(round(radius))), wet);
    if(mode == 20) return mix(c, localEqualize(p, c, radius), wet);
    if(mode >= 9 && mode <= 15){
        bool compound = mode == 11 || mode == 12 || mode >= 14;
        int r = min(int(round(radius)), compound ? 2 : 5);
        return mix(c, morphology(p, c, mode, r), wet);
    }

    vec3 tap[9];
    float spacing = mode == 1 ? 1.0 : radius;
    for(int k = 0; k < 9; ++k)
        tap[k] = k == 4 ? c : atPixel(p + vec2(k % 3 - 1, k / 3 - 1) * spacing);
    vec3 sides = tap[1] + tap[3] + tap[5] + tap[7];
    vec3 corners = tap[0] + tap[2] + tap[6] + tap[8];
    vec3 blur = (4.0 * c + 2.0 * sides + corners) / 16.0;
    vec3 result = c;
    if(mode == 1){
        // Local smoothing with a wider inhibitory surround sustains features
        // at a finite scale instead of amplifying single-pixel noise.
        vec3 surround = vec3(0);
        for(int k = 0; k < 8; ++k){
            float a = float(k) * PI / 4.0;
            surround += atPixel(p + radius * vec2(cos(a), sin(a)));
        }
        return blur + amount * (blur - surround * 0.125);
    }else if(mode == 2) result = blur;
    else if(mode == 3) result = (c + sides + corners) / 9.0;
    else if(mode == 4){
        // Partial selection sort, independently in each colour channel.
        for(int i = 0; i < 5; ++i){
            for(int j = i + 1; j < 9; ++j){
                vec3 a = tap[i];
                tap[i] = min(a, tap[j]);
                tap[j] = max(a, tap[j]);
            }
        }
        result = tap[4];
    }else if(mode == 5){
        float weight = 0.0;
        vec3 sum = vec3(0);
        for(int k = 0; k < 9; ++k){
            vec3 delta = tap[k] - c;
            float w = (k == 4 ? 4.0 : (k % 2 == 1 ? 2.0 : 1.0))
                      * exp(-dot(delta, delta) / max(2.0 * Threshold * Threshold, 1e-6));
            sum += w * tap[k];
            weight += w;
        }
        result = sum / weight;
    }else if(mode == 6){
        return c + amount * (c - blur) * step(vec3(Threshold), abs(c - blur));
    }else if(mode == 7) result = abs(sides - 4.0 * c);
    else if(mode == 8) result = vec3(length(sobel(tap)) > Threshold ? 1.0 : 0.0);
    else if(mode == 17 && KernelConnected != 0 && all(equal(textureSize(Kernel,0), ivec2(3)))){
        result = vec3(0);
        for(int k = 0; k < 9; ++k)
            result += tap[k] * texelFetch(Kernel, ivec2(k % 3, k / 3), 0).r;
    }else if(mode == 18){
        vec3 low = c, high = c;
        for(int k = 0; k < 9; ++k){
            low = min(low, tap[k]);
            high = max(high, tap[k]);
        }
        vec3 span = high - low;
        result = mix(c, (c - low) / max(span, vec3(1e-6)), greaterThan(span, vec3(Threshold)));
    }else if(mode == 19){
        // The separable [1 2 1]/4 blur on a periodic 3x3 patch has DFT
        // values 1, 1/4 and 1/16. Normalize Wiener gains to preserve DC.
        vec2 h = vec2(0.25, 0.0625);
        vec2 w = h * (1.0 + Threshold) / (h*h + Threshold);
        result = ((c + sides + corners) + w.x * (4.0*c + sides - 2.0*corners)
                  + w.y * (4.0*c - 2.0*sides + corners)) / 9.0;
    }else if(mode == 21) result = vec3(thinEdge(p, sobel(tap), radius));
    return mix(c, result, wet);
}

vec3 branch(vec2 d, float rotation, float zoom, float mode, float radius, float amount)
{
    float a = radians(rotation);
    vec2 p = mat2(cos(a), -sin(a), sin(a), cos(a)) * d / zoom + 0.5 * (uResolution - 1.0);
    return clamp(filtered(p, int(round(mode)), clamp(radius, 1.0, 16.0), amount), 0.0, 1.0);
}

vec3 colour(vec3 rgb)
{
    float gain = control(GainTex, GainTexConnected, Gain, 0.0, 3.0);
    rgb = clamp(rgb * gain + Bias, 0.0, 1.0);
    if(Gamma != 1.0) rgb = pow(rgb, vec3(max(Gamma, 0.05)));
    if(Invert) rgb = 1.0 - rgb;
    float hue = control(HueTex, HueTexConnected, Hue, -180.0, 180.0);
    if(hue != 0.0 || Saturation != 1.0 || SatBias != 0.0){
        float v = max(rgb.r, max(rgb.g, rgb.b));
        float range = v - min(rgb.r, min(rgb.g, rgb.b));
        float h = 0.0;
        if(range > 0.0){
            if(v == rgb.r) h = (rgb.g - rgb.b) / range;
            else if(v == rgb.g) h = 2.0 + (rgb.b - rgb.r) / range;
            else h = 4.0 + (rgb.r - rgb.g) / range;
        }
        float s = clamp(range / max(v, 1e-6) * Saturation + SatBias, 0.0, 1.0);
        vec3 wheel = abs(mod(h + hue / 30.0 + vec3(0,4,2), 6.0) - 3.0);
        rgb = v * mix(vec3(1), clamp(wheel - 1.0, 0.0, 1.0), s);
    }
    int order = int(round(Swap));
    if(order == 1) rgb = rgb.rbg;
    if(order == 2) rgb = rgb.grb;
    if(order == 3) rgb = rgb.gbr;
    if(order == 4) rgb = rgb.brg;
    if(order == 5) rgb = rgb.bgr;
    if(ChannelsConnected != 0 && all(equal(textureSize(Channels,0), ivec2(3)))){
        vec3 mixed = vec3(0);
        for(int y = 0; y < 3; ++y)
            for(int x = 0; x < 3; ++x)
                mixed[y] += rgb[x] * texelFetch(Channels, ivec2(x,y), 0).r;
        rgb = clamp(mixed, 0.0, 1.0);
    }
    return rgb;
}

void main()
{
    ivec2 pixel = ivec2(gl_FragCoord.xy);
    vec4 source = texelFetch(tSource, pixel, 0);
    if(!ProcessInput && tPreviousOutputConnected == 0){
        out_color = initial(source);
    }else{
        if(tPreviousOutputConnected != 0 && (Pause || uFrame % max(int(round(Every)), 1) != 0)){
            out_color = texelFetch(tPreviousOutput, pixel, 0);
            return;
        }
        vec4 base = ProcessInput ? source : texelFetch(tPreviousOutput, pixel, 0);
        vec2 d = remap(gl_FragCoord.xy - 0.5 * uResolution);
        float blend = control(BlendTex, BlendTexConnected, Blend, 0.0, 1.0);
        vec3 a = vec3(0), b = vec3(0);
        if(blend < 1.0)
            a = branch(d, control(RotationATex, RotationATexConnected, RotationA, -180.0, 180.0),
                       control(ZoomATex, ZoomATexConnected, ZoomA, 0.5, 2.0), FilterA, RadiusA,
                       control(AmountATex, AmountATexConnected, AmountA, 0.0, 4.0));
        if(blend > 0.0)
            b = branch(d, control(RotationBTex, RotationBTexConnected, RotationB, -180.0, 180.0),
                       control(ZoomBTex, ZoomBTexConnected, ZoomB, 0.5, 2.0), FilterB, RadiusB,
                       control(AmountBTex, AmountBTexConnected, AmountB, 0.0, 4.0));
        vec3 rgb = colour(mix(a, b, blend));
        float memory = control(MemoryTex, MemoryTexConnected, Memory, 0.0, 1.0);
        float inject = control(InjectTex, InjectTexConnected, Inject, 0.0, 1.0);
        out_color = mix(vec4(mix(rgb, base.rgb, memory), base.a), source, inject);
    }
    if(Paint){
        float r = length(gl_FragCoord.xy - vec2(BrushX, BrushY) * uResolution);
        float edge = r - BrushRadius;
        if(Thickness >= 0.0) edge = abs(edge) - Thickness * 0.5;
        out_color = mix(out_color, vec4(Ink.rgb, 1), Ink.a * clamp(0.5 - edge, 0.0, 1.0));
    }
}
