-- Puts the small La Vida of Quickplay in ServerStorage.SmallMaps. Studio, Edit mode; safe to run again. Made by make_install.py from this
-- template and the lists of solids.py and make.py's town. MODELS are work/town_1.glb and town_2.glb, uploaded.
-- Textures, crates, barriers, signs and lamps are copies of what the big La Vida has, at their own size.
local MODELS: { number } = { 134796078250830, 70742196485629 }
local PARTS = "Floor Floor P 1828.3 0.5 -438.475 174.9 1 9.9 0 0 0;Floor Floor P 1877.8 0.5 -379.625 273.9 1 107.8 0 0 0;Floor Floor P 1752.95 0.5 -315.275 24.2 1 20.9 0 0 0;Floor Floor P 1926.2 0.5 -315.275 177.1 1 20.9 0 0 0;Floor Floor P 1756.25 0.5 -295.2 30.8 1 19.25 0 0 0;Floor Floor P 1926.2 0.5 -295.2 177.1 1 19.25 0 0 0;Floor Floor P 1766.15 0.5 -277.05 50.6 1 17.05 0 0 0;Floor Floor P 1925.1 0.5 -277.05 179.3 1 17.05 0 0 0;Floor Floor P 1866.25 0.5 -258.075 250.8 1 20.9 0 0 0;Floor Floor P 1825.55 0.5 -234.425 134.2 1 26.4 0 0 0;Floor Floor P 1972.95 0.5 -234.425 33 1 26.4 0 0 0;Floor Floor P 1873.95 0.5 -198.125 231 1 46.2 0 0 0;Floor ASite P 1787.88 1.05 -366.15 35.75 0.1 36.85 0 0 0;Floor Site P 1813.72 1.05 -354.05 15.95 0.1 12.65 0 0 0;Floor BSite P 1988.35 1.05 -358.175 31.9 0.1 33 0 0 0;Floor Site P 1958.92 1.05 -348.55 26.95 0.1 13.75 0 0 0;Walls Building P 1786.5 12.505 -446.725 106.7 25.01 11 0 0 0;Walls Building P 1816.75 12.51 -436.275 46.2 25.02 9.9 0 0 0;Walls Building P 1738.1 12.515 -373.025 9.9 25.03 136.4 0 0 0;Walls Building P 1738.1 12.52 -286.95 9.9 25.04 35.75 0 0 0;Walls Building P 1738.1 12.525 -217.65 9.9 25.05 102.85 0 0 0;Walls Building P 1751.85 12.53 -205.275 17.6 25.06 78.1 0 0 0;Walls Building P 1968 12.535 -441.775 108.9 25.07 20.9 0 0 0;Walls Building P 2017.5 12.54 -369.175 9.9 25.08 124.3 0 0 0;Walls Building P 2017.5 12.545 -236.625 9.9 25.09 140.8 0 0 0;Walls Building P 1999.9 12.55 -208.025 25.3 25.1 83.6 0 0 0;Walls Building P 2001 12.555 -269.075 23.1 25.11 38.5 0 0 0;Walls Building P 1751.85 12.56 -359.825 17.6 25.12 5.5 0 0 0;Walls Building P 1763.67 12.565 -364.5 6.05 25.13 14.85 0 0 0;Walls Building P 1771.1 12.57 -400.525 16.5 25.14 26.4 0 0 0;Walls Building P 1817.58 12.575 -400.525 44.55 25.15 26.4 0 0 0;Walls Building P 1822.8 12.58 -368.075 34.1 25.16 15.4 0 0 0;Walls Building P 1830.78 12.585 -344.15 18.15 25.17 32.45 0 0 0;Walls Building P 1801.35 12.59 -316.375 77 25.18 23.1 0 0 0;Walls Building P 1804.65 12.595 -298.5 70.4 25.19 12.65 0 0 0;Walls Building P 1818.67 12.6 -286.95 98.45 25.2 10.45 0 0 0;Walls Building P 1818.4 12.605 -277.6 58.3 25.21 8.25 0 0 0;Walls Building P 1808.22 12.61 -269.35 37.95 25.22 8.25 0 0 0;Walls Building P 1799.7 12.615 -261.925 20.9 25.23 6.6 0 0 0;Walls Building P 1923.72 12.62 -235.525 69.85 25.24 28.6 0 0 0;Walls Building P 1907.78 12.625 -255.875 37.95 25.25 12.1 0 0 0;Walls Building P 1914.65 12.63 -277.05 24.2 25.26 30.25 0 0 0;Walls Building P 1862.12 12.635 -229.475 53.35 25.27 16.5 0 0 0;Walls Building P 1825.55 12.64 -225.625 19.8 25.28 8.8 0 0 0;Walls Building P 1808.78 12.645 -222.875 13.75 25.29 3.3 0 0 0;Walls Building P 1876.97 12.65 -242.125 23.65 25.3 8.8 0 0 0;Walls Building P 1828.85 12.655 -231.675 13.2 25.31 3.3 0 0 0;Walls Building P 1812.9 12.66 -226.175 5.5 25.32 3.3 0 0 0;Walls Building P 1748 12.665 -249.825 9.9 25.33 11 0 0 0;Walls Building P 1886.05 12.67 -379.075 55 25.34 29.7 0 0 0;Walls Building P 1921.53 12.675 -381.275 15.95 25.35 34.1 0 0 0;Walls Building P 1921.53 12.68 -423.075 15.95 25.36 16.5 0 0 0;Walls Building P 1926.2 12.685 -326.55 22 25.37 30.25 0 0 0;Walls Building P 1955.35 12.69 -291.075 13.2 25.38 40.7 0 0 0;Walls Building P 1940.22 12.695 -309.225 17.05 25.39 4.4 0 0 0;Walls Building P 1958.1 12.7 -365.05 28.6 25.4 19.25 0 0 0;Walls Building P 1967.17 12.705 -390.625 46.75 25.41 31.9 0 0 0;Walls Building P 1985.05 12.71 -318.3 19.8 25.42 22.55 0 0 0;Walls Building P 1968.55 12.715 -309.225 13.2 25.43 4.4 0 0 0;Walls Building P 1747.37 12.72 -253.513 30.37 25.44 11 0 -54.583 0;Walls Building P 1785.9 12.725 -279.867 32.562 25.45 16.5 0 -52.549 0;Walls Building P 1828.57 12.73 -269.962 81.319 25.46 8.8 0 22.089 0;Walls Building P 1839.96 12.735 -239.284 107.549 25.47 4.95 0 22.237 0;Walls Building P 1861.81 12.74 -243.153 64.182 25.48 14.3 0 22.257 0;Walls SeaGlass P 1876.7 13 -446.725 73.7 24 11 0 0 0;Walls GlassSill P 1876.7 1.75 -446.725 73.9 3.5 11.2 0 0 0;Walls GlassTop P 1876.7 20.25 -446.725 73.9 10.5 11.2 0 0 0;Walls GlassPier P 1841.5 9.25 -446.725 3.6 11.5 11.3 0 0 0;Walls GlassPier P 1864.97 9.25 -446.725 3.6 11.5 11.3 0 0 0;Walls GlassPier P 1888.43 9.25 -446.725 3.6 11.5 11.3 0 0 0;Walls GlassPier P 1911.9 9.25 -446.725 3.6 11.5 11.3 0 0 0;Walls SeaGlass P 1873.95 13 -171.725 226.6 24 11 0 0 0;Walls GlassSill P 1873.95 1.75 -171.725 226.8 3.5 11.2 0 0 0;Walls GlassTop P 1873.95 20.25 -171.725 226.8 10.5 11.2 0 0 0;Walls GlassPier P 1762.3 9.25 -171.725 3.6 11.5 11.3 0 0 0;Walls GlassPier P 1787.11 9.25 -171.725 3.6 11.5 11.3 0 0 0;Walls GlassPier P 1811.92 9.25 -171.725 3.6 11.5 11.3 0 0 0;Walls GlassPier P 1836.73 9.25 -171.725 3.6 11.5 11.3 0 0 0;Walls GlassPier P 1861.54 9.25 -171.725 3.6 11.5 11.3 0 0 0;Walls GlassPier P 1886.36 9.25 -171.725 3.6 11.5 11.3 0 0 0;Walls GlassPier P 1911.17 9.25 -171.725 3.6 11.5 11.3 0 0 0;Walls GlassPier P 1935.98 9.25 -171.725 3.6 11.5 11.3 0 0 0;Walls GlassPier P 1960.79 9.25 -171.725 3.6 11.5 11.3 0 0 0;Walls GlassPier P 1985.6 9.25 -171.725 3.6 11.5 11.3 0 0 0;Ramps Boardwalk P 1936.65 1.75 -414.825 14.3 1.5 33 0 0 0;Ramps Boardwalk P 1978.17 1.75 -418.95 68.75 1.5 24.75 0 0 0;Ramps Boardwalk P 2001.55 1.75 -390.625 22 1.5 31.9 0 0 0;Ramps Boardwalk P 1956.17 1.75 -326.55 37.95 1.5 30.25 0 0 0;Ramps Terrace P 1893.2 6 -357.625 72.6 10 13.2 0 0 0;Ramps Terrace P 1898.7 6 -346.35 61.6 10 9.35 0 0 0;Ramps Terrace P 1937.47 6 -352.95 15.95 10 22.55 0 0 0;Ramps Terrace P 1787.33 5 -391.725 15.95 8 8.8 0 0 0;Ramps Ramp W 1787.33 5 -404.925 15.95 8 17.6 0 0 0;Ramps Ramp W 1921.53 1.75 -406.575 16.5 1.5 15.95 0 90 0;Ramps Ramp W 1936.65 6.75 -381.275 14.3 8.5 34.1 0 0 0;Walls Roof P 1900.35 29.2 -341.675 95.7 0.9 21.49 13.454 0 0;Walls Roof P 1900.35 29.2 -362.575 95.7 0.9 21.49 -13.454 0 0;Walls RoofPost P 1870.1 18.7 -343.325 1.21 15.4 1.21 0 0 0;Walls RoofPost P 1899.25 18.7 -343.325 1.21 15.4 1.21 0 0 0;Look Lamp Q 1877.25 19.2 -352.125 2.4 0.3 2.4 0 0 0;Look Lamp Q 1904.75 19.2 -352.125 2.4 0.3 2.4 0 0 0;Look Lamp Q 1933.9 19.2 -352.125 2.4 0.3 2.4 0 0 0;Cover FullCover P 1765.33 4 -427.475 4.95 6 5.5 20.35 -4.4 0;Cover FullCover P 1765.33 4 -421.975 4.95 6 5.5 20.35 -4.4 0;Cover FullCover P 1765.33 10 -421.975 4.95 6 5.5 20.35 -4.4 0;Cover FullCover P 1765.33 4 -416.475 4.95 6 5.5 20.35 -4.4 0;Cover FullCover P 1765.33 10 -416.475 4.95 6 5.5 20.35 -4.4 0;Cover FullCover P 1770.28 4 -427.475 4.95 6 5.5 20.35 -4.4 0;Cover FullCover P 1770.28 4 -421.975 4.95 6 5.5 20.35 -4.4 0;Cover FullCover P 1770.28 4 -416.475 4.95 6 5.5 20.35 -4.4 0;Cover FullCover P 1770.28 10 -416.475 4.95 6 5.5 20.35 -4.4 0;Cover FullCover P 1859.24 2.75 -348.688 5.775 3.5 4.675 -14.85 3.85 0;Cover FullCover P 1859.24 2.75 -344.012 5.775 3.5 4.675 -14.85 3.85 0;Cover FullCover P 1865.01 4.5 -348.688 5.775 7 4.675 -14.85 3.85 0;Cover FullCover P 1865.01 4.5 -344.012 5.775 7 4.675 -14.85 3.85 0;Cover FullCover P 1842.6 4 -302.075 5.5 6 6.6 -19.8 -8.8 0;Cover FullCover P 1842.6 4 -295.475 5.5 6 6.6 -19.8 -8.8 0;Cover FullCover P 1842.6 10 -295.475 5.5 6 6.6 -19.8 -8.8 0;Cover FullCover P 1848.1 4 -302.075 5.5 6 6.6 -19.8 -8.8 0;Cover FullCover P 1848.1 4 -295.475 5.5 6 6.6 -19.8 -8.8 0;Cover FullCover P 1870.38 4 -291.212 4.95 6 5.225 -14.3 -8.8 0;Cover FullCover P 1870.38 10 -291.212 4.95 6 5.225 -14.3 -8.8 0;Cover FullCover P 1870.38 4 -285.988 4.95 6 5.225 -14.3 -8.8 0;Cover FullCover P 1875.33 4 -291.212 4.95 6 5.225 -14.3 -8.8 0;Cover FullCover P 1875.33 4 -285.988 4.95 6 5.225 -14.3 -8.8 0;Cover FullCover P 2008.7 5.5 -382.512 7.7 6 5.225 -59.95 -14.85 0;Cover FullCover P 2008.7 5.5 -377.288 7.7 6 5.225 -59.95 -14.85 0;Cover FullCover P 2009.25 2.5 -339.338 6.6 3 5.775 -70.4 5.5 0;Cover FullCover P 2009.25 2.5 -333.562 6.6 3 5.775 -70.4 5.5 0;Cover FullCover P 2005.54 4 -311.15 4.675 6 8.25 -46.2 -4.95 0;Cover FullCover P 2010.21 4 -311.15 4.675 6 8.25 -46.2 -4.95 0;TeamWalls/Attacker Barriers B 1774.12 13 -255.6 39.499 24 4 0 33.465 0;TeamWalls/Attacker Barriers B 1820.6 13 -247.9 27.257 24 4 0 -68.199 0;TeamWalls/Attacker Barriers B 1972.95 13 -236.075 29.2 24 4 0 -0 0;TeamWalls/Defender Barriers B 1765.6 13 -342.5 29.75 24 4 0 -90 0;TeamWalls/Defender Barriers B 1849.2 13 -365.875 19.3 24 4 0 -0 0;TeamWalls/Defender Barriers B 1926.75 13 -352.95 26.45 24 4 0 -90 0;TeamWalls/Defender Barriers B 2003.75 13 -325.725 18.2 24 4 0 -0 0;Spawns DefenderSpawn S 1876.7 1.1 -428.025 14 0.2 14 0 180 0;Spawns AttackerSpawn S 1869 1.1 -194.825 14 0.2 14 0 0 0;Callouts A_Main C 1752.95 3 -342.225 2 2 2 0 0 0;Callouts A_Lobby C 1756.25 3 -287.225 2 2 2 0 0 0;Callouts A_Window C 1787.05 3 -391.725 2 2 2 0 0 0;Callouts A_Back C 1752.95 3 -414.825 2 2 2 0 0 0;Callouts A_Link C 1848.65 3 -381.275 2 2 2 0 0 0;Callouts Mid C 1879.45 3 -315.825 2 2 2 0 0 0;Callouts Tunnel C 1837.65 3 -252.575 2 2 2 0 0 0;Callouts Catwalk C 1895.4 3 -353.225 2 2 2 0 0 0;Callouts B_Deck C 1955.9 3 -326.825 2 2 2 0 0 0;Callouts B_Lane C 1980.65 3 -419.225 2 2 2 0 0 0;Callouts B_Lobby C 1975.7 3 -274.575 2 2 2 0 0 0;Callouts B_Main C 2003.75 3 -296.575 2 2 2 0 0 0;Callouts B_Side C 2006.5 3 -357.075 2 2 2 0 0 0;Signs Sign_A G 1771.1 16 -386.875 12 7 0.2 0 180 0;Signs Sign_B G 1981.47 16 -374.225 12 7 0.2 0 180 0;LoadingCamera LoadingCamera L 1782 60 -131.5 1 1 1 -20 -32 0"
local PROPS = "-103.35 2.875 109.175 10.8 3.75 2.1 1.571;-107.65 5.5 109.175 10 9 0.3 1.571;87.45 2.8 120.175 4.8 3.6 2.8 3.6;24.75 2.8 -125.125 4.8 3.6 2.8 5.9;-68.75 4.5 127.325 0.6 7 0.6 0;-73.7 1.65 127.825 2.1 1.3 4.7 3.142;-63.8 1.65 127.825 2.1 1.3 4.7 3.142;-40.15 4.5 127.325 0.6 7 0.6 0;-45.1 1.65 127.825 2.1 1.3 4.7 3.142;-35.2 1.65 127.825 2.1 1.3 4.7 3.142;20.35 4.5 127.325 0.6 7 0.6 0;15.4 1.65 127.825 2.1 1.3 4.7 3.142;25.3 1.65 127.825 2.1 1.3 4.7 3.142;50.05 4.5 127.325 0.6 7 0.6 0;45.1 1.65 127.825 2.1 1.3 4.7 3.142;55 1.65 127.825 2.1 1.3 4.7 3.142;-35.75 2.075 -127.325 3 2.15 3 0;11 2.075 -127.875 3 2.15 3 0;-19.25 2.075 -127.875 3 2.15 3 0" -- what stands free in the two spawns: x, y, z, size, turn
local LOW = "-133.775 2.575 -130.95 2.75 3.15 1.55 0;-126.721 2.575 -130.925 6.6 3.15 1.6 0;-93.69 2.575 -130.925 6.6 3.15 1.6 0;-74.82 2.575 -121.025 6.6 3.15 1.6 0;-59.505 2.575 -121.05 2.75 3.15 1.55 0;-52.825 2.575 -121.025 6.6 3.15 1.6 0;-136.15 2.575 -7.61 6.6 3.15 1.6 1.571;-136.175 2.575 -23.543 2.75 3.15 1.55 1.571;-136.15 2.575 -30.35 6.6 3.15 1.6 1.571;-136.15 2.575 -100.214 6.6 3.15 1.6 1.571;-136.15 2.575 -116.193 6.6 3.15 1.6 1.571 1;-136.175 2.575 -123.553 2.75 3.15 1.55 1.571;78.73 4.075 -121 3.3 3.15 1.65 0;103.477 4.075 -121.025 2.6 3.15 1.6 0;109.099 4.075 -121 3.3 3.15 1.65 0;131.75 4.075 -111.465 2.6 3.15 1.6 -1.571;131.75 4.075 -106.021 2.7 3.15 1.6 -1.571;131.75 2.575 -47.244 2.7 3.15 1.6 -1.571;131.725 2.575 -9.632 3.3 3.15 1.65 -1.571;113.942 2.575 20.35 3.3 3.15 1.65 3.142;108.625 2.575 24.075 3.3 3.15 1.65 -1.571;108.625 2.575 55.945 3.3 3.15 1.65 -1.571;-120.125 2.575 -59.25 2.75 3.15 1.55 -1.571;-117.95 2.575 -91.278 6.6 3.15 1.6 -1.571;-73.881 2.575 -77.025 6.6 3.15 1.6 0;-51.374 2.575 -77.05 2.75 3.15 1.55 0;-44.95 2.575 -105.025 6.6 3.15 1.6 3.142;-65.287 2.575 -50.1 2.75 3.15 1.55 0;-68.062 2.575 -67.075 6.6 3.15 1.6 3.142;-75.05 2.575 -61.475 6.6 3.15 1.6 -1.571;-59.1 2.575 -41.867 6.6 3.15 1.6 -1.571;-59.075 2.575 -29.96 2.75 3.15 1.55 -1.571;-63.1 2.575 -19.225 6.6 3.15 1.6 3.142;-94.854 2.575 -19.225 6.6 3.15 1.6 3.142;11.975 2.575 89.05 2.75 3.15 1.55 0;62.486 2.575 58.925 5.2 3.15 1.5 3.142;52.246 2.575 58.85 3.3 3.15 1.65 3.142;79.475 2.575 77.528 3.3 3.15 1.65 1.571;79.475 2.575 68.124 3.3 3.15 1.65 1.571;38.35 12.575 -53.925 6.6 3.15 1.6 0;71.65 2.575 39.6 3.3 3.15 1.65 0;78.95 4.075 -2.725 2.7 3.15 1.6 3.142;82.7 2.575 33.375 5.2 3.15 1.5 1.571;82.775 2.575 16.326 3.3 3.15 1.65 1.571;65.15 4.075 -2.725 2.6 3.15 1.6 3.142;93.225 2.575 -52.59 3.3 3.15 1.65 1.571;101.038 2.575 -64.35 3.3 3.15 1.65 0;69.547 4.075 -97.875 2.6 3.15 1.6 3.142;111.35 4.075 -90.796 2.7 3.15 1.6 1.571;104.814 2.575 3.225 5.2 3.15 1.5 0;112.05 2.575 -20.9 3.3 3.15 1.65 3.142;106.278 2.575 -20.875 2.6 3.15 1.6 3.142;115.75 2.575 -13.6 2.7 3.15 1.6 1.571;84.85 2.575 3.3 3.3 3.15 1.65 0;91.55 4.075 -2.725 2.6 3.15 1.6 3.142" -- stalls, barrels and boxes by the walls that come up to the hips (drawn only): people are stopped by them
local AREAS = "Attackers 1760.65 -221.225 1987.25 -177.225;Attackers 1760.65 -239.925 1791.45 -221.225;Attackers 1791.45 -241.025 1813.45 -221.225;Attackers 1958.65 -234.975 1987.25 -221.225;Defenders 1839.85 -441.225 1913.55 -393.925"
local ORG = Vector3.new(1880, 0, -309.5)
local town = game:GetService("ReplicatedStorage").Assets.Maps["La Vida"]
local store = game:GetService("ServerStorage")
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
map:SetAttribute("MadeBy", "art/smallvida")
map:SetAttribute("Small", true)
local folders: { [string]: Instance } = {}
for _, f in town:GetChildren() do
	if f:IsA("Folder") or f:IsA("Model") then
		local new = Instance.new(f.ClassName)
		new.Name = f.Name
		for name, value in f:GetAttributes() do
			new:SetAttribute(name, value)
		end
		if new:IsA("Model") then
			new.ModelStreamingMode = f.ModelStreamingMode
		end
		new.Parent = map
		folders[f.Name] = new
		if f.Name == "TeamWalls" then
			for _, side in f:GetChildren() do
				folders["TeamWalls/" .. side.Name] = side:Clone()
				folders["TeamWalls/" .. side.Name]:ClearAllChildren()
				folders["TeamWalls/" .. side.Name].Parent = new
			end
		end
	end
