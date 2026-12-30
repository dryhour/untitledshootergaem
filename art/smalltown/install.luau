-- Puts the small Nuked Town of Quickplay in ServerStorage.SmallMaps. Run in Studio's Edit mode; safe to run again. Made by
-- make_install.py from this template and the lists that layout.py and export.py write. MODEL is art/towers/roblox/smalltown.glb.
-- Textures, crates, the skyline, both spawns and the patio's plants are copies of what the big Nuked Town has, at their own size.
local MODEL = 71800848506081
local PARTS = "Floor Floor PB 25 0.5 -351.5 270 1 295 0;Floor ASite PB -68 1.05 -374 44 0.1 44 0;Floor BSite PB 95 2.2 -380 40 2.4 40 0;Walls Building PB -100 13 -312.5 20 24 215 0;Walls Building PB 150 13 -332.5 20 24 255 0;Walls Building PB -80 13 -215 60 24 20 0;Walls Building PB 0 13 -210 100 24 10 0;Walls Building PB 80 13 -215 60 24 20 0;Walls Building PB 125 13 -235 30 24 60 0;Walls Building PB -82 13 -440 56 24 40 0;Walls Building PB -66 13 -483 88 24 46 0;Walls Building PB 39 13 -507.5 242 24 21 0;Walls Building PB 93 13 -479 134 24 50 0;Walls Building PB 135 13 -440 50 24 40 0;Walls Building PB 85.6 13 -460.8 71 24 10 -25;Walls Building PB -46.5 13 -274.5 41 24 39 0;Walls Building PB 11.5 13 -270 41 24 12 0;Walls Building PB 46 13 -265.5 28 24 21 0;Walls Building PB 55 13 -250 10 24 10 0;Walls Building PB 70 13 -255 20 24 20 0;Walls Building PB -69.5 13 -322 41 24 16 0;Walls Building PB -23 13 -342 14 24 56 0;Walls Building PB -62 13 -356 18 24 8 0;Walls Building PB -62 13 -367.6 18 24 15.2 0;Walls Building PB -49.5 13 -364 7 24 24 0;Walls Building PB 36.5 13 -338 27 24 24 0;Walls Building PB 36.5 13 -301 27 24 10 0;Walls Building PB 40 13 -387.5 20 24 25 0;Walls Building PB 30 13 -415 40 24 30 0;Walls Building PB -16 13 -425 52 24 10 0;Walls Building PB -3 13 -410 26 24 20 0;Walls Building PB -8.5 13 -395 15 24 10 0;Walls Building PB 83.5 17.119 -314.5 33 32.238 31 0;Walls Building PB 83.5 13 -297.5 33 24 3 0;Walls Building PB 130 13 -318 20 24 44 0;Walls Building PB 71 13 -367 8 24 36 0;Walls Building PB 81 4 -394 28 6 18 0;Walls Building PB 65 13 -425 30 24 10 0;Walls Building PB 95 23 -425 30 4 10 0;Walls Building PB 95.11 11 -425 5.79 20 10 0;Cover HalfCover PB 28.5 12.6 -316 3 23.2 20 0;Cover HalfCover PB 106.5 5.1 -401.5 23 8.2 3 0;Cover HalfCover PB 116.5 5.1 -386 3 8.2 28 0;Cover FullCover PB 105 6.4 -371 6 6 6 0;Cover FullCover PB 137 4 -376 6 6 6 0;Cover FullCover PB -49 4 -379 6 6 6 0;Cover FullCover PB -49 10 -379 6 6 6 0;Cover FullCover PB -69 4 -399 6 6 6 0;Cover FullCover PB -69 10 -399 6 6 6 0;Cover FullCover PB -69 4 -405 6 6 6 0;Cover FullCover PB -69 10 -405 6 6 6 0;Cover FullCover PB -87 4 -311 6 6 6 0;Cover FullCover PB -46 4 -317 6 6 6 0;Cover FullCover PB 26 4 -353 6 6 6 0;Cover FullCover PB 26 10 -353 6 6 6 0;Cover FullCover PB 26 4 -359 6 6 6 0;Cover FullCover PB 2 4 -301 6 6 6 0;Cover FullCover PB 2 10 -301 6 6 6 0;Cover FullCover PB 8 4 -301 6 6 6 0;Cover FullCover PB 8 10 -301 6 6 6 0;Cover FullCover PB 83 4 -293 6 6 6 0;Cover FullCover PB 83 10 -293 6 6 6 0;Cover FullCover PB 89 4 -293 6 6 6 0;Cover FullCover PB 89 10 -293 6 6 6 0;Cover FullCover PB 89 4 -287 6 6 6 0;Cover FullCover PB 128 4 -268 6 6 6 0;Cover FullCover PB 134 4 -268 6 6 6 0;Cover FullCover PB 134 10 -268 6 6 6 0;Cover FullCover PB -63 4 -297 6 6 6 0;Cover FullCover PB -57 4 -297 6 6 6 0;Cover FullCover PB 14 2.5 -301 6 3 6 0;Cover FullCover PB 2 4 -324 6 6 6 0;Cover FullCover PB 2 2.5 -318 6 3 6 0;Ramps Catwalk PB -8.5 5 -354 15 8 72 0;Ramps Catwalk PB -23 5 -380 14 8 20 0;Ramps Ramp PW -23 5 -397 14 8 14 0;Ramps Ramp PW 90 2.2 -355 30 2.4 10 180;Spawns AttackerSpawn PB 0 1.1 -232 14 0.2 14 0;Spawns DefenderSpawn PB 3 1.1 -475 14 0.2 14 180;Walls Building PB -8.5 13 -316 15 24 4 0"
local PIECES = "S1 ASite WallConcrete_1_05__0_93__0_82_ -68 1.05 -374;S2 AttackerSpawn WallConcrete 0 1.1 -232;S3 Brick_0_0 BrickPave -27.38 5.479 -372.9;S4 Brick_0_1 BrickPave -45.5 5.479 -272.15;S5 Brick_1_0 BrickPave 61.482 11.331 -401.736;S6 Brick_1_1 BrickPave 15 5.929 -215.06;S7 BSite PatioTile 95 2.2 -380;S8 DefenderSpawn WallConcrete 3 1.1 -475;S9 Details_0_0 Kit -70.938 18.073 -438.986;S10 Details_0_1 Kit -67.998 19.864 -374.32;S11 Details_0_2 Kit -68.605 17.718 -269.5;S12 Details_1_0 Kit 4.559 19.042 -457.955;S13 Details_1_1 Kit -0.573 20.493 -366.592;S14 Details_1_2 Kit -1.67 20.28 -267.278;S15 Details_1_3 Kit 0.015 15.415 -215.681;S16 Details_2_0 Kit 93.403 18.029 -436.157;S17 Details_2_1 Kit 97.4 19.901 -366.48;S18 Details_2_2 Kit 94.436 18.61 -276.837;S19 Floor Ground 25 0.5 -351.5;S20 PatchDark Ground_0_7__0_7__0_72_ 24.99 1.05 -345.936;S21 PatchDust Ground_1__0_93__0_82_ 30.617 1.05 -360.162;S22 Patio Patio 94.954 8.504 -376.453;S23 PatioTop PatioTile 84.65 7.04 -394.35;S24 Ramp BrickPave -8.5 9 -354;S25 Ramp_001 BrickPave -23 9 -380;S26 Ramp_002 BrickPave -23 5 -397;S27 Ramp_003 PatioTile 90 2.2 -355;S28 Roof_0_0 WallConcrete -50 24.864 -410;S29 Roof_0_1 WallConcrete -55.5 24.852 -312.5;S30 Roof_1_0 WallConcrete 39 15.996 -361.5;S31 Roof_1_1 WallConcrete 45 28.879 -272.5;S32 Shell_WallBlock_0_0_0 WallBlock -54.25 19.155 -405.5;S33 Shell_WallBlock_0_0_1 WallBlock -15.485 16.871 -316;S34 Shell_WallBlock_0_1_0 WallBlock 89.667 17.353 -371.75;S35 Shell_WallBlock_0_1_1 WallBlock 56 17.351 -275.9;S36 Shell_WallBrick_0_0_0 WallBrick -45.5 17.355 -424.75;S37 Shell_WallBrick_0_0_1 WallBrick -20 15.4 -213.5;S38 Shell_WallBrick_0_1_0 WallBrick 70.425 17.328 -409.46;S39 Shell_WallBrick_0_1_1 WallBrick 41 14.762 -259.275;S40 Shell_WallConcrete_0_0_0 WallConcrete -17.5 14.8 -342;S41 Shell_WallConcrete_0_0_1 WallConcrete -59.25 19.653 -253.25;S42 Shell_WallConcrete_0_1_0 WallConcrete 70.903 15.4 -421;S43 Shell_WallConcrete_0_1_1 WallConcrete 81.5 18.637 -265.825;S44 Shell_WallConcrete_3_0_0 WallConcrete_0_92__0_89__0_83_ -43.5 18.052 -391.025;S45 Shell_WallConcrete_3_0_1 WallConcrete_0_92__0_89__0_83_ -48.85 14.424 -289.02;S46 Shell_WallConcrete_3_1_0 WallConcrete_0_92__0_89__0_83_ 49.1 19.763 -414.75;S47 Shell_WallConcrete_3_1_1 WallConcrete_0_92__0_89__0_83_ 50.5 19.304 -276;S48 Shell_WallPlaster_0_0_0 WallPlaster -11.5 15.4 -428.5;S49 Shell_WallPlaster_0_0_1 WallPlaster -70 14.8 -266;S50 Shell_WallPlaster_0_1_0 WallPlaster 69.5 18.063 -404.166;S51 Shell_WallPlaster_0_1_1 WallPlaster 130 14.368 -291.5;S52 Shell_WallPlaster_1_0_0 WallPlaster_0_86__0_92__0_88_ -56 19.116 -405.043;S53 Shell_WallPlaster_1_0_1 WallPlaster_0_86__0_92__0_88_ -59.25 13 -314.1;S54 Shell_WallPlaster_1_1_0 WallPlaster_0_86__0_92__0_88_ 82.775 19.762 -411.5;S55 Shell_WallPlaster_1_1_1 WallPlaster_0_86__0_92__0_88_ 79.445 18.149 -220;S56 Shell_WallPlaster_2_0_0 WallPlaster_1__0_88__0_74_ -58.136 17.449 -395.819;S57 Shell_WallPlaster_2_0_1 WallPlaster_1__0_88__0_74_ -91.5 14.8 -280.625;S58 Shell_WallPlaster_2_1_0 WallPlaster_1__0_88__0_74_ 81 19.17 -403;S59 Shell_WallPlaster_2_1_1 WallPlaster_1__0_88__0_74_ 51.5 14.3 -228.5;S60 Spawn_W_Sand Sand -70.5 1.791 -246.5;S61 Spawn_W_Rock Rock -76.8 14.703 -229.9;S62 Spawn_W_Leaf Leaf -70.186 15.914 -243.807;S63 Spawn_W_Kit Kit -81.513 5.425 -244.689;S64 Spawn_W_Camp Camp -73.515 13.126 -241.84;S65 Spawn_M_Patio Patio -32.579 2.68 -445.041;S66 Spawn_M_Kit Kit -28.95 10.757 -443.36;S67 Spawn_M_Camp Camp -27.963 10.751 -444.587;S68 Spawn_M_BrickPave BrickPave -40 1.1 -444"
local PROPS = "Antenna 21.994 29.45 -270.014 22.918 2.3 9.002 0.13;Antenna -23 29.45 -352.015 0 2.3 9.002 0.13;Antenna -80 29.45 -322.015 0 2.3 9.002 0.13;Antenna 29.987 29.45 -408.008 57.296 2.3 9.002 0.13;Antenna 70 29.45 -256.015 0 2.3 9.002 0.13;Antenna 87.987 37.688 -308.008 57.296 2.3 9.002 0.13;BlockA 149 30.99 -321 -90 24 12 14;BlockA -68 30.99 -508 0 24 12 14;BlockA -44 30.99 -508 0 24 12 14;BlockA 10 30.99 -508 0 24 12 14;BlockA 34 30.99 -508 0 24 12 14;BlockA 58 30.99 -508 0 24 12 14;BlockA 112 30.99 -508 0 24 12 14;BlockA -88 30.99 -206.38 180 24 12 14;BlockA 46 30.99 -206.153 180 24 12 14;BlockA 86 30.99 -206.085 180 24 12 14;BlockB -99 36.971 -251 90 24 23.962 14;BlockB -99 36.971 -275 90 24 23.962 14;BlockB -99 36.971 -337 90 24 23.962 14;BlockB -99 36.971 -361 90 24 23.962 14;BlockB 149 36.971 -235 -90 24 23.962 14;BlockB 149 36.971 -265 -90 24 23.962 14;BlockB 149 36.971 -345 -90 24 23.962 14;BlockB 149 36.971 -375 -90 24 23.962 14;BlockB 149 36.971 -399 -90 24 23.962 14;BlockB -14 36.971 -508 0 24 23.962 14;BlockB 82 36.971 -508 0 24 23.962 14;BlockB -16 36.971 -206.258 180 24 23.962 14;BlockC -99 36.99 -223 90 32 24 14;BlockC -99 36.99 -303 90 32 24 14;BlockC -99 36.99 -389 90 32 24 14;BlockC 149 36.99 -293 -90 32 24 14;BlockC 140 36.99 -508 0 32 24 14;BlockC -60 36.99 -206.332 180 32 24 14;BlockD 149 42.907 -215 -90 16 35.835 14;BlockD -36 42.907 -206.292 180 16 35.835 14;BlockD 10 42.907 -206.214 180 16 35.835 14;BlockD 26 42.907 -206.186 180 16 35.835 14;BlockD 66 42.907 -206.119 180 16 35.835 14;BlockD 106 42.907 -206.051 180 16 35.835 14;BlockD 122 42.907 -206.024 180 16 35.835 14;CollapsedC -46.447 43.505 -273.773 0 17.106 37.05 16.454;CollapsedC 24.447 43.505 -416.227 180 17.106 37.05 16.454;CollapsedC 62.553 43.505 -474.773 0 17.106 37.05 16.454;CollapsedC -59.447 43.505 -474.773 0 17.106 37.05 16.454;CollapsedC -75.447 43.505 -438.773 0 17.106 37.05 16.454;CollapsedC 128.553 43.505 -438.773 0 17.106 37.05 16.454;CollapsedC -123.984 51.787 -275.106 68.755 25.659 55.575 24.682;CollapsedC 176.585 51.787 -328.56 -68.755 25.659 55.575 24.682;CollapsedC 11.009 51.787 -546.251 5.73 25.659 55.575 24.682;CollapsedC -70.341 49.935 -173.853 166.158 23.948 51.87 23.036;CollapsedC 170.439 49.935 -453.945 -80.214 23.948 51.87 23.036;CollapsedR -46.057 44.31 -273.576 0 17.425 41.335 16.699;CollapsedR 24.057 44.31 -416.424 180 17.425 41.335 16.699;CollapsedR 62.943 44.31 -474.576 0 17.425 41.335 16.699;CollapsedR -59.057 44.31 -474.576 0 17.425 41.335 16.699;CollapsedR -75.057 44.31 -438.576 0 17.425 41.335 16.699;CollapsedR 128.943 44.31 -438.576 0 17.425 41.335 16.699;Heap 47.117 26.129 -265.747 0 11.843 4.395 10.124;Heap -21.945 26.129 -338.026 57.296 11.843 4.395 10.124;Heap 34.024 26.129 -340.523 114.592 11.843 4.395 10.124;Heap 131.352 26.129 -320.906 51.566 11.843 4.395 10.124;Minaret -126 54 -365 0 12.554 108 13.2;Minaret 178 54 -215 0 12.554 108 13.2;Minaret -20 54 -545 0 12.554 108 13.2;Tank 12 29.2 -270 0 4.3 8.5 4.3;Tank -66 29.2 -322 0 4.3 8.5 4.3;Tank 40 29.2 -388 0 4.3 8.5 4.3;Tank 80 37.438 -315 0 4.3 8.5 4.3;TowerA -160 46.982 -235 11.459 32 95.963 24;TowerA -150 46.982 -520 40.107 32 95.963 24;TowerA 110 46.982 -570 -5.73 32 95.963 24;TowerA 205 46.982 -270 6.875 32 95.963 24;TowerA 50 46.982 -133 0 32 95.963 24;TowerB -176 59 -320 5.73 24 120 24;TowerB 30 59 -590 0 24 120 24;TowerB 218 59 -390 -5.73 24 120 24;TowerB 150 59 -145 17.189 24 120 24;TowerB -130 59 -135 -11.459 24 120 24;TowerC -152 34.963 -405 -5.73 40 71.925 24;TowerC -70 34.963 -575 2.865 40 71.925 24;TowerC 205 34.963 -500 34.377 40 71.925 24;TowerC 215 34.963 -200 0 40 71.925 24;TowerC -50 34.963 -140 5.73 40 71.925 24;Wire 31.076 24.12 -442 -90 26.041 1.397 0.34;Wire -34.875 24.12 -235 90 43.259 1.397 0.34;Wire 14.5 24.12 -394.875 0 33.574 1.397 0.34;Wire 135.125 24.12 -280.5 90 33.574 1.397 0.34;Wire 3.5 24.12 -346.542 0 42.183 1.397 0.34;Wire -80.5 24.12 -363.625 0 20.661 1.397 0.34;Wire 75.125 24.12 -280.5 -90 33.574 1.397 0.34;Wire 36.375 24.12 -316 -90 21.737 1.397 0.34;Wire 2 24.12 -491.75 180 51.867 1.397 0.34;Wire 42.875 24.12 -286 90 21.737 1.397 0.34;Wire 110 24.12 -307.125 180 21.737 1.397 0.34;Wire 86.591 24.12 -441.222 -115 26.739 1.397 0.34;Wire -41.5 24.12 -235 -90 43.259 1.397 0.34"
local SOLIDS = "Block -88.629 13 -228.47 3.993 24 8.541 180 Sandstone;Block -84.686 13 -228.044 3.993 24 7.688 180 Sandstone;Block -80.743 13 -228.524 3.993 24 8.648 180 Sandstone;Block -76.8 13 -228.615 3.993 24 8.831 180 Sandstone;Block -72.857 13 -228.257 3.993 24 8.115 180 Sandstone;Block -68.914 13 -228.352 3.993 24 8.305 180 Sandstone;Block -64.971 13 -224.957 3.993 24 1.515 180 Sandstone;Block -88.1 13 -226 4.05 24 3.801 90 Sandstone;Block -88.101 13 -230 4.05 24 3.798 90 Sandstone;Block -89.171 13 -234 4.05 24 1.657 90 Sandstone;Block -70.5 2.115 -230.6 3.408 2.43 3.408 613.065 Sandstone;Block -66.6 1.609 -228.8 1.988 1.417 1.988 687.549 Sandstone;Wedge -88.48 1.324 -256.75 3.53 0.688 2.541 270 Sand;Wedge -87.614 1.736 -260.25 3.53 1.512 4.272 270 Sand;Wedge -87.743 1.714 -263.75 3.53 1.469 4.015 270 Sand;Wedge -88.437 1.322 -267.25 3.53 0.685 2.627 270 Sand;Block -74 8 -230 1.1 14 1.1 0 Wood;Block -58.5 8 -227.4 1.1 14 1.1 0 Wood;Block -85 5.5 -247 20 9 8.5 90 CorrodedMetal;Block -77 3.15 -234.4 5.8 4.3 3 5.73 Metal;Block -81.6 2.5 -234.6 1.7 3 1.7 0 Metal;Block -82.6 2.5 -236.4 1.7 3 1.7 0 Metal;Block -78.6 2.35 -242 2.9 2.7 2.9 5.73 Wood;Block -78.8 2.35 -245.2 2.9 2.7 2.9 -5.73 Wood;Block -78.7 5.13 -243.6 2.9 2.7 2.9 14.324 Wood;Block -78.5 2.15 -253.4 2.6 2.3 4.2 11.459 Wood;Block -78.9 3.05 -249.6 2.625 4.1 2.625 0 Rubber;Block -65.75 2 -242.2 6.494 2 1 -13.829 Fabric;Block -65.6 2.5 -253.2 1.7 3 1.7 0 Metal;Block -63.4 2.5 -253.6 1.7 3 1.7 0 Metal;Block -31.5 2.6 -456.15 8.6 3.2 2.1 0 WoodPlanks;Block -44.5 2.6 -456.25 8.6 3.2 2.1 0 WoodPlanks;Block -38 2.56 -458.2 1.32 3.12 1.32 0 Slate;Block -51.2 2.495 -458.4 1.265 2.99 1.265 0 Slate;Block -24.2 2.56 -458.2 1.32 3.12 1.32 0 Slate;Block -14 2.56 -431.8 1.32 3.12 1.32 0 Slate;Block -52.3 2.35 -446 2.9 2.7 2.9 2.865 Wood;Block -52.4 2.35 -442.8 2.9 2.7 2.9 -5.73 Wood;Block -52.3 5.13 -444.4 2.9 2.7 2.9 17.189 Wood;Block -52.6 2.5 -449.4 1.7 3 1.7 0 Metal"
local BAYS = "-89.75 13 -341.25 90 22.5 24 0.5;-89.75 13 -386.25 90 22.5 24 0.5;-89.75 13 -258.375 90 22.25 24 0.5;-89.75 13 -302.875 90 22.25 24 0.5;139.775 13 -280.5 -90 31 24 0.45;139.75 13 -390 -90 20 24 0.5;139.75 13 -350 -90 20 24 0.5;-61.1 13 -225.25 -180 17.8 24 0.5;40 13 -215.25 -180 20 24 0.5;0 13 -215.25 -180 20 24 0.5;-40 13 -215.25 -180 20 24 0.5;80 13 -225.25 -180 20 24 0.5;126.1 13 -265.225 -180 27.8 24 0.45;109.75 13 -253.9 -90 17.8 24 0.5;-53.75 13 -450 90 20 24 0.5;-81 13 -419.75 -0 18 24 0.5;-21.75 13 -487.75 90 18.5 24 0.5;14 13 -496.75 -0 24 24 0.5;37.503 13 -453.75 -0 18.605 24 0.5;78.013 13 -453.75 -0 20.805 24 0.5;25.75 13 -465.85 -90 19.3 24 0.5;109.825 23 -436.96 -90 13.919 4 0.35;99.058 13 -448.759 -25 23.965 24 0.45;-37.35 13 -294.25 -180 18.3 24 0.5;-25.75 13 -283.15 90 17.3 24 0.5;-55.65 13 -254.75 -0 18.3 24 0.5;-67.25 13 -265.85 -90 17.3 24 0.5;2.35 13 -263.75 -0 18.3 24 0.5;47.4 13 -276.25 -180 20.8 24 0.5;3.6 13 -276.25 -180 20.8 24 0.5;42.1 13 -254.775 -0 15.8 24 0.45;80.225 13 -255 90 15.6 24 0.45;-60.35 13 -330.25 -180 18.3 24 0.5;-48.775 13 -322 90 11.6 24 0.45;-79.75 13 -313.75 -0 20.5 24 0.5;-23 13 -370.225 -180 9.6 24 0.45;-15.75 13 -324.433 90 16.467 24 0.5;-15.75 13 -359.567 90 16.467 24 0.5;-30.25 13 -359.567 -90 16.467 24 0.5;-30.25 13 -324.433 -90 16.467 24 0.5;-58.5 13 -351.775 -0 20.6 24 0.45;-45.775 13 -364 90 19.6 24 0.45;22.775 13 -338 -90 19.6 24 0.45;36.5 13 -306.225 -180 22.6 24 0.45;36.5 13 -295.775 -0 22.6 24 0.45;50.25 13 -408.75 90 22.5 24 0.5;29.775 13 -388.6 -90 22.8 24 0.45;-16.225 13 -406.1 -90 27.8 24 0.45;-8.5 13 -389.775 -0 10.6 24 0.45;90.65 13 -330.25 -180 14.3 24 0.5;66.75 13 -320.4 -90 14.8 24 0.5;100.25 13 -305.6 90 14.8 24 0.5;90.65 13 -295.75 -0 14.3 24 0.5;131.1 13 -340.225 -180 17.8 24 0.45;131.1 13 -295.775 -0 17.8 24 0.45;66.75 13 -374.9 -90 15.8 24 0.5;49.5 13 -430.25 -180 20.333 24 0.5;8.833 13 -430.25 -180 20.333 24 0.5;-30.733 13 -430.25 -180 18.133 24 0.5;95 23 -430.175 -180 30 4 0.35;95 23 -419.825 -0 30 4 0.35"
local NORTH = Vector3.new(0, 0, -85) -- the attackers' camp is that much nearer here
local town = game:GetService("ReplicatedStorage").Assets.Maps["Nuked Town"]
local store = game:GetService("ServerStorage")
local SKIN = { -- what each material of the model is copied from
	WallConcrete = "Roof_0_0", WallConcrete_0_92__0_89__0_83_ = "Shell_WallConcrete_0_0_0", WallPlaster = "Shell_WallPlaster_1_0_0",
	WallPlaster_1__0_88__0_74_ = "Shell_WallPlaster_2_0_0", WallPlaster_0_86__0_92__0_88_ = "Shell_WallPlaster_3_0_0", WallBlock = "Shell_WallBlock_1_0_0",
	WallBrick = "Shell_WallBrick_1_0_0", Kit = "Details_0_0", BrickPave = "Brick_0_0", PatioTile = "BSite", Patio = "Patio", Ground = "Floor",
	Ground_0_7__0_7__0_72_ = "PatchDark", Ground_1__0_93__0_82_ = "PatchDust", WallConcrete_1_05__0_93__0_82_ = "ASite",
	Camp = "Spawn_D1_Camp", Leaf = "Spawn_A2_Leaf", Rock = "Spawn_A2_Rock", Sand = "Spawn_A2_Sand",
}
local function rows(text: string): { { any } }
	local list = {}
	for row in text:gmatch("[^;]+") do
		local v: { any } = row:split(" ")
		for i, each in v do
			v[i] = tonumber(each) or each
		end
		table.insert(list, v)
	end
	return list
