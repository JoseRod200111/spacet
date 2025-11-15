//------------------------------------------------------
// UNIFORMS
//------------------------------------------------------

struct Uniforms {
    params : vec4<f32>, 
    // x = time
    // y = aspect
    // z = cam_x
    // w = cam_y
};

@group(0) @binding(0)
var<uniform> U : Uniforms;

//------------------------------------------------------
// FULLSCREEN TRIANGLE
//------------------------------------------------------

struct VSOut {
    @builtin(position) pos : vec4<f32>,
    @location(0) uv : vec2<f32>,
};

@vertex
fn vs_fullscreen(@builtin(vertex_index) vid : u32) -> VSOut {
    var verts = array<vec2<f32>, 3>(
        vec2<f32>(-1.0, -3.0),
        vec2<f32>( 3.0,  1.0),
        vec2<f32>(-1.0,  1.0),
    );

    let pos = verts[vid];

    var out : VSOut;
    out.pos = vec4<f32>(pos, 0.0, 1.0);
    out.uv = pos * 0.5 + vec2<f32>(0.5, 0.5);
    return out;
}

//------------------------------------------------------
// UTILIDADES
//------------------------------------------------------

fn hash2(n: vec2<f32>) -> f32 {
    return fract(sin(dot(n, vec2<f32>(127.1, 311.7))) * 43758.5453);
}

fn noise(p: vec2<f32>) -> f32 {
    let i = floor(p);
    let f = fract(p);

    let a = hash2(i);
    let b = hash2(i + vec2<f32>(1.0, 0.0));
    let c = hash2(i + vec2<f32>(0.0, 1.0));
    let d = hash2(i + vec2<f32>(1.0, 1.0));

    let u = f * f * (3.0 - 2.0 * f);

    return mix(a, b, u.x)
         + (c - a) * u.y * (1.0 - u.x)
         + (d - b) * u.x * u.y;
}

fn rot2(a: f32) -> mat2x2<f32> {
    let c = cos(a);
    let s = sin(a);

    return mat2x2<f32>(
        vec2<f32>( c, -s),
        vec2<f32>( s,  c),
    );
}

// Círculo con borde + glow
fn planet_circle(
    p      : vec2<f32>,
    center : vec2<f32>,
    radius : f32,
    body   : vec3<f32>,
    glow   : vec3<f32>
) -> vec3<f32> {
    let d = length(p - center);

    let body_mix = smoothstep(radius, radius * 0.7, d);
    let glow_mix = smoothstep(radius * 2.3, radius, d);

    return body_mix * body + glow_mix * glow;
}

//------------------------------------------------------
// FRAGMENT SHADER
//------------------------------------------------------

@fragment
fn fs_main(v: VSOut) -> @location(0) vec4<f32> {
    let t      = U.params.x;
    let aspect = U.params.y;
    let cam_x  = U.params.z;
    let cam_y  = U.params.w;

    // espacio de -1..1 con aspecto
    var p = v.uv * 2.0 - vec2<f32>(1.0, 1.0);
    p.x *= aspect;

    //--------------------------------------------------
    // APLICAR CÁMARA (desplazar UV)
    //--------------------------------------------------
    p -= vec2<f32>(cam_x, cam_y);

    //--------------------------------------------------
    // GALAXIA DE FONDO
    //--------------------------------------------------

    var col = vec3<f32>(0.02, 0.0, 0.05);

    let r = length(p);

    // Nebulosa suave
    let neb = exp(-r * r * 1.4);
    col += neb * vec3<f32>(0.7, 0.35, 1.0);

    // Swirl
    let p2 = rot2(t * 0.15) * p;
    let bands = 0.5 + 0.5 * sin(p2.y * 18.0);
    col += bands * neb * 0.25 * vec3<f32>(0.8, 0.6, 1.0);

    //--------------------------------------------------
    // SOL CENTRAL / ESTRELLA
    //--------------------------------------------------

    col += planet_circle(
        p,
        vec2<f32>(0.0, 0.0),
        0.10,
        vec3<f32>(1.1, 1.0, 0.7),
        vec3<f32>(1.5, 1.2, 0.8)
    );

    //--------------------------------------------------
    // PLANETAS EN ÓRBITA (STAR WARS THEMING)
    //--------------------------------------------------

    // Coruscant
    let ang1 = t * 0.12;
    let c1 = rot2(ang1) * vec2<f32>(0.35, 0.05);
    col += planet_circle(
        p, c1, 0.045,
        vec3<f32>(0.7, 0.6, 0.9),
        vec3<f32>(0.8, 0.7, 1.2)
    );

    // Tatooine
    let ang2 = t * 0.09 + 1.3;
    let c2 = rot2(ang2) * vec2<f32>(0.55, -0.02);
    col += planet_circle(
        p, c2, 0.055,
        vec3<f32>(0.9, 0.75, 0.4),
        vec3<f32>(1.2, 0.9, 0.5)
    );

    // Hoth
    let ang3 = -t * 0.07 - 1.0;
    let c3 = rot2(ang3) * vec2<f32>(0.75, 0.15);
    col += planet_circle(
        p, c3, 0.05,
        vec3<f32>(0.85, 0.95, 1.0),
        vec3<f32>(1.1, 1.2, 1.5)
    );

    // Endor
    let ang4 = -t * 0.11 + 2.2;
    let c4 = rot2(ang4) * vec2<f32>(0.45, -0.33);
    col += planet_circle(
        p, c4, 0.06,
        vec3<f32>(0.15, 0.4, 0.2),
        vec3<f32>(0.3, 0.8, 0.4)
    );

    // Luna de Endor
    let c4_m = c4 + rot2(t * 0.8) * vec2<f32>(0.11, 0.0);
    col += planet_circle(
        p, c4_m, 0.022,
        vec3<f32>(0.7, 0.7, 0.8),
        vec3<f32>(0.9, 0.9, 1.0)
    );

    //--------------------------------------------------
    // ESTRELLAS BACKGROUND
    //--------------------------------------------------

    let n = noise(p * 200.0);
    let stars = step(0.997, n);
    col += stars * vec3<f32>(1.0, 1.0, 1.0);

    //--------------------------------------------------
    // VIGNETTE
    //--------------------------------------------------
    let vign = smoothstep(1.3, 0.25, r);
    col *= vign;

    return vec4<f32>(col, 1.0);
}