end
local sand, stone, prop
for _, p in town.Floor:GetChildren() do
	if p.Name == "Floor" then
		if p.Material == Enum.Material.Sand then
			sand = p
		else
			stone = p
		end
	end
end
for _, p in town.Walls:GetChildren() do
	if p.Name == "Prop" then
		prop = p
	end
end

-- the shape: what stops people and shots, not drawn
for _, v in rows(PARTS) do
	local folder, name, kind = v[1], (v[2]:gsub("_", " ")), v[3]
	local pos, size = at(v, 4), at(v, 7)
	local turn = CFrame.fromOrientation(math.rad(v[10]), math.rad(v[11]), math.rad(v[12]))
	local from
	if folder == "Cover" then
		for _, p in town.Cover:GetChildren() do
			if (p.Position + Vector3.new(v[10], 0, v[11]) - pos).Magnitude < 0.1 then
				from = p
			end
		end
		turn = from.CFrame.Rotation
	elseif name == "Floor" then
		from = if pos.Z > ORG.Z + (482 - 321.5) * 0.55 then sand else stone
	elseif folder == "LoadingCamera" then
		from = town.LoadingCamera
	elseif folder:find("^TeamWalls") then
		from = town.TeamWalls[folder:sub(11)]:FindFirstChild("Barriers")
	else
		from = town[folder]:FindFirstChild(name)
		if folder == "Walls" and name == "Building" then
			for _, p in town.Walls:GetChildren() do -- (the same paint: A, B or neither, in case somebody ever draws them)
				if p.Name == name and p.Position.X < pos.X + 60 and p.Position.X > pos.X - 60 then
					from = p
				end
			end
		end
	end
	assert(from, folder .. " " .. name)
	local new = from:Clone()
	new.CFrame = CFrame.new(pos) * turn
	if folder ~= "Cover" and folder ~= "LoadingCamera" then
		new.Size = size
	end
	for _, d in new:GetDescendants() do -- the panes of a barrier
		if d:IsA("BasePart") then
			d.Size = Vector3.new(size.X, size.Y, d.Size.Z)
			d.CFrame = new.CFrame
		end
	end
	new.Parent = folders[folder] or map