end
local function at(v: { any }, i: number): Vector3
	return Vector3.new(v[i], v[i + 1], v[i + 2])
end
local map = Instance.new("Folder")
map.Name = town.Name
for name, value in town:GetAttributes() do
	map:SetAttribute(name, value)
end
map:SetAttribute("Small", true)
local function folder(name: string): Instance
	local new = Instance.new(town[name].ClassName)
	new.Name = name
	if new:IsA("Model") then
		new.ModelStreamingMode = town[name].ModelStreamingMode
	end
	new.Parent = map
	return new
end
local look = folder("Look")
local function still(p)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
end

-- the shape: what stops people and shots, not drawn
local folders = {}
for _, name in { "Floor", "Walls", "Ramps", "Spawns", "Cover", "Signs", "Callouts", "TeamWalls", "RoofBarriers", "ClothColliders" } do
	folders[name] = folder(name)
end
local wall, prop
for _, p in town.Walls:GetChildren() do
	if p.Name == "Building" and p.Transparency == 0 and p.Material == Enum.Material.Concrete and p:IsA("Part") and p.Shape == Enum.PartType.Block then
		wall = p
	elseif p.Name == "Prop" and p.ClassName == "Part" then
		prop = p
	end
end
local crates = {}
for _, p in town.Cover:GetChildren() do
	if p.Name == "FullCover" and (p.Size - Vector3.one * 6).Magnitude < 0.01 then
		crates[p.MaterialVariant] = p
	end
