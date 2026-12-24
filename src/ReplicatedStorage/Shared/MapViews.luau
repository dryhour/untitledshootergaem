-- A picture of each map, for the loading screen (Interface/Components/MapScreen) where the map itself isn't there: in the
-- menu, once a match is found, and on the way between the servers. Made in Studio from Assets.Maps in the game place: only
-- what is in front of the camera, and only blocks and wedges. When a map changes a lot, or there is a new one, export it again;
-- a map that isn't here has only its name on the screen.
--   camera: the view, as CFrame components. parts: one a line: kind (B block, W wedge), position, size, orientation in
--   degrees, colour, material, transparency.
local MapViews = {}

type View = { camera: { number }, parts: string }
MapViews.All = {} :: { [string]: View }

MapViews.All.Scrims = {
	camera = { -248.83717, 21.4, -357, 0.5, 0.26849, -0.82336, 0, 0.95073, 0.31002, 0.86603, -0.15501, 0.47536 },
	parts = [[
B -304 0.5 -309.5 320 1 379 0 0 0 5f6166 SmoothPlastic 0
B -209 2.2 -380 40 2.4 40 0 0 0 5686bc SmoothPlastic 0
B -154 13 -270 20 24 300 0 0 0 96989e SmoothPlastic 0
B -219 13 -258 30 24 36 0 0 0 96989e SmoothPlastic 0
B -227.5 13 -287.5 19 24 23 0 0 0 96989e SmoothPlastic 0
B -211.5 2 -287.5 13 2 23 0 0 0 96989e SmoothPlastic 0
B -174 13 -256 20 24 168 0 0 0 96989e SmoothPlastic 0
B -204.5 13 -213 65 24 184 0 0 0 96989e SmoothPlastic 0
B -265 13 -507.5 242 24 21 0 0 0 96989e SmoothPlastic 0
B -223 -0.8 -394 28 15.6 18 0 0 0 96989e SmoothPlastic 0
B -284 13 -415 20 24 30 0 0 0 96989e SmoothPlastic 0
B -264 13 -387.5 20 24 25 0 0 0 96989e SmoothPlastic 0
B -239 13 -425 30 24 10 0 0 0 96989e SmoothPlastic 0
B -169 13 -470.5 50 24 101 0 0 0 96989e SmoothPlastic 0
B -369.5 13 -483 189 24 46 0 0 0 96989e SmoothPlastic 0
B -264 13 -354.5 20 24 9 0 0 0 96989e SmoothPlastic 0
B -208.5 11 -425 5 20 10 0 0 0 96989e SmoothPlastic 0
B -209 23 -425 30 4 10 0 0 0 96989e SmoothPlastic 0
B -214.5 13 -331 27 24 10 0 0 0 96989e SmoothPlastic 0
B -197.5 5.1 -401.5 23 8.2 3 0 0 0 c4c6cb SmoothPlastic 0
B -187.5 5.1 -386 3 8.2 28 0 0 0 c4c6cb SmoothPlastic 0
B -167 4 -376 6 6 6 0 0 0 6c584b Wood 0
B -199 6.4 -371 6 6 6 0 0 0 6c584b Wood 0
B -237 4 -455 6 6 6 0 0 0 6c584b Wood 0
B -237 10 -455 6 6 6 0 0 0 6c584b Wood 0
B -243 10 -455 6 6 6 0 0 0 6c584b Wood 0
B -243 4 -455 6 6 6 0 0 0 6c584b Wood 0
B -237 10 -461 6 6 6 0 0 0 6c584b Wood 0
B -237 4 -461 6 6 6 0 0 0 6c584b Wood 0
B -243 10 -461 6 6 6 0 0 0 6c584b Wood 0
B -243 4 -461 6 6 6 0 0 0 6c584b Wood 0
B -225 10 -467 6 6 6 0 0 0 6c584b Wood 0
B -225 4 -467 6 6 6 0 0 0 6c584b Wood 0
B -231 4 -467 6 6 6 0 0 0 6c584b Wood 0
B -231 10 -467 6 6 6 0 0 0 6c584b Wood 0
B -225 4 -473 6 6 6 0 0 0 6c584b Wood 0
B -231 4 -473 6 6 6 0 0 0 6c584b Wood 0
B -231 10 -473 6 6 6 0 0 0 6c584b Wood 0
B -225 10 -473 6 6 6 0 0 0 6c584b Wood 0
W -214 2.2 -355 30 2.4 10 0 180 0 7a7d84 SmoothPlastic 0
B -238 1.1 -440 14 0.2 14 0 180 0 6eaa78 SmoothPlastic 0
]],
}