end
for _, v in rows(PROPS) do
	if v[4] >= 1 then -- sunshade poles stay thin air, as on the big map
		local new = prop:Clone()
		new.Size, new.CFrame = at(v, 4), CFrame.new(ORG + at(v, 1)) * CFrame.Angles(0, v[7], 0)
		new.Parent = folders.Walls
	end
end
local roofs = town.RoofBarriers:GetChildren()[1]:Clone()
roofs.Size, roofs.CFrame = Vector3.new(329.3, roofs.Size.Y, 326), CFrame.new(1877.8, roofs.Position.Y, -309.2)
roofs.Parent = folders.RoofBarriers
local function unseen(name: string, size: Vector3, cframe: CFrame): Part
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.Transparency, p.CastShadow, p.CanTouch = name, true, 1, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size, p.CFrame = size, cframe
	return p
end
local areas = Instance.new("Folder")
areas.Name = "SpawnAreas" -- where each team can still buy after the buy phase, until they walk out (MatchService)
for _, a in rows(AREAS) do
	local p = unseen(a[1], Vector3.new(a[4] - a[2], 1, a[5] - a[3]), CFrame.new((a[2] + a[4]) / 2, 1, (a[3] + a[5]) / 2))
	p.CanCollide, p.CanQuery = false, false
	p.Parent = areas