end
for _, v in rows(PARTS) do
	local pos, size = at(v, 4), at(v, 7)
	local from
	if v[1] == "Cover" then
		if v[2] == "HalfCover" then
			for _, p in town.Cover:GetChildren() do
				if p.Name == "HalfCover" and (p.Size - size).Magnitude < 0.2 then
					from = p
				end
			end
		else
			from = if (math.round(pos.X * 7 + pos.Y * 3 + pos.Z * 5) % 5) < 3 then crates["Towers Crate"] else crates["Towers Crate Green"]
		end
	elseif v[1] == "Walls" then
		from = wall
	elseif v[1] == "Ramps" then
		for _, p in town.Ramps:GetChildren() do
			if p.Name == v[2] and p.ClassName == (if v[3] == "PW" then "WedgePart" else "Part") and (p.Material == Enum.Material.Concrete) == (pos.X == 90) then
				from = p
			end
		end
	else
		from = town[v[1]][v[2]]
	end
	local new = from:Clone()
	new.Size, new.CFrame = size, CFrame.new(pos) * CFrame.Angles(0, math.rad(v[10]), 0)
	new.Parent = folders[v[1]]
end
local bay
for _, p in town.Walls:GetChildren() do
	if p.Name == "Building" and p.Transparency == 1 and p.ClassName == "Part" then
		bay = p
	end
