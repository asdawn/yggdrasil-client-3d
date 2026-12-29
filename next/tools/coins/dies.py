"""Sculpt the two coin dies in units of the coin radius. Y is up on both faces."""
from pathlib import Path

import numpy as np
from numpy import pi, sin, cos
from PIL import Image, ImageFont
from scipy.ndimage import gaussian_filter, map_coordinates, distance_transform_edt

AQUA = Path(__file__).resolve().parents[2] / 'doc/art/legends/approved-2d/38.png'
MOTTO = 'IN GOD WE TRUST'
SIZE = 1536
PX = SIZE / 2
X = ((np.arange(SIZE, dtype=np.float32) + .5) / PX - 1)[None, :]
Y = -X.T
R = np.hypot(X, Y)
ANGLE = np.arctan2(X, Y)


def clamp(t):
    return np.clip(t, 0, 1)


def bump(t):
    return clamp(1 - t*t)**1.24


def soften(a, width):
    return gaussian_filter(a, width * PX)


def glyphs(text, font, height, radius=0, arc=0):
    """Sample a line of type along the die, preserving baselines and word spacing."""
    face = ImageFont.truetype(str(font), 768)
    cap = -face.getbbox('H', anchor='ls')[1]
    if radius:
        u = (ANGLE if radius > 0 else np.arctan2(X, -Y)) * abs(radius)
        v = (R - abs(radius)) * np.sign(radius)
    else:
        # Optical centring. Leave space for the feet of A inside the first crest.
        offset, aspect, lift = {'G': (.017, 1.034, 0), 'S': (0, .93, 0), 'A': (0, 1.13, .049)}[text]
        u, v = np.broadcast_arrays((X+offset)*aspect, Y-lift)
    scale = height / cap
    advance = np.array([face.getlength(c) * scale for c in text])
    gap = (np.radians(arc) * abs(radius) - advance.sum()) / max(1, len(text)-1)
    cursor = -.5 * np.radians(arc) * abs(radius)
    raised = np.zeros_like(R)
    for ch, step in zip(text, advance):
        if ch != ' ':
            mask, (left, top) = face.getmask2(ch, mode='L', anchor='ls')
            bitmap = np.asarray(mask, dtype=np.float32).reshape(mask.size[::-1]) / 255
            if not radius:
                xx = u / scale + bitmap.shape[1]/2
                yy = -v / scale + bitmap.shape[0]/2
                raised = map_coordinates(bitmap, [yy, xx], order=1)
            else:
                area = (abs(u-cursor-step*.5) < height) & (abs(v) < height)
                xx = (u[area]-cursor) / scale - left
                yy = -cap*.5 - v[area] / scale - top
                raised[area] = np.maximum(raised[area], map_coordinates(bitmap, [yy, xx], order=1))
        cursor += step + gap
    return raised


def strike(mask, bevel, height):
    """Crowned faces, rounded shoulders and a thin recessed line along the foot."""
    inside = mask > .5
    d = (distance_transform_edt(inside) - distance_transform_edt(~inside)) / PX
    d = soften(d.astype(np.float32), bevel*.22)
    t = clamp(.45 + d / bevel)
    z = height * (t*t*(3-2*t) + .085 * clamp(d / (bevel*2.5)))
    if bevel > .02:
        z -= .0048 * bump((d - .024) / .006)
    return z - .0036 * bump((d + bevel*.47) / .006)


def border():
    # Pearl wire is set inside the machined lip, clear of the lettering.
    a = ANGLE * 96 / (2*pi)
    dist = np.hypot(R - .916, (a - np.rint(a)) * (2*pi*.916/96))
    return (.013 * bump(dist / .020) + .0058 * bump((R-.881)/.008)
            - .003 * bump((R-.897)/.007) - .003 * bump((R-.937)/.006))


def obverse(font, initial):
    height = {'G': .756, 'S': .794, 'A': .682}[initial]
    z = strike(glyphs(initial, font, height), .025, .031)
    # Exactly three unbroken wave crests. The asymmetric slopes trail each peak.
    for i, radius in enumerate((.570, .684, .798)):
        phase = ANGLE * 8 - i*.76 + .65
        wave = .029*sin(phase) + .009*sin(2*phase+.55)
        w = .030 + .012*cos(phase-.47)
        d = (R - radius - wave) / w
        z += .023 * bump(d) - .0055 * bump((d+1.04)/.49)
    return z + border(), np.ones_like(z)


