#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
  mat4 qt_Matrix;
  float qt_Opacity;
  vec2 size;
  float phase;
  float renderedScene;
  float previousScene;
  float morph;
  float emphasis;
  float reducedMotion;
  vec4 accent;
  vec4 danger;
  vec4 foreground;
  vec4 muted;
};

uint mixBits(uint v) {
  v ^= v >> 16;
  v *= 0x85ebca6bu;
  v ^= v >> 13;
  v *= 0xc2b2ae35u;
  return v ^ (v >> 16);
}

float hash(uvec2 p, uint salt) {
  return float(mixBits(mixBits(p.x) ^ mixBits(p.y + 0x9e3779b9u) ^ mixBits(salt)) >> 8) / 16777216.0;
}

float disk(vec2 p, vec2 center, float radius) {
  return 1.0 - smoothstep(radius - 0.015, radius + 0.015, length(p - center));
}

float ring(vec2 p, vec2 center, float radius, float thickness) {
  return 1.0 - smoothstep(thickness, thickness + 0.016, abs(length(p - center) - radius));
}

float segment(vec2 p, vec2 a, vec2 b, float radius) {
  vec2 ab = b - a;
  float t = clamp(dot(p - a, ab) / max(dot(ab, ab), 0.00001), 0.0, 1.0);
  return 1.0 - smoothstep(radius, radius + 0.015, length(p - a - ab * t));
}

float roundBox(vec2 p, vec2 center, vec2 halfSize, float radius) {
  vec2 q = abs(p - center) - halfSize;
  float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
  return 1.0 - smoothstep(-0.008, 0.015, d);
}