end
for _, v in rows(BAYS) do -- where a house front stands half a stud out from its wall
	local new = bay:Clone()
	new.Size, new.CFrame = at(v, 5), CFrame.new(at(v, 1)) * CFrame.Angles(0, math.rad(v[4]), 0)
	new.Parent = folders.Walls
end
for _, v in rows(SOLIDS) do
	local new = Instance.new(if v[1] == "Wedge" then "WedgePart" else "Part")
	new.Name, new.Anchored, new.Transparency, new.CastShadow = "Prop", true, 1, false
	new.TopSurface, new.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	new.Material, new.CollisionGroup = Enum.Material[v[9]], prop.CollisionGroup
	new.Size, new.CFrame = at(v, 5), CFrame.new(at(v, 2)) * CFrame.Angles(0, math.rad(v[8]), 0)
	new.Parent = folders.Walls
end
for _, p in town.Walls:GetChildren() do -- what stands in both spawns
	if p.Name == "Prop" then
		local by = if p.Position.Z > -180 and p.Position.X > -66 then NORTH elseif p.Position.Z < -430 and p.Position.X > -22 then Vector3.zero else nil
		if by then
			local new = p:Clone()
			new.CFrame += by
			new.Parent = folders.Walls
		end
	end
end
for name, cframe in { ["Sign A"] = town.Signs["Sign A"].CFrame + Vector3.new(50, 0, 0), ["Sign B"] = town.Signs["Sign B"].CFrame, ["Sign CATWALK"] = town.Signs["Sign CATWALK"].CFrame + Vector3.new(14, 0, 0) } do
	local new = town.Signs[name]:Clone()
	new.CFrame = cframe
	new.Parent = folders.Signs