end
areas.Parent = map
-- Only people meet these (CharacterCollider.fitMap): a body touches the world from its hips up (2.72), so it would walk through the
-- planters, which are lower. Everything else is a step (1.5) or higher than the hips.
local ledges = Instance.new("Folder")
ledges.Name = "Ledges"
for _, p in folders.Walls:GetChildren() do
	if p.Name == "Prop" and p.Position.Y + p.Size.Y / 2 > 2.75 and p.Position.Y + p.Size.Y / 2 < 4 then
		local new = unseen("Ledge", Vector3.new(p.Size.X - 0.1, 3.15, p.Size.Z - 0.1), p.CFrame + Vector3.yAxis * (2.575 - p.Position.Y))
		new.AudioCanCollide = false
		local modifier = Instance.new("PathfindingModifier")
		modifier.PassThrough = true
		modifier.Parent = new
		new.Parent = ledges
	end
end
for _, v in rows(LOW) do -- (no PassThrough but for one: the bots walk round these)
	local new = unseen("Ledge", at(v, 4), CFrame.new(ORG + at(v, 1)) * CFrame.Angles(0, v[7], 0))
	new.AudioCanCollide = false
	if v[8] then
		local modifier = Instance.new("PathfindingModifier")
		modifier.PassThrough = true
		modifier.Parent = new
	end
	new.Parent = ledges