MapViews.All.Chorus = {
	camera = { 530, 13.4, -296, 1, 0, 0, 0, 0.9917, 0.12855, 0, -0.12855, 0.9917 },
	parts = [[
B 435 0.5 -309.5 320 1 379 0 0 0 5f6166 SmoothPlastic 0
B 336 1.05 -401 44 0.1 44 0 0 0 c48454 SmoothPlastic 0
B 530 2.2 -350 40 2.4 40 0 0 0 5686bc SmoothPlastic 0
B 434 1.05 -349 44 0.1 44 0 0 0 00ff00 SmoothPlastic 0
B 585 13 -275 20 24 310 0 0 0 96989e SmoothPlastic 0
B 548.5 13 -444 93 24 32 0 0 0 96989e SmoothPlastic 0
B 261.5 13 -443 37 24 42 0 0 0 96989e SmoothPlastic 0
B 391.75 11 -328.82 2 24 6 0 -40 0 96989e SmoothPlastic 0
B 383.5 13 -346.5 9 24 27 0 0 0 96989e SmoothPlastic 0
B 405.54 11 -317.25 2 24 6 0 -40 0 96989e SmoothPlastic 0
B 528 13 -479 134 24 50 0 0 0 96989e SmoothPlastic 0
B 565 13 -265 20 24 76 0 0 0 96989e SmoothPlastic 0
B 318.5 13 -432.5 29 24 7 0 0 0 96989e SmoothPlastic 0
B 290.81 13 -276.53 20 24 49 0 20 0 96989e SmoothPlastic 0
B 292 13 -357 34 24 6 0 0 0 96989e SmoothPlastic 0
B 283 2.5 -432.5 16 3 63 0 0 0 96989e SmoothPlastic 0
B 392.54 16 -295.53 6 30 56 0 -40 0 96989e SmoothPlastic 0
B 357 10.6 -390.5 14 19 5 0 0 0 96989e SmoothPlastic 0
B 357 19.6 -401.5 14 1 27 0 0 0 96989e SmoothPlastic 0
B 506 13 -357.5 8 24 55 0 0 0 96989e SmoothPlastic 0
B 402 13 -434 34 24 26 0 0 0 96989e SmoothPlastic 0
B 357 10.6 -412.5 14 19 5 0 0 0 96989e SmoothPlastic 0
B 344 13 -483 138 24 46 0 0 0 96989e SmoothPlastic 0
B 442.5 3 -397 47 4 16 0 0 0 96989e SmoothPlastic 0
B 437.5 30 -312 59 2 8 0 0 0 96989e SmoothPlastic 0
B 361 10.6 -401.5 6 19 27 0 0 0 96989e SmoothPlastic 0
B 306.5 13 -426.5 5 24 9 0 0 0 96989e SmoothPlastic 0
B 506 16 -303 8 30 10 0 0 0 96989e SmoothPlastic 0
B 363.5 13 -357 43 24 6 0 0 0 96989e SmoothPlastic 0
B 465 13 -413 40 24 34 0 0 0 96989e SmoothPlastic 0
B 306.5 13 -394.5 5 24 31 0 0 0 96989e SmoothPlastic 0
B 300.5 13 -391 17 24 24 0 0 0 96989e SmoothPlastic 0
B 377.1 16 -273.24 75 30 14 0 -40 0 96989e SmoothPlastic 0
B 466.5 13 -319 5 24 38 0 0 0 96989e SmoothPlastic 0
B 380.61 16 -326.43 12 30 24 0 -40 0 96989e SmoothPlastic 0
B 357 13 -452 22 24 16 0 0 0 96989e SmoothPlastic 0
B 474 13 -507.5 242 24 21 0 0 0 96989e SmoothPlastic 0
B 432 13 -408.5 26 24 25 0 0 0 96989e SmoothPlastic 0
B 394 13 -393.5 18 24 31 0 0 0 96989e SmoothPlastic 0
B 474.5 13 -390 21 24 62 0 0 0 96989e SmoothPlastic 0
B 437.5 6.5 -301 57 11 28 0 0 0 1b2a35 SmoothPlastic 0
B 464 16 -293 6 30 46 0 0 0 96989e SmoothPlastic 0
B 416 14 -312 16 14 8 0 0 0 96989e SmoothPlastic 0
B 396.35 27 -324.96 38 8 6 0 -40 0 96989e SmoothPlastic 0
B 408.21 16 -290.87 24 30 5 0 -40 0 96989e SmoothPlastic 0
B 416 16 -298.5 16 30 35 0 0 0 96989e SmoothPlastic 0
B 292.5 3.5 -249 113 5 94 0 0 0 1b2a35 SmoothPlastic 0
B 261 2 -282 50 2 160 0 0 0 1b2a35 SmoothPlastic 0
B 322 2.5 -293.5 60 3 11 0 0 0 1b2a35 SmoothPlastic 0
B 322.5 1.5 -295 61 1 14 0 0 0 1b2a35 SmoothPlastic 0
B 467.5 16 -298 13 30 6 0 0 0 96989e SmoothPlastic 0
B 515 16 -283 20 30 36 0 0 0 96989e SmoothPlastic 0
B 507 16 -298 36 30 6 0 0 0 96989e SmoothPlastic 0
B 506 13 -330.5 8 24 15 0 0 0 96989e SmoothPlastic 0
B 537.5 13 -408 25 24 6 0 0 0 96989e SmoothPlastic 0
B 572 13 -408 10 24 6 0 0 0 96989e SmoothPlastic 0
B 563.5 15 -409.5 27 2 5 0 0 0 1b2a35 SmoothPlastic 0
B 563.5 24 -408.5 27 2 5 0 0 0 96989e SmoothPlastic 0
B 561.5 13 -417 31 2 22 0 0 0 1b2a35 SmoothPlastic 0
B 546.5 7.5 -417.5 7 13 23 0 0 0 1b2a35 SmoothPlastic 0
B 571.5 7.5 -418 11 13 24 0 0 0 1b2a35 SmoothPlastic 0
B 560 7.5 -422 34 13 16 0 0 0 1b2a35 SmoothPlastic 0
B 545.5 6.5 -417.5 11 11 23 0 0 0 1b2a35 SmoothPlastic 0
B 543.5 5.5 -417.5 13 9 23 0 0 0 1b2a35 SmoothPlastic 0
B 542 4.5 -417.5 16 7 23 0 0 0 1b2a35 SmoothPlastic 0
B 540.5 3.5 -417.5 19 5 23 0 0 0 1b2a35 SmoothPlastic 0
B 538.5 2.5 -417.5 23 3 23 0 0 0 1b2a35 SmoothPlastic 0
B 565.5 13 -361.5 19 24 29 0 0 0 96989e SmoothPlastic 0
B 412 16 -302.5 24 30 11 0 0 0 96989e SmoothPlastic 0
B 410.28 16 -302 13.44 30 18 0 0 0 96989e SmoothPlastic 0
B 400.5 13 -260.5 17 24 71 0 0 0 96989e SmoothPlastic 0
B 391.26 16 -277.67 23 30 39 0 -40 0 96989e SmoothPlastic 0
B 285 13 -378.5 20 24 49 0 0 0 96989e SmoothPlastic 0
B 386.5 13 -355.5 3 24 45 0 0 0 96989e SmoothPlastic 0
B 239 13 -316.5 20 24 247 0 0 0 96989e SmoothPlastic 0
B 257.5 3.5 -321 43 5 238 0 0 0 1b2a35 SmoothPlastic 0
B 249.82 13 -237.13 40 24 139 0 20 0 96989e SmoothPlastic 0
B 282.5 13 -313 19 24 34 0 0 0 96989e SmoothPlastic 0
B 489 13 -334.5 42 24 7 0 0 0 96989e SmoothPlastic 0
B 436 10.1 -348 6 6 6 0 0 0 6c584b Wood 0
B 519 6.4 -349 6 6 6 0 0 0 6c584b Wood 0
B 513 6.4 -349 6 6 6 0 0 0 6c584b Wood 0
B 433.5 12.6 -380 29 23.2 4 0 0 0 c4c6cb SmoothPlastic 0
B 436 4.1 -348 6 6 6 0 0 0 6c584b Wood 0
B 372 4.1 -381 6 6 6 0 0 0 6c584b Wood 0
B 307 4 -439 6 6 6 0 0 0 6c584b Wood 0
B 525 6.4 -349 6 6 6 0 0 0 6c584b Wood 0
B 522 9.5 -354.5 24 12.2 3 0 0 0 c4c6cb SmoothPlastic 0
B 451.5 20.5 -312 19 17 2 0 0 0 c4c6cb SmoothPlastic 0
B 513.5 13 -407.5 23 24 3 0 0 0 c4c6cb SmoothPlastic 0
B 372 10.1 -381 6 6 6 0 0 0 6c584b Wood 0
B 368.67 4 -316.86 6 6 6 0 -40 0 6c584b Wood 0
B 430 4.1 -348 6 6 6 0 0 0 6c584b Wood 0
B 513 12.4 -349 6 6 6 0 0 0 6c584b Wood 0
B 252 9 -412 6 6 6 0 0 0 6c584b Wood 0
B 540.5 12.6 -297 9 23.2 4 0 0 0 c4c6cb SmoothPlastic 0
B 553 4 -373 6 6 6 0 0 0 6c584b Wood 0
B 553 4 -367 6 6 6 0 0 0 6c584b Wood 0
B 547 4 -373 6 6 6 0 0 0 6c584b Wood 0
B 553 10 -373 6 6 6 0 0 0 6c584b Wood 0
B 262 17.6 -360.5 26 23.2 3 0 0 0 c4c6cb SmoothPlastic 0
B 438 1.1 -475 14 0.2 14 0 180 0 6eaa78 SmoothPlastic 0
]],
}