// Returns vec2(shapeIntensity, accentWeight) for scene id 0..6:
// 0 lock, 1 screensaver, 2 suspend, 3 hibernate, 4 logout, 5 reboot, 6 shutdown.
vec2 evalScene(float id, vec2 p, float t) {
  float shape = 0.0;
  float accentMix = 0.0;

  if (id < 0.5) {
    // 0: Lock — sculptural padlock with rounded arch shackle and keyhole
    float bob = max(0.0, sin(t * 1.4)) * 0.018 * (1.0 - reducedMotion);
    vec2 sp = vec2(p.x, p.y + 0.085 + bob);
    float arch = sp.y <= 0.005 ? ring(sp, vec2(0.0), 0.125, 0.024) : 0.0;
    float legL = segment(p, vec2(-0.125, -0.085 - bob), vec2(-0.125, 0.015), 0.024);
    float legR = segment(p, vec2(0.125, -0.085 - bob), vec2(0.125, 0.015), 0.024);
    float shackle = max(arch, max(legL, legR));

    float body = roundBox(p, vec2(0.0, 0.125), vec2(0.165, 0.115), 0.042);
    float khTop = disk(p, vec2(0.0, 0.105), 0.036);
    float khSlit = segment(p, vec2(0.0, 0.115), vec2(0.0, 0.18), 0.016);
    float keyhole = max(khTop, khSlit);
    float solidBody = body * (1.0 - keyhole * 0.92);
    float khRim = ring(p, vec2(0.0, 0.105), 0.048, 0.012) * body;

    shape = max(solidBody, shackle * (1.0 - body * 0.85));
    accentMix = clamp(shackle * 0.88 + khRim * 0.95, 0.0, 1.0);
  } else if (id < 1.5) {
    // 1: Screensaver — flowing double wave ribbon + twinkling 4-point stars
    float w1 = sin(p.x * 4.4 - t * 0.95) * 0.11 + cos(p.x * 2.1 + t * 0.5) * 0.05;
    float w2 = sin(p.x * 3.3 + t * 0.72 + 1.4) * 0.09 - 0.05;
    float envX = 1.0 - smoothstep(0.28, 0.72, abs(p.x));
    float ribbon1 = (1.0 - smoothstep(0.012, 0.058, abs(p.y - w1))) * envX;
    float ribbon2 = (1.0 - smoothstep(0.010, 0.048, abs(p.y - w2))) * envX * 0.62;
    shape = max(ribbon1, ribbon2);
    accentMix = ribbon1 * 0.85;

    vec2 stars[7];
    stars[0] = vec2(-0.42, -0.17);
    stars[1] = vec2(-0.18, -0.21);
    stars[2] = vec2(0.06, -0.16);
    stars[3] = vec2(0.34, -0.19);
    stars[4] = vec2(-0.30, 0.19);
    stars[5] = vec2(0.18, 0.18);
    stars[6] = vec2(0.46, 0.09);
    for (int i = 0; i < 7; i++) {
      float fi = float(i);
      vec2 sp = stars[i] + vec2(sin(t * 0.35 + fi * 1.9) * 0.02, cos(t * 0.42 + fi * 2.3) * 0.018);
      float pulse = 0.55 + 0.45 * sin(t * 1.5 + fi * 1.7);
      float sz = 0.026 + 0.012 * pulse;
      float gleam = max(
        segment(p, sp - vec2(sz, 0.0), sp + vec2(sz, 0.0), 0.005),
        segment(p, sp - vec2(0.0, sz), sp + vec2(0.0, sz), 0.005)
      ) * pulse;
      if (gleam > shape) {
        shape = gleam;
        accentMix = max(accentMix, 0.45);
      }
    }
  } else if (id < 2.5) {
    // 2: Suspend — crescent moon + rising sleep wisps
    float bob = sin(t * 0.85) * 0.012 * (1.0 - reducedMotion);
    vec2 m = vec2(-0.07, 0.005 + bob);
    float moon = disk(p, m, 0.23) * (1.0 - disk(p, m + vec2(0.115, -0.055), 0.185));
    shape = moon;
    accentMix = moon * 0.72;

    for (int i = 0; i < 3; i++) {
      float fi = float(i);
      float cyc = fract(t * 0.22 + fi * 0.333);
      float fade = smoothstep(0.0, 0.18, cyc) * (1.0 - smoothstep(0.68, 1.0, cyc));
      vec2 zc = vec2(0.17 + fi * 0.09 + sin(cyc * 4.5 + fi) * 0.025, 0.12 - cyc * 0.34);
      float s = 0.024 + cyc * 0.018;
      float z1 = segment(p, zc + vec2(-s, -s), zc + vec2(s, -s), 0.007);
      float z2 = segment(p, zc + vec2(s, -s), zc + vec2(-s, s), 0.007);
      float z3 = segment(p, zc + vec2(-s, s), zc + vec2(s, s), 0.007);
      float zg = max(z1, max(z2, z3)) * fade * 0.85;
      shape = max(shape, zg);
      accentMix = max(accentMix, zg * 0.35);
    }

    vec2 st = vec2(-0.35, -0.14);
    float gleam = max(
      segment(p, st - vec2(0.022, 0.0), st + vec2(0.022, 0.0), 0.005),
      segment(p, st - vec2(0.0, 0.022), st + vec2(0.0, 0.022), 0.005)
    ) * (0.55 + 0.35 * sin(t * 1.2));
    shape = max(shape, gleam);
  } else if (id < 3.5) {
    // 3: Hibernate — 6-fold crystalline snowflake
    float rot = t * 0.14 * (1.0 - reducedMotion);
    float cr = cos(rot), sr = sin(rot);
    vec2 rp = vec2(p.x * cr - p.y * sr, p.x * sr + p.y * cr);
    float breathe = 1.0 + sin(t * 1.1) * 0.03 * (1.0 - reducedMotion);

    float crystal = ring(rp, vec2(0.0), 0.072 * breathe, 0.015);
    float tips = 0.0;
    for (int k = 0; k < 6; k++) {
      float a = float(k) * 1.04719755;
      float ca = cos(a), sa = sin(a);
      vec2 uv = vec2(rp.x * ca + rp.y * sa, abs(-rp.x * sa + rp.y * ca));
      float arm = segment(uv, vec2(0.06 * breathe, 0.0), vec2(0.255 * breathe, 0.0), 0.014);
      float b1 = segment(uv, vec2(0.14 * breathe, 0.0), vec2(0.205 * breathe, 0.062 * breathe), 0.011);
      float b2 = segment(uv, vec2(0.20 * breathe, 0.0), vec2(0.245 * breathe, 0.042 * breathe), 0.010);
      float tip = disk(uv, vec2(0.265 * breathe, 0.0), 0.018);
      crystal = max(crystal, max(arm, max(b1, b2)));
      tips = max(tips, max(tip, b2 * 0.8));
    }
    shape = max(crystal, tips);
    accentMix = clamp(tips * 0.9 + ring(rp, vec2(0.0), 0.072 * breathe, 0.016) * 0.7, 0.0, 1.0);
  } else if (id < 4.5) {
    // 4: Logout — clean doorway portal + gliding exit arrow
    float dTop = segment(p, vec2(-0.22, -0.21), vec2(-0.02, -0.21), 0.020);
    float dBot = segment(p, vec2(-0.22, 0.21), vec2(-0.02, 0.21), 0.020);
    float dLeft = segment(p, vec2(-0.22, -0.21), vec2(-0.22, 0.21), 0.020);
    float dTopTick = segment(p, vec2(-0.02, -0.21), vec2(-0.02, -0.13), 0.018);
    float dBotTick = segment(p, vec2(-0.02, 0.21), vec2(-0.02, 0.13), 0.018);
    float door = max(max(dTop, dBot), max(dLeft, max(dTopTick, dBotTick)));

    float slide = sin(t * 1.45) * 0.038 * (1.0 - reducedMotion);
    float ax0 = -0.08 + slide;
    float ax1 = 0.25 + slide;
    float shaft = segment(p, vec2(ax0, 0.0), vec2(ax1, 0.0), 0.020);
    float head1 = segment(p, vec2(ax1, 0.0), vec2(ax1 - 0.095, -0.095), 0.020);
    float head2 = segment(p, vec2(ax1, 0.0), vec2(ax1 - 0.095, 0.095), 0.020);
    float arrow = max(shaft, max(head1, head2));

    shape = max(door * 0.88, arrow);
    accentMix = arrow * 0.92;
  } else if (id < 5.5) {
    // 5: Reboot — rotating cycle ring with tangent arrowhead + comet highlight
    float rot = t * 0.75 * (1.0 - reducedMotion);
    float cr = cos(-rot), sr = sin(-rot);
    vec2 rp = vec2(p.x * cr - p.y * sr, p.x * sr + p.y * cr);

    float ang = atan(rp.y, rp.x);
    bool inGap = (ang > -0.55 && ang < 0.28);
    float arc = inGap ? 0.0 : ring(rp, vec2(0.0), 0.205, 0.024);

    float tipAng = -0.55;
    vec2 tip = vec2(cos(tipAng), sin(tipAng)) * 0.205;
    vec2 tangent = vec2(-sin(tipAng), cos(tipAng));
    vec2 normal = vec2(cos(tipAng), sin(tipAng));
    vec2 b1 = tip - tangent * 0.095 + normal * 0.055;
    vec2 b2 = tip - tangent * 0.095 - normal * 0.055;
    float arrowHead = max(segment(rp, tip, b1, 0.022), segment(rp, tip, b2, 0.022));

    float trailAng = mod(tipAng - ang + 6.2831853, 6.2831853);
    float comet = 0.44 + 0.56 * (1.0 - smoothstep(0.0, 5.18, trailAng));

    shape = max(arc * comet, arrowHead);
    accentMix = clamp(arrowHead * 0.96 + arc * (1.0 - smoothstep(0.0, 3.6, trailAng)) * 0.85, 0.0, 1.0);
  } else {
    // 6: Shutdown — IEC power symbol + meditative contracting pulse ring
    vec2 center = vec2(0.0, 0.015);
    vec2 q = p - center;
    float ang = atan(q.y, q.x);
    bool topGap = abs(ang + 1.5707963) < 0.46;
    float arc = topGap ? 0.0 : ring(p, center, 0.21, 0.025);
    float stem = segment(p, vec2(0.0, -0.265), vec2(0.0, -0.025), 0.025);
    float coreGlyph = max(arc, stem);

    float cyc = fract(t * 0.36);
    float rippleR = mix(0.46, 0.14, cyc);
    float rippleFade = smoothstep(0.0, 0.22, cyc) * (1.0 - smoothstep(0.65, 1.0, cyc));
    float ripple = ring(p, center, rippleR, 0.012) * rippleFade * mix(0.45, 0.62, emphasis) * (1.0 - reducedMotion);

    shape = max(coreGlyph, ripple);
    accentMix = clamp(coreGlyph * 0.9 + ripple, 0.0, 1.0);
  }

  return vec2(shape, accentMix);
}