end
for name, place in { Mid = Vector3.new(11, 3, -318), ["Top Mid"] = Vector3.new(12, 3, -380), ["A Link"] = Vector3.new(-39, 3, -320), ["B Link"] = Vector3.new(58, 3, -312), ["A Main"] = Vector3.new(-78, 3, -290), ["B Main"] = Vector3.new(110, 3, -312), ["B Back"] = Vector3.new(125, 3, -410) } do
	local new = town.Callouts[name]:Clone()
	new.Position = place
	new.Parent = folders.Callouts
end
local WALLS = { -- side, where the barrier stands on the big map (x, z), and here
	{ "Attacker", 95, -166, 95, -251 }, { "Attacker", -128.5, -233, -78.5, -262 }, { "Attacker", -17.5, -184, -17.5, -269 },
	{ "Defender", 45, -362.5, 45, -362.5 }, { "Defender", 110, -327, 110, -327 }, { "Defender", 58.5, -327, 58.5, -328 }, { "Defender", -89.5, -326, -39.5, -326 }, { "Defender", -34, -370, -18.5, -380 },
}
for _, side in town.TeamWalls:GetChildren() do
	local new = Instance.new(side.ClassName)
	new.Name = side.Name
	for name, value in side:GetAttributes() do
		new:SetAttribute(name, value)
	end
	new.Parent = folders.TeamWalls
	for _, p in side:GetChildren() do
		for _, w in WALLS do
			if w[1] == side.Name and math.abs(p.Position.X - w[2]) < 0.6 and math.abs(p.Position.Z - w[3]) < 0.6 then
				local b = p:Clone()
				local by = Vector3.new(w[4] - w[2], 0, w[5] - w[3])
				b.CFrame += by
				for _, c in b:GetDescendants() do
					if c:IsA("BasePart") then
						c.CFrame += by
					end
				end
				b.Parent = new
			end
		end
	end