end
ledges.Parent = map

-- the look: every mesh wears what the big map's meshes of the same material wear
local near, far, any = {}, {}, {}
for _, p in town.Look:GetChildren() do
	local zone, mat = p.Name:match("^(%w-)_(%w+)$")
	if zone and p:FindFirstChildOfClass("SurfaceAppearance") then
		any[mat] = p
		if zone:sub(1, 1) == "T" then
			near[mat] = p
		elseif zone:sub(-1) ~= "2" then
			far[mat] = p
		end
	end
end
for i, id in MODELS do
	local model = game:GetService("InsertService"):LoadAsset(id)
	for k, p in model:GetDescendants() do
		if p:IsA("MeshPart") then
			local a = p.Name:split("~")
			local zone, mat = a[2]:match("^(%w-)_(%w+)$")
			local from = assert(if zone:sub(1, 1) == "T" then near[mat] or any[mat] else far[mat] or any[mat], a[2])
			p:ClearAllChildren()
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
			p.CFrame = CFrame.new(ORG + at({ tonumber(a[3]), tonumber(a[4]), tonumber(a[5]) }, 1) / 100) * CFrame.Angles(0, math.pi, 0) -- (the importer turns every mesh half round)
			p.Name, p.Material, p.Color, p.Reflectance = a[2], from.Material, from.Color, from.Reflectance
			p.CastShadow = from.CastShadow and zone:sub(-1) ~= "2"
			p.CollisionFidelity = Enum.CollisionFidelity.Box
			p.RenderFidelity = if zone:sub(1, 1) == "T" then Enum.RenderFidelity.Precise else Enum.RenderFidelity.Automatic
			from:FindFirstChildOfClass("SurfaceAppearance"):Clone().Parent = p
			p.Parent = folders.Look
		end
		if k % 40 == 0 then
			task.wait()
		end
	end
	model:Destroy()
end

local holder = store:FindFirstChild("SmallMaps") or Instance.new("Folder")
holder.Name = "SmallMaps"
if holder:FindFirstChild(map.Name) then
	assert(holder[map.Name]:GetAttribute("MadeBy") == "art/smallvida")
	holder[map.Name]:Destroy()
end
map.Parent = holder
holder.Parent = store
local count = {}
for _, f in map:GetChildren() do
	table.insert(count, `{f.Name} {#f:GetDescendants()}`)
end
return table.concat(count, ", ")