vec3 tintForScene(float id) {
  return id >= 3.5 ? danger.rgb : accent.rgb;
}

void main() {
  vec2 uv = qt_TexCoord0;
  vec2 pixel = uv * size;
  vec2 site = floor(pixel / 3.0);
  vec2 local = mod(pixel, 3.0) - vec2(1.5);
  uvec2 id = uvec2(site);

  // Seamless feather inside every edge so no rectangular boundary ever appears.
  vec2 edge = min(pixel, size - pixel);
  vec2 feather = max(vec2(1.0), min(size * 0.24, vec2(52.0)));
  vec2 fade = smoothstep(vec2(0.0), feather, edge);
  float env = fade.x * fade.y;

  float scale = max(1.0, min(size.x * 0.42, size.y * 0.72));
  vec2 center = vec2(size.x * 0.5, size.y * 0.33);
  vec2 p = (site * 3.0 + vec2(1.5) - center) / scale;
  float dist = length(p);

  float t = reducedMotion > 0.5 ? 0.3 : phase;
  float m = clamp(morph, 0.0, 1.0);
  float ease = m * m * (3.0 - 2.0 * m);

  vec2 cur = evalScene(renderedScene, p, t);
  float shape = cur.x;
  float accentMix = cur.y;
  vec3 tint = tintForScene(renderedScene);

  if (ease < 0.999) {
    vec2 prev = evalScene(previousScene, p, t);
    shape = mix(prev.x, cur.x, ease);
    accentMix = mix(prev.y, cur.y, ease);
    tint = mix(tintForScene(previousScene), tint, ease);
  }

  float h71 = hash(id, 71u);
  float core = 1.0 - smoothstep(0.06, 0.52, dist);
  float radius = mix(0.56, 1.22, core * shape);
  float dotMask = 1.0 - smoothstep(radius, radius + 0.24, length(local));
  float coverage = 0.56 + core * 0.34;
  float clk = t * 1.45 + h71;
  uint f0 = uint(floor(clk));
  float blend = smoothstep(0.0, 1.0, fract(clk));
  float glyph = reducedMotion > 0.5 ? step(1.0 - coverage, hash(id, 3u))
    : mix(step(1.0 - coverage, hash(id, f0)), step(1.0 - coverage, hash(id, f0 + 1u)), blend);
  vec3 color = mix(foreground.rgb, tint, accentMix);
  float alpha = dotMask * glyph * shape * (0.72 + 0.22 * core);

  // Composite the stipple field under the shape so dots never pop at its edge.
  vec2 bgField = (site * 3.0 + vec2(1.5) - vec2(size.x * 0.5, size.y * 0.36)) /
    max(vec2(1.0), vec2(size.x * 0.48, size.y * 0.55));
  float bgEnv = 1.0 - smoothstep(0.18, 1.0, length(bgField));
  float bgRadius = mix(0.42, 0.95, bgEnv);
  float bgDot = 1.0 - smoothstep(bgRadius, bgRadius + 0.24, length(local));
  float bgCoverage = 0.08 + 0.34 * bgEnv;
  float bgClock = t * 0.55 + h71;
  uint bgFrame = uint(floor(bgClock)) + 17u;
  float bgBlend = smoothstep(0.0, 1.0, fract(bgClock));
  float bgGlyph = reducedMotion > 0.5 ? step(1.0 - bgCoverage, hash(id, 19u))
    : mix(step(1.0 - bgCoverage, hash(id, bgFrame)),
          step(1.0 - bgCoverage, hash(id, bgFrame + 1u)), bgBlend);
  vec3 bgColor = mix(muted.rgb, tint, mix(0.42, 0.65, emphasis));
  float bgAlpha = bgDot * bgGlyph * bgEnv * mix(0.20, 0.28, emphasis) * (1.0 - alpha);

  fragColor = vec4(color * alpha + bgColor * bgAlpha, alpha + bgAlpha) * env * qt_Opacity;
}