end
local roofs = town.RoofBarriers:GetChildren()[1]:Clone()
roofs.Size, roofs.CFrame = Vector3.new(310, roofs.Size.Y, 360), CFrame.new(25, roofs.Position.Y, -355)
roofs.Parent = folders.RoofBarriers
town.LoadingCamera:Clone().Parent = map -- (it looks at B, which is where it was)
local areas = Instance.new("Folder")
areas.Name = "SpawnAreas" -- where each team can still buy after the buy phase, until they walk out (MatchService)
for _, a in { { "Attackers", -92, -255, 60, -205 }, { "Attackers", 60, -251, 112, -205 }, { "Attackers", -92, -262, -62, -255 }, { "Attackers", -30, -269, -5, -255 }, { "Attackers", -5, -264, 60, -255 }, { "Defenders", -56, -500, 50, -430 } } do
	local p = Instance.new("Part")
	p.Name, p.Transparency, p.CastShadow = a[1], 1, false
	still(p)
	p.Size, p.Position = Vector3.new(a[4] - a[2], 1, a[5] - a[3]), Vector3.new((a[2] + a[4]) / 2, 1, (a[3] + a[5]) / 2)
	p.Parent = areas
end
areas.Parent = map
-- What stops people at low things (a folder "Ledges" of invisible parts in the map). A body only touches the world from its hips
-- up (2.72 studs: CharacterCollider), so it walked through the edge of B, crates and sandbags; and the rock behind the attackers'
-- camp and the pots on B had nothing solid in them. Only people meet these (CharacterCollider.fitMap): shots, grenades, sight and
-- the bots' paths are as they were. `TOP` is over the hips and under what a jump clears, so all of it can still be jumped onto.
-- Studio, Edit mode; safe to run again. The small Nuked Town gets it from install.luau; for the full one, run this with
-- ledges(game.ReplicatedStorage.Assets.Maps["Nuked Town"]) after it. Another map needs its own B, POTS and ROCK.
local TOP, FLOOR = 4.15, 1
local B = { -- the edge of B, but for its ramp: x, z from, to
	{ 105, 115, -360.6, -360 }, { 114.4, 115, -400, -360.6 }, { 95, 114.4, -400, -399.4 },
}
local POTS = { -- on B: x, z from, to
	{ 75.1, 77, -384.9, -383 }, { 77.3, 78.5, -384.7, -383.6 }, { 113.1, 114.9, -399.8, -398 }, { 111.8, 113, -399.8, -398.6 }, { 113.7, 114.8, -398, -396.6 },
	{ 95.1, 96.9, -399.9, -398.1 }, { 97, 98.2, -399.9, -398.7 }, { 75.2, 76.8, -361.9, -360.3 }, { 75.4, 76.6, -363.6, -362.3 }, { 75, 75.8, -374.6, -370.4 },
}
local ROCK = { -- the small map's, by the attackers' camp
	{ -90, -86, -235.1, -229 }, { -86, -78, -234, -229 }, { -78, -70, -234.2, -229 }, { -70, -66, -234, -229 }, { -66, -64, -231.9, -225 },
}
local function ledges(map: Instance)
	local old = map:FindFirstChild("Ledges")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Ledges"
	local function add(cframe: CFrame, size: Vector3, through: boolean)
		local p = Instance.new("Part")
		p.Name, p.Anchored, p.Transparency, p.CastShadow, p.CanTouch, p.AudioCanCollide = "Ledge", true, 1, false, false, false
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Size, p.CFrame = size, cframe
		if through then -- (paths go by what is there already)
			local modifier = Instance.new("PathfindingModifier")
			modifier.PassThrough = true
			modifier.Parent = p
		end
		p.Parent = folder
	end
	local function boxes(list: { { number } }, from: number, to: number, through: boolean)
		for _, b in list do
			add(CFrame.new((b[1] + b[2]) / 2, (from + to) / 2, (b[3] + b[4]) / 2), Vector3.new(b[2] - b[1], to - from, b[4] - b[3]), through)
		end
	end
	boxes(B, FLOOR, TOP, true)
	boxes(POTS, 3.4, 6.6, false)
	if map:GetAttribute("Small") then
		boxes(ROCK, FLOOR, 14, false)
	end
	for _, p in map:FindFirstChild("Walls"):GetChildren() do -- crates, barrels, sandbags: the same box, up to TOP
		if p.Name == "Prop" and p.ClassName == "Part" and p.CFrame.UpVector.Y > 0.99 then
			local top, bottom = p.Position.Y + p.Size.Y / 2, p.Position.Y - p.Size.Y / 2
			if top >= FLOOR + 1.75 and top <= FLOOR + 3 and bottom < FLOOR + 0.3 then
				add(p.CFrame + Vector3.yAxis * ((FLOOR + TOP) / 2 - p.Position.Y), Vector3.new(p.Size.X - 0.1, TOP - FLOOR, p.Size.Z - 0.1), true)
			end
		end
	end
	folder.Parent = map
	return #folder:GetChildren()