MapViews.All["Nuked Town"] = {
	camera = { -133, 15.1, -399.98077, -0.86603, 0.17213, -0.46944, 0, 0.93888, 0.34425, 0.5, 0.29813, -0.81309 },
	parts = [[
B -118 1.05 -374 44 0.1 44 0 0 0 c48454 SmoothPlastic 0
B 95 2.2 -380 40 2.4 40 0 0 0 5686bc SmoothPlastic 0
B 0 0.5 -309.5 320 1 379 0 0 0 5f6166 Concrete 0
B 40 13 -387.5 20 24 25 0 0 0 96989e Concrete 0
B 30 13 -415 40 24 30 0 0 0 96989e Concrete 0
B 65 13 -425 30 24 10 0 0 0 96989e Concrete 0
B 83.5 17.12 -314.5 33 32.24 31 0 0 0 96989e Concrete 0
B -78.07 23.5 -401.34 10 3 19 0 20 0 96989e Concrete 0
B -60.5 13 -342 19 24 24 0 0 0 96989e Concrete 0
B -40 13 -390 20 24 20 0 0 0 96989e Concrete 0
B 25 13 -256 10 24 52 0 0 0 96989e Concrete 0
B -37 13 -415.5 26 24 25 0 0 0 96989e Concrete 0
B -33.8 13 -428.67 61 24 9 0 -25 0 96989e Concrete 0
B 76.5 13 -287.5 19 24 23 0 0 0 96989e Concrete 0
B 28.5 13 -281.5 3 24 37 0 0 0 96989e Concrete 0
B 92.5 2 -287.5 13 2 23 0 0 0 96989e Concrete 0
B -63.5 13 -357 25 24 6 0 0 0 96989e Concrete 0
B -21 13 -284 18 24 12 0 0 0 96989e Concrete 0
B 55 13 -165 10 24 10 0 0 0 96989e Concrete 0
B -72.94 17.5 -387.24 10 15 11 0 20 0 96989e Concrete 0
B 39 13 -507.5 242 24 21 0 0 0 96989e Concrete 0
B -65.5 13 -309.5 29 24 63 0 0 0 96989e Concrete 0
B -71 13 -372 10 24 24 0 0 0 96989e Concrete 0
B 85.56 13 -460.77 71 24 10 0 -25 0 96989e Concrete 0
B 11.5 13 -194.5 41 24 31 0 0 0 96989e Concrete 0
B -119.5 13 -315 41 24 30 0 0 0 96989e Concrete 0
B 60 13 -260 20 24 60 0 0 0 96989e Concrete 0
B -112 13 -356 18 24 8 0 0 0 96989e Concrete 0
B -78.93 5.5 -403.69 10 9 46 0 20 0 96989e Concrete 0
B -20 13 -410.5 60 24 21 0 0 0 96989e Concrete 0
B 80 13 -130 60 24 20 0 0 0 96989e Concrete 0
B -150 13 -270 20 24 300 0 0 0 96989e Concrete 0
B 0 13 -125 100 24 10 0 0 0 96989e Concrete 0
B 81 -0.8 -394 28 15.6 18 0 0 0 9fa1ac Concrete 0
B 40 13 -260 20 24 60 0 0 0 96989e Concrete 0
B -84.06 17.5 -417.78 10 15 16 0 20 0 96989e Concrete 0
B -99.5 13 -364 7 24 24 0 0 0 96989e Concrete 0
B 85 16.96 -258 30 31.92 36 0 0 0 96989e Concrete 0
B 70 13 -170 20 24 20 0 0 0 96989e Concrete 0
B 17.5 13 -345 19 24 10 0 0 0 96989e Concrete 0
B -91 13 -483 138 24 46 0 0 0 96989e Concrete 0
B -90 13 -130 80 24 20 0 0 0 96989e Concrete 0
B 135 13 -440 50 24 40 0 0 0 96989e Concrete 0
B 125 13 -150 30 24 60 0 0 0 96989e Concrete 0
B -92 13 -241 50 24 32 0 0 0 96989e Concrete 0
B 95.11 11 -425 5.78 20 10 0 0 0 96989e Concrete 0
B -40.5 13 -319 21 24 82 0 0 0 96989e Concrete 0
B -46.5 13 -213.5 41 24 87 0 0 0 96989e Concrete 0
B 93 13 -479 134 24 50 0 0 0 96989e Concrete 0
B 95 23 -425 30 4 10 0 0 0 96989e Concrete 0
B 38.5 13 -335 23 24 30 0 0 0 96989e Concrete 0
B 46 13 -190 28 24 40 0 0 0 96989e Concrete 0
B -135 13 -151.5 10 24 63 0 0 0 96989e Concrete 0
W -112 13.1 -367.59 24 18 15.19 0 0 90 96989e Concrete 0
B 130 13 -289.5 20 24 101 0 0 0 96989e Concrete 0
B 150 13 -270 20 24 300 0 0 0 96989e Concrete 0
B -46 13 -418.5 20 24 31 0 0 0 96989e Concrete 0
B 71 13 -367 8 24 36 0 0 0 96989e Concrete 0
B -107 13 -423.5 6 24 7 0 0 0 96989e Concrete 0
B -87 13 -423.5 10 24 7 0 0 0 96989e Concrete 0
B -54.77 13 -413.01 13.79 24 65 0 20 0 96989e Concrete 0
W -22.5 5 -327.33 15 25.34 8 90 0 0 7a7d84 DiamondPlate 0
W 17.46 13 -329.93 24 20.13 19.08 0 90 90 96989e Concrete 0
W 23.48 13 -290.59 24 7 17.19 0 0 90 96989e Concrete 0
B 11 4 -353 6 6 6 0 0 0 6c584b Wood 0
B 11 4 -359 6 6 6 0 0 0 6c584b Wood 0
B 100 4 -210 6 6 6 0 0 0 6c584b Wood 0
B 11 10 -353 6 6 6 0 0 0 6c584b Wood 0
B 94 10 -210 6 6 6 0 0 0 6c584b Wood 0
B 28.5 12.6 -310.01 3 23.2 20.03 0 0 0 c4c6cb Concrete 0
B 100 10 -210 6 6 6 0 0 0 6c584b Wood 0
B 105 6.4 -371 6 6 6 0 0 0 6c584b Wood 0
B 112 10 -204 6 6 6 0 0 0 6c584b Wood 0
B -119 4 -405 6 6 6 0 0 0 6c584b Wood 0
B 106 4 -204 6 6 6 0 0 0 6c584b Wood 0
B -119 10 -405 6 6 6 0 0 0 6c584b Wood 0
B 94 10 -215 6 6 6 0 0 0 6c584b Wood 0
B -3 4 -287 6 6 6 0 0 0 6c584b Wood 0
B -137 4 -297 6 6 6 0 0 0 6c584b Wood 0
B -3 10 -287 6 6 6 0 0 0 6c584b Wood 0
B -9 10 -287 6 6 6 0 0 0 6c584b Wood 0
B -119 10 -399 6 6 6 0 0 0 6c584b Wood 0
B 106.5 5.1 -401.5 23 8.2 3 0 0 0 c4c6cb Concrete 0
B -9 4 -287 6 6 6 0 0 0 6c584b Wood 0
B -9 4 -281 6 6 6 0 0 0 6c584b Wood 0
B -96 4 -310 6 6 6 0 0 0 6c584b Wood 0
B 106 10 -204 6 6 6 0 0 0 6c584b Wood 0
B -3 4 -281 6 6 6 0 0 0 6c584b Wood 0
B -9 8.5 -281 6 3 6 0 0 0 6c584b Wood 0
B 106 10 -209 6 6 6 0 0 0 6c584b Wood 0
B 100 4 -215 6 6 6 0 0 0 6c584b Wood 0
B 112 4 -209 6 6 6 0 0 0 6c584b Wood 0
B 112 4 -204 6 6 6 0 0 0 6c584b Wood 0
B 3 2.5 -281 6 3 6 0 0 0 6c584b Wood 0
B 116.5 5.1 -386 3 8.2 28 0 0 0 c4c6cb Concrete 0
B -99 4.1 -379 6 6 6 0 0 0 6c584b Wood 0
B -99 10.1 -379 6 6 6 0 0 0 6c584b Wood 0
B -60 1 -275 6 6 6 0 0 0 6c584b Wood 0
B 94 4 -210 6 6 6 0 0 0 6c584b Wood 0
B 100 10 -215 6 6 6 0 0 0 6c584b Wood 0
B 137 4 -376 6 6 6 0 0 0 6c584b Wood 0
B 106 4 -209 6 6 6 0 0 0 6c584b Wood 0
B 94 4 -215 6 6 6 0 0 0 6c584b Wood 0
B 112 10 -209 6 6 6 0 0 0 6c584b Wood 0
B -119 4 -399 6 6 6 0 0 0 6c584b Wood 0
B -40 5 -370 20 8 20 0 0 0 7a7d84 DiamondPlate 0
W -71.54 5 -422.87 17 8 14 0 20 0 7a7d84 DiamondPlate 0
B -22.5 5 -365 15 8 50 0 0 0 7a7d84 DiamondPlate 0
W 90 2.2 -355 30 2.4 10 0 -180 0 7a7d84 Concrete 0
B -64.32 5 -390.64 39.14 8 61.29 0 0 0 7a7d84 DiamondPlate 0
B -29.9 17.5 -350 18 7 0.2 0 -90 0 c48454 SmoothPlastic 0
B 130 15.5 -419.9 14 7 0.2 0 -180 0 5686bc SmoothPlastic 0
B 0 1.1 -147 14 0.2 14 0 0 0 6eaa78 SmoothPlastic 0
B 3 1.1 -475 14 0.2 14 0 180 0 6eaa78 SmoothPlastic 0
]],
}