def portrait():
    """Cut the approved 2D art directly into the die, in the source's pixel coordinates."""
    with Image.open(AQUA) as source:
        assert source.size == (256, 320)
        pigments = np.asarray(source, dtype=np.float32) / 255
    u, v = 140 + X*156, 100 - Y*156
    uv = np.broadcast_arrays(v-.5, u-.5)
    red, green, blue = [map_coordinates(c, uv, order=3, mode='nearest') for c in pigments.transpose(2, 0, 1)]
    luma = clamp(.28*red + .52*green + .20*blue)

    # Silhouette of the knot, loose hair and shoulders. Preserve the cut-outs
    # beside the face so the lettering and the portrait stay separate.
    outline = [
        (32, 0), (125, 0), (134, 14), (133, 22), (148, 21), (167, 24), (174, 30),
        (188, 35), (201, 46), (216, 67), (224, 83), (231, 105), (244, 116),
        (231, 113), (230, 128), (222, 137), (226, 125), (219, 112), (217, 130),
        (228, 149), (233, 165), (230, 181), (224, 186), (229, 169), (224, 153),
        (213, 136), (209, 165), (203, 177), (194, 161), (199, 180), (209, 187),
        (217, 186), (237, 222), (27, 221), (2, 173), (49, 130), (78, 94),
        (56, 105), (30, 99), (65, 95), (34, 89), (23, 77), (41, 80),
        (70, 69), (51, 61), (35, 45)]
    inside = np.zeros_like(R, dtype=bool)
    for (x, y), (x1, y1) in zip(outline, outline[1:]+outline[:1]):
        if y != y1:
            inside ^= ((v < y) != (v < y1)) & (u < x+(v-y)*(x1-x)/(y1-y))
    silhouette = soften(inside.astype(np.float32), .005)
    head = bump(np.hypot((u-153)/81, (v-97)/85))
    cheek = bump(np.hypot((u-160)/51, (v-117)/57))
    nose = bump(np.hypot((u-171)/5, (v-117)/8))
    jewel = bump(np.hypot((u-103)/21, (v-34)/20))
    # Form the broad planes independently of linework. Shallow incisions
    # follow the original contours, while skin and the jewel are convex.
    skin = clamp((red-blue)*6 + .18) * clamp((red-.62)*4)
    form = .011 + .016*head + .009*cheek + .002*nose + .018*jewel + .003*skin
    # Keep the iris highlights and teeth bright, with a darker patina in
    # the eyes and mouth. Reduce the cut depth here to avoid specular glare.
    eyes = clamp(3 - np.minimum(np.hypot((u-143)/6, (v-97)/5),
                                np.hypot((u-185)/5, (v-114)/5)))
    mouth = clamp(3 - np.hypot((u-159)/6, (v-139)/5))
    linework = eyes*clamp((.83-luma)*2.5)
    smile = mouth*clamp((.80-green)*6)*clamp((red-blue)*5)
    detail = luma - soften(luma, .021)
    engraving = .011*(luma-.3) + .010*detail - .004*clamp((.43-luma)*3)
    engraving = engraving*(1-.66*eyes) - .004*linework - .003*smile
    rays = .00066 * cos(ANGLE*72) * clamp((R-.31)*5)
    z = silhouette*(form + soften(engraving, .0026)) + (1-silhouette)*rays
    medallion = soften((R < .640).astype(np.float32), .004)
    tint = .09 + .97*clamp((luma-.10)*1.16)**1.15
    tint *= 1 - .81*linework - .62*smile
    return z*medallion, 1 + (tint-1)*silhouette*medallion


def reverse(font, denomination, arc):
    z, tint = portrait()
    z += .006*bump((R-.657)/.009) - .002*bump((R-.673)/.006)
    lettering = np.maximum(glyphs(MOTTO, font, .132, .777, 158),
                           glyphs(denomination, font, .132, -.763, arc))
    z += strike(lettering, .010, .015)
    # Two raised drops separating the legends.
    x = (abs(X)-.773)/.047
    t = (Y+.072)/.079
    z += .018 * clamp(clamp(1-t*t)*(1-.78*t) - x*x)**.84
    for y in (-.20, .060):
        z += .011 * bump(np.hypot(abs(X)-np.sqrt(.773**2-y*y), Y-y)/.021)
    return z + border(), tint