end
ledges(map)

-- the look
local pieces = {}
for _, v in rows(PIECES) do
	pieces[v[1]] = v
end
local model = game:GetService("InsertService"):LoadAsset(MODEL)
for _, p in model:GetDescendants() do
	local a = p:IsA("MeshPart") and pieces[p.Name]
	if a then
		local from = town.Look:FindFirstChild(SKIN[a[3]])
		p:ClearAllChildren()
		still(p)
		p.CFrame = CFrame.new(at(a, 4)) * CFrame.Angles(0, math.pi, 0) -- (the importer turns every mesh half round)
		p.Name, p.Material, p.Color, p.Reflectance = a[2], from.Material, from.Color, from.Reflectance
		p.CastShadow = if a[2]:find("^Spawn_") then from.CastShadow else a[2]:find("^Shell") ~= nil or a[2]:find("^Roof") ~= nil or a[2] == "Patio"
		p.CollisionFidelity = Enum.CollisionFidelity.Box
		p.RenderFidelity = if a[3] == "Leaf" then Enum.RenderFidelity.Precise else from.RenderFidelity
		from:FindFirstChildOfClass("SurfaceAppearance"):Clone().Parent = p
		p.Parent = look
		pieces[p.Name] = nil
	end
end
model:Destroy()
for _, v in rows(PROPS) do
	if v[1] ~= "Wire" then -- (the wires are cloth: below)
		local p = town.Look:FindFirstChild(v[1]):Clone()
		still(p)
		p.Size, p.CFrame = at(v, 6), CFrame.new(at(v, 2)) * CFrame.Angles(0, math.rad(v[5]) + math.pi, 0)
		p.Parent = look
	end
