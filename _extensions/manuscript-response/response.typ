// Blocks for the response memo (see response.lua).
#let reviewer(body) = block(width: 100%, inset: (left: 1em, y: 0.6em),
  stroke: (left: 2.5pt + rgb("#00673E")), text(style: "italic", body))
#let excerpt(body) = block(width: 100%, inset: 1em, radius: 4pt, fill: luma(242),
  text(size: 0.92em, body))