MapViews.All.WIP = {
	camera = { 2755.82544, 11.1, -294, -0.5, 0.15689, -0.8517, 0, 0.98345, 0.18116, 0.86603, 0.09058, -0.49173 },
	parts = [[
B 2889.73 0.5 -309.5 320 1 379 0 0 0 5f6166 Concrete 0
B 2984.73 2.2 -380 40 2.4 40 0 0 0 5686bc SmoothPlastic 0
B 2788.73 1.05 -275 44 0.1 44 0 0 0 c48454 SmoothPlastic 0
B 2929.73 13 -387.5 20 24 25 0 0 0 96989e Concrete 0
B 2843.73 13 -418.5 20 24 31 0 0 0 96989e Concrete 0
B 2770.23 13 -315 41 24 30 0 0 0 96989e Concrete 0
B 2960.73 13 -367 8 24 36 0 0 0 96989e Concrete 0
B 2799.73 13 -130 80 24 20 0 0 0 96989e Concrete 0
B 2954.73 13 -425 30 24 10 0 0 0 96989e Concrete 0
B 2919.73 13 -415 40 24 30 0 0 0 96989e Concrete 0
B 2798.73 13 -483 138 24 46 0 0 0 96989e Concrete 0
B 2843.23 13 -213.5 41 24 87 0 0 0 96989e Concrete 0
B 2907.23 13 -345 19 24 10 0 0 0 96989e Concrete 0
B 2969.73 13 -130 60 24 20 0 0 0 96989e Concrete 0
B 2849.73 13 -390 20 24 20 0 0 0 96989e Concrete 0
B 2852.73 13 -415.5 26 24 25 0 0 0 96989e Concrete 0
B 2970.73 -0.8 -394 28 15.6 18 0 0 0 9fa1ac Concrete 0
B 3014.73 13 -150 30 24 60 0 0 0 96989e Concrete 0
B 3024.73 13 -440 50 24 40 0 0 0 96989e Concrete 0
B 2982.23 2 -287.5 13 2 23 0 0 0 96989e Concrete 0
B 2868.73 13 -284 18 24 12 0 0 0 96989e Concrete 0
B 2824.23 13 -309.5 29 24 63 0 0 0 96989e Concrete 0
B 2834.97 13 -413.01 13.79 24 65 0 20 0 96989e Concrete 0
B 2973.23 17.12 -314.5 33 32.24 31 0 0 0 96989e Concrete 0
B 2849.23 13 -319 21 24 82 0 0 0 96989e Concrete 0
W 2798.28 13 -197.3 24 55.41 50.42 0 90 90 96989e Concrete 0
B 2797.73 13 -241 50 24 32 0 0 0 96989e Concrete 0
B 3019.73 13 -289.5 20 24 101 0 0 0 96989e Concrete 0
B 2928.73 13 -507.5 242 24 21 0 0 0 96989e Concrete 0
W 2867.23 5 -327.33 15 25.34 8 90 0 0 7a7d84 DiamondPlate 0
B 2984.84 11 -425 5.78 20 10 0 0 0 96989e Concrete 0
B 2966.23 13 -287.5 19 24 23 0 0 0 96989e Concrete 0
B 2929.73 13 -260 20 24 60 0 0 0 96989e Concrete 0
B 2975.3 13 -460.77 71 24 10 0 -25 0 96989e Concrete 0
B 2928.23 13 -335 23 24 30 0 0 0 96989e Concrete 0
W 2901.08 13 -174.72 24 9.27 41.23 0 90 90 96989e Concrete 0
B 2974.73 16.96 -258 30 31.92 36 0 0 0 96989e Concrete 0
B 2901.23 13 -194.5 41 24 31 0 0 0 96989e Concrete 0
B 2754.73 13 -151.5 10 24 63 0 0 0 96989e Concrete 0
B 2889.73 13 -125 100 24 10 0 0 0 96989e Concrete 0
B 3039.73 13 -270 20 24 300 0 0 0 96989e Concrete 0
B 2739.73 13 -270 20 24 300 0 0 0 96989e Concrete 0
B 2855.94 13 -428.67 61 24 9 0 -25 0 96989e Concrete 0
B 2918.23 13 -281.5 3 24 37 0 0 0 96989e Concrete 0
B 2984.73 23 -425 30 4 10 0 0 0 96989e Concrete 0
B 2754.73 13 -395 50 24 130 0 0 0 96989e Concrete 0
B 2959.73 13 -170 20 24 20 0 0 0 96989e Concrete 0
B 2829.23 13 -342 19 24 24 0 0 0 96989e Concrete 0
B 2914.73 13 -256 10 24 52 0 0 0 96989e Concrete 0
W 2913.21 13 -290.59 24 7 17.19 0 0 90 96989e Concrete 0
B 2869.73 13 -410.5 60 24 21 0 0 0 96989e Concrete 0
B 2982.73 13 -479 134 24 50 0 0 0 96989e Concrete 0
B 2944.73 13 -165 10 24 10 0 0 0 96989e Concrete 0
B 2949.73 13 -260 20 24 60 0 0 0 96989e Concrete 0
B 2935.73 13 -190 28 24 40 0 0 0 96989e Concrete 0
B 2826.23 13 -357 25 24 6 0 0 0 96989e Concrete 0
B 2995.73 4 -204 6 6 6 0 0 0 6c584b Wood 0
B 2983.73 10 -215 6 6 6 0 0 0 6c584b Wood 0
B 3006.23 5.1 -386 3 8.2 28 0 0 0 c4c6cb Concrete 0
B 2983.73 10 -210 6 6 6 0 0 0 6c584b Wood 0
B 3001.73 4 -204 6 6 6 0 0 0 6c584b Wood 0
B 2995.73 10 -209 6 6 6 0 0 0 6c584b Wood 0
B 3001.73 4 -209 6 6 6 0 0 0 6c584b Wood 0
B 3001.73 10 -209 6 6 6 0 0 0 6c584b Wood 0
B 2752.73 4 -297 6 6 6 0 0 0 6c584b Wood 0
B 2983.73 4 -210 6 6 6 0 0 0 6c584b Wood 0
B 2989.73 10 -210 6 6 6 0 0 0 6c584b Wood 0
B 2983.73 4 -215 6 6 6 0 0 0 6c584b Wood 0
B 2793.73 4 -310 6 6 6 0 0 0 6c584b Wood 0
B 3026.73 4 -376 6 6 6 0 0 0 6c584b Wood 0
B 2989.73 4 -215 6 6 6 0 0 0 6c584b Wood 0
B 2900.73 4 -353 6 6 6 0 0 0 6c584b Wood 0
B 2900.73 10 -353 6 6 6 0 0 0 6c584b Wood 0
B 2829.73 1 -275 6 6 6 0 0 0 6c584b Wood 0
B 2893.23 12.6 -280.5 3 23.2 33 0 90 0 c4c6cb Concrete 0
B 2989.73 10 -215 6 6 6 0 0 0 6c584b Wood 0
B 3001.73 10 -204 6 6 6 0 0 0 6c584b Wood 0
B 2994.73 6.4 -371 6 6 6 0 0 0 6c584b Wood 0
B 2995.73 10 -204 6 6 6 0 0 0 6c584b Wood 0
B 2996.23 5.1 -401.5 23 8.2 3 0 0 0 c4c6cb Concrete 0
B 2995.73 4 -209 6 6 6 0 0 0 6c584b Wood 0
B 2900.73 4 -359 6 6 6 0 0 0 6c584b Wood 0
B 2989.73 4 -210 6 6 6 0 0 0 6c584b Wood 0
B 2867.23 5 -365 15 8 50 0 0 0 7a7d84 DiamondPlate 0
B 2849.73 5 -370 20 8 20 0 0 0 7a7d84 DiamondPlate 0
W 2979.73 2.2 -355 30 2.4 10 0 180 0 7a7d84 Concrete 0
B 3019.73 15.5 -419.9 14 7 0.2 0 180 0 5686bc SmoothPlastic 0
B 2859.83 17.5 -350 18 7 0.2 0 -90 0 c48454 SmoothPlastic 0
B 2892.73 1.1 -475 14 0.2 14 0 180 0 6eaa78 SmoothPlastic 0
B 2889.73 1.1 -147 14 0.2 14 0 0 0 6eaa78 SmoothPlastic 0
]],
}

-- Where the camera is in the picture of that map, if there is one.
function MapViews.camera(name: string): CFrame?
	local view = MapViews.All[name]
	return if view then CFrame.new(table.unpack(view.camera)) else nil
end

-- The parts of the picture of that map, or nil without one.
function MapViews.build(name: string): Model?
	local view = MapViews.All[name]
	if not view then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = name
	for line in string.gmatch(view.parts, "[^\n]+") do
		local f = string.split(line, " ")
		local function at(index: number): number
			return tonumber(f[index]) or 0
		end
		local part = Instance.new("Part")
		part.Shape = if f[1] == "W" then Enum.PartType.Wedge else Enum.PartType.Block
		part.Size = Vector3.new(at(5), at(6), at(7))
		part.CFrame = CFrame.new(at(2), at(3), at(4)) * CFrame.fromOrientation(math.rad(at(8)), math.rad(at(9)), math.rad(at(10)))
		part.Color = Color3.fromHex(f[11])
		part.Material = (Enum.Material :: any)[f[12]]
		part.Transparency = at(13)
		part.Anchored = true
		part.Parent = model
	end
	return model
end

return MapViews
