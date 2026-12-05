extends RefCounted
# Cadde kesiti (tek kaynak). Veri genişliği (yol_ag.json "w") eski dar şerittir; görünen
# asfalt buradan hesaplanır. Binalar eksenden en az w/2 + 3.5 m geridedir, kesit buna sığar.

const EK := 2.2            # asfalta eklenen toplam genişlik
const KALDIRIM := 2.0      # asfaltın iki yanında
const GENIS := 11.0        # bu genişlikten itibaren çift sarı orta çizgi
const DORT_SERIT := 13.0   # bu genişlikten itibaren her yönde iki şerit

static func asfalt(w: float) -> float:
	return w + EK