end
local WIRES = { Wire_Mid_8 = Vector3.zero, Wire_Mid_10 = Vector3.zero, Wire_Mid_11 = Vector3.zero, Wire_Mid_12 = NORTH, -- by how much each one moves
	Wire_Mid_13 = Vector3.new(7, 0, -24.6), Wire_Mid_4 = Vector3.new(7.6, 0, -36.5), Wire_Mid_6 = Vector3.new(14.5, 0, 10), Wire_Mid_9 = Vector3.new(0, 0, 24.1), Wire_Mid_2 = Vector3.new(50, 0, 0) }
local moved: { [string]: Vector3 } = {}
for _, p in town.Look:GetChildren() do
	local n = p.Name
	local by = WIRES[n]
	if n:find("^Spawn_A[13]_") or n:find("^%a+_A[13]_%d") or n == "Spawn_AF_Rock" then
		by = NORTH
	elseif n:find("^Spawn_D[12]_") or n:find("^%a+_D[12]_%d") or (n:find("_Mid_%d") and not n:find("^Wire")) then
		by = Vector3.zero
	end
	if by then
		local new = p:Clone()
		new.CFrame += by
		new.Parent = look
		moved[n] = by
	end
end
for _, p in town.ClothColliders:GetChildren() do
	local by = moved[p.Name]
	if by then
		local new = p:Clone()
		new.CFrame += by
		new.Parent = folders.ClothColliders
	end
end

local holder = store:FindFirstChild("SmallMaps") or Instance.new("Folder")
holder.Name = "SmallMaps"
if holder:FindFirstChild(map.Name) then
	holder[map.Name]:Destroy()
end
map.Parent = holder
holder.Parent = store
local count = {}
for _, f in map:GetChildren() do
	table.insert(count, `{f.Name} {#f:GetDescendants()}`)
end
return table.concat(count, ", ")
