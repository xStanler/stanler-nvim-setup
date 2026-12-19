"""Builds docs/liquid.js and the wordmark bevel maps: python tools/liquid.py <path to a liquid-logo clone>

The shader is paper-design/liquid-logo's (PolyForm Shield 1.0.0), changed here to draw glass instead of metal.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
from chrome import OUT, inflate, text_mask  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent


def bevel(name, lines, size, width, **kw):
    """Same encoding as liquid-logo's parse step: white outside, darker the deeper inside."""
    m = text_mask(lines, size, 60, **kw)
    h = inflate(m)
    inside = 1 - (h / h.max()) ** 2
    gray = (1 - m) + m * inside
    to = lambda a: Image.fromarray((a * 255).round().astype("uint8")).resize((width, round(m.shape[0] * width / m.shape[1])), Image.LANCZOS)
    to(gray).save(OUT / f"{name}-bevel.png", optimize=True)
    shape = Image.new("RGBA", to(m).size, (0, 0, 0, 0))
    shape.putalpha(to(m))
    shape.save(OUT / f"{name}-shape.png", optimize=True)


def shader(clone):
    src = (Path(clone) / "src/app/hero/liquid-frag.ts").read_text(encoding="utf-8")
    src = src[src.index("`") + 1 : src.rindex("`")]

    def rep(a, b):
        nonlocal src
        assert src.count(a) == 1, a
        src = src.replace(a, b)

    rep("uniform float u_liquid;", "uniform float u_liquid;\nuniform float u_repeat;\nuniform float u_dark;\nuniform float u_solid;\nuniform float u_calm;")
    rep("uv.x *= u_ratio;\n", "")
    rep("dir *= cycle_width;\n", "dir *= cycle_width;\n    dir += uv.x * u_repeat;\n")
    a = src.index("color = vec3(r, g, b);")
    src = src[:a] + """// glass: the metal brightness becomes light moving through a clear body
    vec3 m = vec3(r, g, b);
    float lum = dot(m, vec3(.3333));
    vec3 fringe = m - lum;                       // where the channels split: dispersion
    float caustic = smoothstep(.55, .98, lum);
    float shade = 1. - smoothstep(.12, .6, lum);
    float rim = smoothstep(.78, .97, edge);      // 1 at the outline
    opacity = (1. - smoothstep(.985, .999, edge)) * get_img_frame_alpha(img_uv, 0.004);
    float top = pow(1. - uv.y, 3.);              // light from above

    vec3 body = mix(vec3(.30, .38, .96), vec3(.42, .55, 1.), u_dark);
    vec3 deep = mix(vec3(.05, .07, .55), vec3(.02, .05, .30), u_dark);
    vec3 col = mix(body, deep, shade);
    float a = mix(mix(.46, .20, u_dark), mix(.68, .40, u_dark), shade);
    a = mix(a, .88, u_solid);
    col = mix(col, vec3(1.), caustic * .9);
    a = mix(a, .96, caustic * mix(.8, .72, u_dark));
    col += fringe * 1.5;
    a += dot(abs(fringe), vec3(.5));
    vec3 rimCol = mix(vec3(.10, .14, .78), vec3(.80, .88, 1.), u_dark);
    col = mix(col, rimCol, rim * .85);
    a = mix(a, .95, rim);
    float inner = smoothstep(.56, .66, edge) * (1. - smoothstep(.68, .80, edge));
    col = mix(col, vec3(1.), inner * (.35 + .5 * top));
    a = mix(a, .9, inner * (.3 + .5 * top));

    // buttons: quieten the middle so the label stays readable
    float middle = u_calm * (1. - rim);
    col = mix(col, mix(vec3(.93, .95, 1.), vec3(.03, .05, .20), u_dark), middle * (1. - u_solid) * .6);
    col = mix(col, vec3(.08, .11, .66), middle * u_solid * .45);
    float alpha = clamp(a, 0., 1.) * opacity;
    fragColor = vec4(clamp(col, 0., 1.) * alpha, alpha);
}
"""
    return src


if __name__ == "__main__":
    bevel("wordmark", ["stanler nvim"], 560, 1800)
    bevel("wordmark-tall", ["stanler", "nvim"], 480, 1000, leading=1.04)
    js = (ROOT / "tools" / "liquid.template.js").read_text(encoding="utf-8")
    (ROOT / "docs" / "liquid.js").write_text(js.replace("__FRAGMENT__", shader(sys.argv[1])), encoding="utf-8", newline="\n")
    print("liquid.js and bevel maps written")
