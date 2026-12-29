/* SPDX-License-Identifier: LGPL-2.1-or-later
 * Copyright (C) 2026 The Cromatica authors */
/* CromaticaPainter: the Cromatica silhouette (GEO-01/02) and the model C
 * satin surface (SUR-01/02), from the generated CromaticaStates.plist. */
#import <AppKit/AppKit.h>

typedef enum {
  CromaticaNormal = 0,
  CromaticaHover,
  CromaticaPressed,
  CromaticaSelected,
  CromaticaDisabled,
  CromaticaInactive
} CromaticaSurfaceState;

@interface CromaticaPainter : NSObject
{
  NSDictionary *_states;      /* family -> state -> {top mid bottom label} */
  NSMutableDictionary *_ramps; /* "family/state" -> NSGradient (SUR-04 cache) */
}
- (id) initWithBundle: (NSBundle *)bundle;

/* GEO-01 (H >= 20) or GEO-02 (H < 20), in the rect's own coordinates;
 * flipped: y grows down. */
+ (NSBezierPath *) silhouetteInRect: (NSRect)r flipped: (BOOL)flipped;
+ (NSBezierPath *) silhouetteInRect: (NSRect)r flipped: (BOOL)flipped offset: (CGFloat)d;

/* SUR-01 (pressable: drop shadow, fill, inset light, occlusion, inset
 * shade) or SUR-02 (flat plane: fill and inset bands only). */
- (void) paintFamily: (NSString *)family
               state: (CromaticaSurfaceState)state
              inRect: (NSRect)r
             flipped: (BOOL)flipped
           pressable: (BOOL)pressable;

/* SUR-02 flat plane in a shape the caller gives (a Trellis box's
 * border-box path) instead of the GEO-01/02 silhouette. */
- (void) paintPlaneFamily: (NSString *)family
                    state: (CromaticaSurfaceState)state
                   inPath: (NSBezierPath *)path
                     rect: (NSRect)r
                  flipped: (BOOL)flipped;

/* INT-03b pressed row: the plane in the caller's shape, sunk into its
 * surface: the pressed ramp (TOK-06h) with the pressed occlusion
 * (TOK-07d) and no top light, but no drop shadow (a plane, not a
 * control). Trellis "CromaticaPlaneShaped-<family>-pressed". */
- (void) paintRecessedPlaneFamily: (NSString *)family
                           inPath: (NSBezierPath *)path
                             rect: (NSRect)r
                          flipped: (BOOL)flipped;

/* paintFamily:... seen only through a curved clip (a junction region,
 * GEO-03). GNUstep's cairo backend widens a non-rectangular clip to its
 * bounding box whenever the graphics state is saved, and the surface
 * paint saves it (shadow, gradient, bands), so a clip set by the caller
 * leaks; this one is re-applied after each save. */
- (void) paintFamily: (NSString *)family
               state: (CromaticaSurfaceState)state
              inRect: (NSRect)r
             flipped: (BOOL)flipped
           pressable: (BOOL)pressable
                clip: (NSBezierPath *)clip;

- (NSGradient *) rampForFamily: (NSString *)family state: (CromaticaSurfaceState)state;
- (NSColor *) labelColorForFamily: (NSString *)family
                            state: (CromaticaSurfaceState)state;
@end
