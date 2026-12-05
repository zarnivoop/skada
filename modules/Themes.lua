local _, Skada = ...
Skada:AddLoadableModule("Themes", "Adds a set of standard theme presets to Skada.", function(Skada, L)
	if Skada.db.profile.modulesBlocked.Themes then return end

	Skada.themeDefaults = {}
	Skada:tcopy(Skada.themeDefaults, Skada.windowdefaults)

	-- Built-in theme presets (read-only)
	Skada.themePresets = {
		{
			name = "Forever: Skyborne",
			barspacing=1,
			bartexture="Forever Bar",
			barfont=Skada.ThemeFonts.bar,
			barfontflags="",
			barfontsize=13,
			barheight=22,
			barwidth=470,
			barorientation=1,
			barcolor = {r = 0.35, g = 0.55, b = 0.70, a = 1},
			barbgcolor = {r = 0.012, g = 0.014, b = 0.018, a = 0.10},
			labelcolor = {r = 0.97, g = 0.98, b = 1.00, a = 1},
			valuetextcolor = {r = 0.96, g = 0.97, b = 1.00, a = 1},
			classcolorbars = true,
			classcolormix = {r = 0.03, g = 0.07, b = 0.13, a = 1},
			classcolormixamount = 0.50,
			classcolortext = false,
			classicons = true,
			roleicons = false,
			showself = true,
			alternaterows = false,
			highlightself = true,
			selfhighlightcolor = {r = 0.55, g = 0.85, b = 1.00, a = 0.10},
			spark = false,
			sparkcolor = {r = 1.00, g = 1.00, b = 1.00, a = 1},
			sparkglowcolor = {r = 0.55, g = 0.78, b = 1.00, a = 1},
			hovercolor = {r = 1.00, g = 1.00, b = 1.00, a = 0.065},
			overkillcolor = {r = 0.90, g = 0.20, b = 0.15, a = 0.68},
			overhealingcolor = {r = 0.25, g = 0.62, b = 1.00, a = 0.58},
			barfill = false,
			iconscale = 100,
			barinset = 1,
			smoothing = true,
			buttons = {menu = true, reset = true, report = true, mode = true, segment = true},
			hoverbuttons = true,
			buttonspacing = 6,
			buttonsize = 15,
			buttonpaddingright = 10,
			totalicon = [[Interface\AddOns\Skada\media\icons\ForeverCrest]],
			showcolumnheaders = true,
			columnheadersheight = 8,
			columnheaderfontsize = 8,
			columnheaderfontflags = "",
			columnheaderfont = Skada.ThemeFonts.header,
			textshadow = false,
			columnheaderbottom = 6,
			columnheadertextcolor = {r = 0.95, g = 0.97, b = 1.00, a = 1},
			showrowseparators = false,
			rowseparatorcolor = {r = 0.45, g = 0.62, b = 0.75, a = 0.25},
			title = {textcolor = {r = 0.98, g = 0.99, b = 1.00, a = 1}, height = 30, font=Skada.ThemeFonts.title, fontsize=13,
				paddingleft = 12, paddingtop = 3,
				texture="Forever Bar", bordercolor = {r = 0.32, g = 0.48, b = 0.62, a = 0.12}, bordertexture="Forever Line",
				borderthickness = 1, color = {r = 0.06, g = 0.11, b = 0.20, a = 0.68}, color2 = {r = 0.015, g = 0.028, b = 0.055, a = 0.68}, fontflags = "", textalign = "LEFT"},
			background = {height = 220, texture="None", bordercolor = {r = 0.30, g = 0.45, b = 0.58, a = 0.20},
				bordertexture="Forever Line", borderthickness = 1, color = {r = 0.014, g = 0.016, b = 0.020, a = 0.10}, tile = false, tilesize = 0},
			display = "bar",
			version = 1,
			strata = "LOW",
			scale = 1,
			enabletitle = true,
			titleset = true,
			width = 470,
			height = 30,
		},

	}

	-- Curated Forever variants share Skyborne's layout and typography but use
	-- distinct palettes. They are inserted right after Skyborne in the picker.
	local baseTheme = Skada.themePresets[1]

	local function mergeTheme(target, source)
		for k, v in pairs(source) do
			if type(v) == "table" then
				if type(target[k]) ~= "table" then target[k] = {} end
				mergeTheme(target[k], v)
			else
				target[k] = v
			end
		end
	end

	-- Variants are full style presets, not just palettes: bar geometry, icons,
	-- header/separator treatment and title framing all change with the theme.
	local function addForeverVariant(index, name, settings)
		local theme = {}
		Skada:tcopy(theme, baseTheme)
		theme.name = name
		mergeTheme(theme, settings)
		table.insert(Skada.themePresets, index, theme)
	end

	addForeverVariant(2, "Forever: Forge", {
		barheight = 20,
		barspacing = 2,
		barinset = 2,
		bartexture = "BantoBar",
		barfont = "Accidental Presidency",
		barcolor = { r = 0.62, g = 0.28, b = 0.12, a = 1 },
		barbgcolor = { r = 0.020, g = 0.012, b = 0.008, a = 0.55 },
		labelcolor = { r = 1.00, g = 0.94, b = 0.86, a = 1 },
		valuetextcolor = { r = 1.00, g = 0.88, b = 0.70, a = 1 },
		classcolormix = { r = 0.20, g = 0.07, b = 0.02, a = 1 },
		classcolormixamount = 0.65,
		classicons = true,
		roleicons = true,
		spark = true,
		sparkcolor = { r = 1.00, g = 0.85, b = 0.55, a = 1 },
		sparkglowcolor = { r = 1.00, g = 0.45, b = 0.10, a = 1 },
		hovercolor = { r = 1.00, g = 0.85, b = 0.60, a = 0.07 },
		overkillcolor = { r = 0.95, g = 0.40, b = 0.12, a = 0.75 },
		overhealingcolor = { r = 1.00, g = 0.72, b = 0.25, a = 0.60 },
		barfill = true,
		alternaterows = false,
		showrowseparators = true,
		rowseparatorcolor = { r = 0.85, g = 0.45, b = 0.18, a = 0.35 },
		columnheadertextcolor = { r = 1.00, g = 0.88, b = 0.72, a = 1 },
		title = {
			height = 28,
			font = "Cinzel",
			fontsize = 14,
			texture = "Armory",
			bordertexture = "Roth",
			borderthickness = 2,
			color = { r = 0.10, g = 0.035, b = 0.015, a = 0.88 },
			color2 = { r = 0.020, g = 0.006, b = 0.002, a = 0.88 },
			bordercolor = { r = 0.95, g = 0.50, b = 0.20, a = 0.35 },
			textcolor = { r = 1.00, g = 0.90, b = 0.75, a = 1 },
			textalign = "LEFT",
		},
		background = {
			texture = "Copper",
			bordertexture = "Roth",
			borderthickness = 2,
			tile = true,
			tilesize = 128,
			color = { r = 0.018, g = 0.010, b = 0.006, a = 0.55 },
			bordercolor = { r = 0.80, g = 0.35, b = 0.12, a = 0.35 },
		},
	})

	addForeverVariant(3, "Forever: Canopy", {
		barheight = 18,
		barspacing = 0,
		barinset = 0,
		bartexture = "Healbot",
		barfont = "Vera Serif",
		classcolorbars = false,
		classcolortext = false,
		barcolor = { r = 0.20, g = 0.62, b = 0.36, a = 1 },
		barbgcolor = { r = 0.005, g = 0.020, b = 0.012, a = 0.15 },
		labelcolor = { r = 0.88, g = 1.00, b = 0.92, a = 1 },
		valuetextcolor = { r = 0.82, g = 1.00, b = 0.88, a = 1 },
		classcolormix = { r = 0.02, g = 0.10, b = 0.05, a = 1 },
		classcolormixamount = 0.50,
		classicons = false,
		roleicons = true,
		spark = true,
		sparkcolor = { r = 0.75, g = 1.00, b = 0.82, a = 1 },
		sparkglowcolor = { r = 0.20, g = 0.85, b = 0.42, a = 1 },
		hovercolor = { r = 0.65, g = 1.00, b = 0.75, a = 0.07 },
		overkillcolor = { r = 0.90, g = 0.30, b = 0.20, a = 0.65 },
		overhealingcolor = { r = 0.30, g = 1.00, b = 0.55, a = 0.55 },
		barfill = false,
		alternaterows = true,
		showrowseparators = false,
		columnheadertextcolor = { r = 0.82, g = 1.00, b = 0.88, a = 1 },
		title = {
			height = 28,
			font = "Adventure",
			fontsize = 15,
			fontflags = "OUTLINE",
			texture = "Skada Glass",
			bordertexture = "Roth",
			borderthickness = 1,
			color = { r = 0.020, g = 0.070, b = 0.040, a = 0.28 },
			color2 = { r = 0.005, g = 0.020, b = 0.010, a = 0.10 },
			bordercolor = { r = 0.30, g = 0.80, b = 0.50, a = 0.20 },
			textcolor = { r = 0.85, g = 1.00, b = 0.90, a = 1 },
			textalign = "LEFT",
			paddingleft = 14,
		},
		background = {
			texture = "None",
			bordertexture = "Forever Line",
			borderthickness = 1,
			color = { r = 0.005, g = 0.018, b = 0.010, a = 0.08 },
			bordercolor = { r = 0.25, g = 0.60, b = 0.40, a = 0.25 },
		},
	})

	addForeverVariant(4, "Forever: Eclipse", {
		barheight = 24,
		barspacing = 3,
		barinset = 1,
		bartexture = "Gloss",
		barfont = "ABF",
		classcolormix = { r = 0.12, g = 0.04, b = 0.20, a = 1 },
		classcolormixamount = 0.60,
		showicons = false,
		classicons = false,
		roleicons = false,
		barcolor = { r = 0.50, g = 0.30, b = 0.85, a = 1 },
		barbgcolor = { r = 0.015, g = 0.008, b = 0.030, a = 0.28 },
		labelcolor = { r = 0.93, g = 0.88, b = 1.00, a = 1 },
		valuetextcolor = { r = 0.88, g = 0.80, b = 1.00, a = 1 },
		spark = true,
		sparkcolor = { r = 0.95, g = 0.85, b = 1.00, a = 1 },
		sparkglowcolor = { r = 0.65, g = 0.35, b = 1.00, a = 1 },
		hovercolor = { r = 0.85, g = 0.75, b = 1.00, a = 0.07 },
		overkillcolor = { r = 0.90, g = 0.25, b = 0.65, a = 0.65 },
		overhealingcolor = { r = 0.60, g = 0.45, b = 1.00, a = 0.55 },
		barfill = false,
		alternaterows = true,
		showrowseparators = false,
		columnheadertextcolor = { r = 0.86, g = 0.78, b = 1.00, a = 1 },
		title = {
			height = 34,
			font = "Marcellus",
			fontsize = 15,
			texture = "Skada Glass",
			bordertexture = "Glow",
			borderthickness = 1,
			color = { r = 0.050, g = 0.020, b = 0.100, a = 0.75 },
			color2 = { r = 0.010, g = 0.005, b = 0.030, a = 0.75 },
			bordercolor = { r = 0.60, g = 0.35, b = 0.95, a = 0.35 },
			textcolor = { r = 0.92, g = 0.85, b = 1.00, a = 1 },
			textalign = "LEFT",
		},
		background = {
			texture = "Skada Glass",
			bordertexture = "Glow",
			borderthickness = 1,
			color = { r = 0.010, g = 0.004, b = 0.025, a = 0.25 },
			bordercolor = { r = 0.55, g = 0.30, b = 0.90, a = 0.35 },
		},
	})

	addForeverVariant(5, "Forever: Bastion", {
		barheight = 26,
		barspacing = 1,
		barinset = 2,
		iconpadding = 2,
		barorientation = 2,
		bartexture = "Perl",
		barfont = "Vera Serif",
		barfontsize = 14,
		barcolor = { r = 0.72, g = 0.48, b = 0.18, a = 1 },
		barbgcolor = { r = 0.030, g = 0.020, b = 0.012, a = 0.38 },
		labelcolor = { r = 1.00, g = 0.94, b = 0.78, a = 1 },
		valuetextcolor = { r = 1.00, g = 0.88, b = 0.60, a = 1 },
		classcolormix = { r = 0.25, g = 0.12, b = 0.03, a = 1 },
		classcolormixamount = 0.55,
		classicons = false,
		roleicons = true,
		alternaterows = false,
		highlightself = true,
		selfhighlightcolor = { r = 1.00, g = 0.80, b = 0.40, a = 0.12 },
		spark = true,
		sparkcolor = { r = 1.00, g = 0.90, b = 0.65, a = 1 },
		sparkglowcolor = { r = 1.00, g = 0.50, b = 0.15, a = 1 },
		hovercolor = { r = 1.00, g = 0.85, b = 0.55, a = 0.08 },
		overkillcolor = { r = 0.95, g = 0.35, b = 0.10, a = 0.75 },
		overhealingcolor = { r = 1.00, g = 0.70, b = 0.25, a = 0.60 },
		barfill = true,
		iconscale = 110,
		showrowseparators = true,
		rowseparatorcolor = { r = 0.90, g = 0.65, b = 0.25, a = 0.32 },
		columnheadertextcolor = { r = 1.00, g = 0.90, b = 0.65, a = 1 },
		columnheaderfont = Skada.ThemeFonts.header,
		columnheaderfontsize = 9,
		hoverbuttons = true,
		buttonspacing = 8,
		buttonsize = 16,
		buttonpaddingright = 12,
		title = {
			height = 34,
			font = "Cinzel",
			fontsize = 16,
			texture = "Armory",
			bordertexture = "Forever Line",
			borderthickness = 2,
			color = { r = 0.150, g = 0.080, b = 0.020, a = 0.90 },
			color2 = { r = 0.030, g = 0.015, b = 0.005, a = 0.90 },
			bordercolor = { r = 0.95, g = 0.65, b = 0.20, a = 0.40 },
			textcolor = { r = 1.00, g = 0.92, b = 0.70, a = 1 },
			textalign = "LEFT",
			paddingleft = 14,
			paddingtop = 4,
			fontflags = "",
		},
		background = {
			height = 240,
			texture = "Copper",
			bordertexture = "Forever Line",
			borderthickness = 2,
			tile = true,
			tilesize = 128,
			color = { r = 0.030, g = 0.020, b = 0.010, a = 0.40 },
			bordercolor = { r = 0.80, g = 0.55, b = 0.15, a = 0.30 },
		},
	})

	addForeverVariant(6, "Forever: Rime", {
		barheight = 24,
		barspacing = 2,
		barinset = 0,
		iconpadding = 4,
		bartexture = "Glaze2",
		barfont = "ABF",
		barfontflags = "OUTLINE",
		barfontsize = 12,
		barcolor = { r = 0.55, g = 0.85, b = 0.95, a = 1 },
		barbgcolor = { r = 0.020, g = 0.050, b = 0.070, a = 0.22 },
		labelcolor = { r = 0.90, g = 1.00, b = 1.00, a = 1 },
		valuetextcolor = { r = 0.75, g = 0.95, b = 1.00, a = 1 },
		classcolorbars = false,
		classcolortext = false,
		showicons = false,
		classicons = false,
		roleicons = false,
		alternaterows = true,
		highlightself = true,
		selfhighlightcolor = { r = 0.50, g = 0.90, b = 1.00, a = 0.12 },
		spark = true,
		sparkcolor = { r = 0.80, g = 1.00, b = 1.00, a = 1 },
		sparkglowcolor = { r = 0.30, g = 0.80, b = 1.00, a = 1 },
		hovercolor = { r = 0.60, g = 0.95, b = 1.00, a = 0.08 },
		overkillcolor = { r = 0.90, g = 0.30, b = 0.40, a = 0.65 },
		overhealingcolor = { r = 0.40, g = 0.85, b = 1.00, a = 0.55 },
		barfill = false,
		iconscale = 100,
		showrowseparators = false,
		columnheadertextcolor = { r = 0.80, g = 1.00, b = 1.00, a = 1 },
		columnheaderfont = Skada.ThemeFonts.header,
		columnheaderfontsize = 9,
		hoverbuttons = true,
		buttonspacing = 8,
		buttonsize = 14,
		buttonpaddingright = 12,
		title = {
			height = 32,
			font = "Marcellus",
			fontsize = 15,
			fontflags = "OUTLINE",
			texture = "Skada Glass",
			bordertexture = "Glow",
			borderthickness = 1,
			color = { r = 0.020, g = 0.060, b = 0.080, a = 0.16 },
			color2 = { r = 0.005, g = 0.020, b = 0.030, a = 0.06 },
			bordercolor = { r = 0.50, g = 0.90, b = 1.00, a = 0.20 },
			textcolor = { r = 0.85, g = 1.00, b = 1.00, a = 1 },
			textalign = "LEFT",
			paddingleft = 14,
		},
		background = {
			height = 230,
			texture = "Skada Glass",
			bordertexture = "Glow",
			borderthickness = 1,
			color = { r = 0.005, g = 0.020, b = 0.030, a = 0.25 },
			bordercolor = { r = 0.40, g = 0.80, b = 1.00, a = 0.25 },
		},
	})

	addForeverVariant(7, "Midnight Glass", {
		barheight = 20,
		barspacing = 2,
		barinset = 1,
		barwidth = 260,
		bartexture = "Skada Glass",
		barfont = "ABF",
		barfontflags = "OUTLINE",
		barfontsize = 11,
		barcolor = { r = 0.20, g = 0.50, b = 0.90, a = 1 },
		barbgcolor = { r = 0.000, g = 0.000, b = 0.000, a = 0.30 },
		classcolorbars = true,
		classcolortext = false,
		classicons = true,
		roleicons = true,
		alternaterows = true,
		highlightself = true,
		selfhighlightcolor = { r = 1.00, g = 1.00, b = 1.00, a = 0.15 },
		spark = true,
		sparkcolor = { r = 1.00, g = 1.00, b = 1.00, a = 1 },
		sparkglowcolor = { r = 0.45, g = 0.70, b = 1.00, a = 1 },
		hovercolor = { r = 1.00, g = 1.00, b = 1.00, a = 0.07 },
		overkillcolor = { r = 0.90, g = 0.25, b = 0.25, a = 0.68 },
		overhealingcolor = { r = 0.35, g = 0.70, b = 1.00, a = 0.58 },
		barfill = false,
		iconscale = 110,
		showrowseparators = false,
		columnheadertextcolor = { r = 0.85, g = 0.92, b = 1.00, a = 1 },
		hoverbuttons = true,
		title = {
			height = 22,
			font = "ABF",
			fontsize = 11,
			fontflags = "OUTLINE",
			texture = "Skada Glass",
			bordertexture = "None",
			borderthickness = 0,
			color = { r = 0.05, g = 0.10, b = 0.20, a = 0.32 },
			color2 = { r = 0.10, g = 0.30, b = 0.60, a = 0.32 },
			bordercolor = { r = 0, g = 0, b = 0, a = 0 },
			textcolor = { r = 1, g = 1, b = 1, a = 1 },
			textalign = "LEFT",
		},
		background = {
			height = 200,
			texture = "None",
			bordertexture = "None",
			borderthickness = 0,
			color = { r = 0, g = 0, b = 0, a = 0.40 },
			bordercolor = { r = 1, g = 1, b = 1, a = 0.10 },
		},
	})

	addForeverVariant(8, "Clear Material", {
		barheight = 18,
		barspacing = 1,
		barinset = 0,
		barwidth = 260,
		bartexture = "Skada Material",
		barfont = "ABF",
		barfontsize = 10,
		barcolor = { r = 0.50, g = 0.50, b = 0.50, a = 1 },
		barbgcolor = { r = 0, g = 0, b = 0, a = 0 },
		classcolorbars = true,
		classcolortext = true,
		classicons = true,
		roleicons = false,
		alternaterows = false,
		highlightself = true,
		selfhighlightcolor = { r = 1, g = 1, b = 1, a = 0.10 },
		spark = false,
		barfill = false,
		iconscale = 100,
		showrowseparators = false,
		columnheadertextcolor = { r = 0.85, g = 0.85, b = 0.85, a = 1 },
		hoverbuttons = true,
		title = {
			height = 18,
			font = "ABF",
			fontsize = 10,
			texture = "Skada Material",
			bordertexture = "None",
			borderthickness = 0,
			color = { r = 0.10, g = 0.10, b = 0.10, a = 0.30 },
			color2 = { r = 0.05, g = 0.05, b = 0.05, a = 0.30 },
			bordercolor = { r = 0, g = 0, b = 0, a = 0.20 },
			textcolor = { r = 0.80, g = 0.80, b = 0.80, a = 1 },
			textalign = "LEFT",
		},
		background = {
			height = 180,
			texture = "None",
			bordertexture = "None",
			borderthickness = 0,
			color = { r = 0, g = 0, b = 0, a = 0 },
			bordercolor = { r = 0, g = 0, b = 0, a = 0 },
		},
	})

	addForeverVariant(9, "Minimalistic", {
		barheight = 15,
		barspacing = 0,
		barinset = 0,
		barwidth = 380,
		bartexture = "Minimalist",
		barfont = "ABF",
		barfontsize = 11,
		barcolor = { r = 0.55, g = 0.55, b = 0.58, a = 1 },
		barbgcolor = { r = 0.01, g = 0.01, b = 0.012, a = 0.08 },
		classcolorbars = false,
		classcolortext = false,
		showicons = false,
		classicons = false,
		roleicons = false,
		alternaterows = false,
		highlightself = true,
		selfhighlightcolor = { r = 1, g = 1, b = 1, a = 0.06 },
		spark = false,
		barfill = false,
		iconscale = 100,
		showrowseparators = false,
		showcolumnheaders = false,
		hoverbuttons = true,
		buttonspacing = 4,
		buttonsize = 12,
		buttonpaddingright = 8,
		title = {
			height = 20,
			font = "ABF",
			fontsize = 11,
			texture = "None",
			bordertexture = "None",
			borderthickness = 0,
			color = { r = 0.04, g = 0.04, b = 0.045, a = 0.18 },
			color2 = { r = 0.02, g = 0.02, b = 0.025, a = 0.18 },
			bordercolor = { r = 0, g = 0, b = 0, a = 0 },
			textcolor = { r = 0.82, g = 0.82, b = 0.85, a = 1 },
			textalign = "LEFT",
			paddingleft = 8,
		},
		background = {
			height = 160,
			texture = "None",
			bordertexture = "None",
			borderthickness = 0,
			color = { r = 0, g = 0, b = 0, a = 0.20 },
			bordercolor = { r = 0, g = 0, b = 0, a = 0 },
		},
	})

	addForeverVariant(10, "Forever: Grimoire", {
		barheight = 23,
		barspacing = 2,
		barinset = 1,
		iconpadding = 3,
		bartexture = "Skada Material",
		barfont = "Vera Serif",
		barfontsize = 13,
		barcolor = { r = 0.55, g = 0.36, b = 0.16, a = 1 },
		barbgcolor = { r = 0.030, g = 0.018, b = 0.008, a = 0.42 },
		labelcolor = { r = 1.00, g = 0.91, b = 0.72, a = 1 },
		valuetextcolor = { r = 0.96, g = 0.80, b = 0.55, a = 1 },
		classcolormix = { r = 0.28, g = 0.16, b = 0.05, a = 1 },
		classcolormixamount = 0.45,
		classcolortext = true,
		classicons = false,
		roleicons = false,
		spark = true,
		sparkcolor = { r = 1.00, g = 0.88, b = 0.60, a = 1 },
		sparkglowcolor = { r = 0.85, g = 0.45, b = 0.12, a = 1 },
		hovercolor = { r = 1.00, g = 0.88, b = 0.62, a = 0.07 },
		overkillcolor = { r = 0.75, g = 0.18, b = 0.10, a = 0.70 },
		overhealingcolor = { r = 0.85, g = 0.65, b = 0.25, a = 0.55 },
		barfill = false,
		alternaterows = false,
		showrowseparators = true,
		rowseparatorcolor = { r = 0.72, g = 0.50, b = 0.22, a = 0.28 },
		columnheadertextcolor = { r = 0.95, g = 0.80, b = 0.55, a = 1 },
		columnheaderfont = "Marcellus",
		columnheaderfontsize = 9,
		hoverbuttons = true,
		buttonspacing = 7,
		buttonsize = 15,
		buttonpaddingright = 12,
		title = {
			height = 36,
			font = "Cinzel",
			fontsize = 17,
			texture = "Armory",
			bordertexture = "Roth",
			borderthickness = 3,
			color = { r = 0.120, g = 0.070, b = 0.025, a = 0.92 },
			color2 = { r = 0.030, g = 0.015, b = 0.005, a = 0.92 },
			bordercolor = { r = 0.82, g = 0.58, b = 0.24, a = 0.42 },
			textcolor = { r = 1.00, g = 0.88, b = 0.62, a = 1 },
			textalign = "LEFT",
			paddingleft = 16,
			paddingtop = 4,
		},
		background = {
			height = 250,
			texture = "Copper",
			bordertexture = "Roth",
			borderthickness = 2,
			tile = true,
			tilesize = 128,
			color = { r = 0.025, g = 0.014, b = 0.006, a = 0.35 },
			bordercolor = { r = 0.65, g = 0.42, b = 0.16, a = 0.35 },
		},
	})

	addForeverVariant(11, "Forever: Vanguard", {
		barheight = 21,
		barspacing = 0,
		barinset = 2,
		iconpadding = 3,
		bartexture = "Graphite",
		barfont = "Accidental Presidency",
		barfontsize = 13,
		barcolor = { r = 0.33, g = 0.48, b = 0.60, a = 1 },
		barbgcolor = { r = 0.010, g = 0.018, b = 0.028, a = 0.55 },
		labelcolor = { r = 0.92, g = 0.97, b = 1.00, a = 1 },
		valuetextcolor = { r = 0.82, g = 0.92, b = 1.00, a = 1 },
		classcolormix = { r = 0.04, g = 0.10, b = 0.17, a = 1 },
		classcolormixamount = 0.50,
		classicons = true,
		roleicons = true,
		spark = false,
		barfill = true,
		alternaterows = false,
		showrowseparators = true,
		rowseparatorcolor = { r = 0.55, g = 0.70, b = 0.82, a = 0.25 },
		columnheadertextcolor = { r = 0.80, g = 0.90, b = 1.00, a = 1 },
		columnheaderfont = "Accidental Presidency",
		columnheaderfontsize = 9,
		hoverbuttons = true,
		buttonspacing = 6,
		buttonsize = 16,
		buttonpaddingright = 12,
		hovercolor = { r = 0.70, g = 0.88, b = 1.00, a = 0.07 },
		overkillcolor = { r = 0.90, g = 0.25, b = 0.20, a = 0.68 },
		overhealingcolor = { r = 0.35, g = 0.70, b = 1.00, a = 0.58 },
		title = {
			height = 30,
			font = "Diablo",
			fontsize = 15,
			texture = "Armory",
			bordertexture = "Roth",
			borderthickness = 3,
			color = { r = 0.060, g = 0.100, b = 0.150, a = 0.92 },
			color2 = { r = 0.010, g = 0.020, b = 0.035, a = 0.92 },
			bordercolor = { r = 0.45, g = 0.68, b = 0.85, a = 0.38 },
			textcolor = { r = 0.88, g = 0.96, b = 1.00, a = 1 },
			textalign = "LEFT",
		},
		background = {
			height = 230,
			texture = "None",
			bordertexture = "Roth",
			borderthickness = 2,
			color = { r = 0.010, g = 0.020, b = 0.035, a = 0.55 },
			bordercolor = { r = 0.35, g = 0.55, b = 0.72, a = 0.32 },
		},
	})

	addForeverVariant(12, "Forever: Tidecaller", {
		barheight = 24,
		barspacing = 2,
		barinset = 0,
		iconpadding = 4,
		bartexture = "Glaze2",
		barfont = "ABF",
		barfontsize = 12,
		barcolor = { r = 0.18, g = 0.62, b = 0.68, a = 1 },
		barbgcolor = { r = 0.005, g = 0.025, b = 0.030, a = 0.22 },
		labelcolor = { r = 0.86, g = 1.00, b = 1.00, a = 1 },
		valuetextcolor = { r = 0.72, g = 0.96, b = 1.00, a = 1 },
		classcolormix = { r = 0.02, g = 0.14, b = 0.16, a = 1 },
		classcolormixamount = 0.45,
		classicons = true,
		roleicons = true,
		spark = true,
		sparkcolor = { r = 0.75, g = 1.00, b = 1.00, a = 1 },
		sparkglowcolor = { r = 0.15, g = 0.75, b = 0.85, a = 1 },
		hovercolor = { r = 0.55, g = 1.00, b = 1.00, a = 0.08 },
		overkillcolor = { r = 0.90, g = 0.30, b = 0.30, a = 0.65 },
		overhealingcolor = { r = 0.30, g = 0.90, b = 0.85, a = 0.55 },
		barfill = false,
		alternaterows = true,
		showrowseparators = false,
		columnheadertextcolor = { r = 0.70, g = 0.98, b = 1.00, a = 1 },
		columnheaderfont = "Marcellus",
		columnheaderfontsize = 9,
		hoverbuttons = true,
		buttonspacing = 8,
		buttonsize = 15,
		buttonpaddingright = 12,
		title = {
			height = 32,
			font = "Adventure",
			fontsize = 16,
			fontflags = "OUTLINE",
			texture = "Skada Glass",
			bordertexture = "Glow",
			borderthickness = 1,
			color = { r = 0.010, g = 0.070, b = 0.080, a = 0.18 },
			color2 = { r = 0.002, g = 0.020, b = 0.030, a = 0.06 },
			bordercolor = { r = 0.35, g = 0.90, b = 1.00, a = 0.22 },
			textcolor = { r = 0.80, g = 1.00, b = 1.00, a = 1 },
			textalign = "LEFT",
			paddingleft = 14,
		},
		background = {
			height = 240,
			texture = "None",
			bordertexture = "Glow",
			borderthickness = 1,
			color = { r = 0.004, g = 0.025, b = 0.032, a = 0.28 },
			bordercolor = { r = 0.25, g = 0.75, b = 0.85, a = 0.28 },
		},
	})

	addForeverVariant(13, "Forever: Abyssal", {
		barheight = 22,
		barspacing = 2,
		barinset = 1,
		iconpadding = 4,
		barwidth = 470,
		bartexture = "Skada Glass",
		barfont = "ABF",
		barfontsize = 13,
		barcolor = { r = 0.18, g = 0.55, b = 0.68, a = 1 },
		barbgcolor = { r = 0.005, g = 0.020, b = 0.030, a = 0.22 },
		labelcolor = { r = 0.92, g = 1.00, b = 1.00, a = 1 },
		valuetextcolor = { r = 0.78, g = 0.98, b = 1.00, a = 1 },
		classcolormix = { r = 0.02, g = 0.10, b = 0.13, a = 1 },
		classcolormixamount = 0.45,
		classicons = true,
		roleicons = true,
		spark = true,
		sparkcolor = { r = 0.80, g = 1.00, b = 1.00, a = 1 },
		sparkglowcolor = { r = 0.30, g = 0.80, b = 1.00, a = 1 },
		hovercolor = { r = 0.60, g = 0.95, b = 1.00, a = 0.075 },
		overkillcolor = { r = 0.90, g = 0.30, b = 0.30, a = 0.65 },
		overhealingcolor = { r = 0.40, g = 0.85, b = 1.00, a = 0.55 },
		barfill = false,
		alternaterows = false,
		showrowseparators = false,
		columnheadertextcolor = { r = 0.78, g = 1.00, b = 1.00, a = 1 },
		columnheaderfont = "Marcellus",
		columnheaderfontsize = 9,
		hoverbuttons = true,
		buttonspacing = 7,
		buttonsize = 15,
		buttonpaddingright = 12,
		title = {
			height = 42,
			font = "Cinzel",
			fontsize = 19,
			texture = "Skada Glass",
			bordertexture = "Glow",
			borderthickness = 1,
			color = { r = 0.020, g = 0.060, b = 0.080, a = 0.16 },
			color2 = { r = 0.005, g = 0.020, b = 0.030, a = 0.06 },
			bordercolor = { r = 0.50, g = 0.90, b = 1.00, a = 0.22 },
			textcolor = { r = 0.94, g = 1.00, b = 1.00, a = 1 },
			textalign = "LEFT",
			paddingleft = 14,
			paddingtop = 4,
		},
		background = {
			height = 240,
			texture = "None",
			bordertexture = "Glow",
			borderthickness = 1,
			color = { r = 0.004, g = 0.025, b = 0.032, a = 0.92 },
			bordercolor = { r = 0.30, g = 0.78, b = 0.90, a = 0.32 },
		},
	})

	-- Some presets keep the title bar quieter: segment selection remains
	-- available from the title's right-click menu and the main Skada menu.
	local hiddenSegmentThemes = {
		["Forever: Abyssal"] = true,
		["Forever: Canopy"] = true,
		["Forever: Rime"] = true,
		["Forever: Tidecaller"] = true,
		["Midnight Glass"] = true,
		["Clear Material"] = true,
		["Minimalistic"] = true,
	}
	for _, theme in ipairs(Skada.themePresets) do
		if hiddenSegmentThemes[theme.name] and theme.buttons then
			theme.buttons.segment = false
		end
	end

	local function themeSortKey(name)
		name = tostring(name or "")
		name = name:gsub("^Forever:%s*", "")
		return name:lower()
	end
	table.sort(Skada.themePresets, function(a, b)
		local ak, bk = themeSortKey(a.name), themeSortKey(b.name)
		if ak == bk then return tostring(a.name) < tostring(b.name) end
		return ak < bk
	end)

	-- Base64 encoding/decoding for compact theme strings
	local b64chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	local b64lookup = {}
	for i = 1, 64 do b64lookup[b64chars:sub(i, i)] = i - 1 end

	local function Base64Encode(data)
		local out = {}
		local len = #data
		for i = 1, len, 3 do
			local b1 = data:byte(i)
			local b2 = i + 1 <= len and data:byte(i + 1) or 0
			local b3 = i + 2 <= len and data:byte(i + 2) or 0
			local n = b1 * 65536 + b2 * 256 + b3
			out[#out+1] = b64chars:sub(math.floor(n / 262144) % 64 + 1, math.floor(n / 262144) % 64 + 1)
			out[#out+1] = b64chars:sub(math.floor(n / 4096) % 64 + 1, math.floor(n / 4096) % 64 + 1)
			out[#out+1] = i + 1 <= len and b64chars:sub(math.floor(n / 64) % 64 + 1, math.floor(n / 64) % 64 + 1) or "="
			out[#out+1] = i + 2 <= len and b64chars:sub(n % 64 + 1, n % 64 + 1) or "="
		end
		return table.concat(out)
	end

	local function Base64Decode(data)
		data = data:gsub("[^" .. b64chars .. "=]", "")
		local out = {}
		for i = 1, #data, 4 do
			local c1 = b64lookup[data:sub(i, i)] or 0
			local c2 = b64lookup[data:sub(i+1, i+1)] or 0
			local c3 = b64lookup[data:sub(i+2, i+2)]
			local c4 = b64lookup[data:sub(i+3, i+3)]
			local n = c1 * 262144 + c2 * 4096 + (c3 or 0) * 64 + (c4 or 0)
			out[#out+1] = string.char(math.floor(n / 65536) % 256)
			if c3 then out[#out+1] = string.char(math.floor(n / 256) % 256) end
			if c4 then out[#out+1] = string.char(n % 256) end
		end
		return table.concat(out)
	end

	-- Simple recursive serializer (no loadstring needed)
	local function SerializeValue(v)
		local t = type(v)
		if t == "string" then
			return "s" .. #v .. ":" .. v
		elseif t == "number" then
			return "n" .. tostring(v) .. ";"
		elseif t == "boolean" then
			return v and "T" or "F"
		elseif t == "table" then
			local parts = {"t"}
			local count = 0
			for key, val in pairs(v) do
				parts[#parts+1] = SerializeValue(key) .. SerializeValue(val)
				count = count + 1
			end
			parts[1] = "t" .. count .. ":"
			return table.concat(parts)
		end
		return "Z" -- nil
	end

	local function DeserializeValue(str, pos)
		local tag = str:sub(pos, pos)
		if tag == "s" then
			local lenEnd = str:find(":", pos + 1)
			local len = tonumber(str:sub(pos + 1, lenEnd - 1))
			return str:sub(lenEnd + 1, lenEnd + len), lenEnd + len + 1
		elseif tag == "n" then
			local numEnd = str:find(";", pos + 1)
			return tonumber(str:sub(pos + 1, numEnd - 1)), numEnd + 1
		elseif tag == "T" then
			return true, pos + 1
		elseif tag == "F" then
			return false, pos + 1
		elseif tag == "t" then
			local countEnd = str:find(":", pos + 1)
			local count = tonumber(str:sub(pos + 1, countEnd - 1))
			local tbl = {}
			local p = countEnd + 1
			for _ = 1, count do
				local key, val
				key, p = DeserializeValue(str, p)
				val, p = DeserializeValue(str, p)
				tbl[key] = val
			end
			return tbl, p
		elseif tag == "Z" then
			return nil, pos + 1
		end
		return nil, pos + 1
	end

	local THEME_PREFIX = "!Skada!"

	-- Encode a theme table into a shareable string
	function Skada:EncodeTheme(theme)
		local serialized = SerializeValue(theme)
		return THEME_PREFIX .. Base64Encode(serialized)
	end

	-- Decode a theme string into a table. Returns success, theme.
	function Skada:DecodeTheme(str)
		str = str:match("^%s*(.-)%s*$") -- trim
		if str:sub(1, #THEME_PREFIX) ~= THEME_PREFIX then
			return false, nil
		end
		local b64data = str:sub(#THEME_PREFIX + 1)
		local ok, decoded = pcall(Base64Decode, b64data)
		if not ok or not decoded or #decoded == 0 then
			return false, nil
		end
		local ok2, result = pcall(DeserializeValue, decoded, 1)
		if ok2 and type(result) == "table" then
			return true, result
		end
		return false, nil
	end

	-- Show export dialog with copyable text
	local exportFrame = nil
	function Skada:ShowThemeExportDialog(text)
		if exportFrame then exportFrame:Hide() end

		local frame = CreateFrame("Frame", "SkadaThemeExport", UIParent, "BasicFrameTemplateWithInset")
		frame:SetSize(480, 160)
		frame:SetPoint("CENTER", UIParent, "CENTER", 0, 100)
		frame:SetFrameStrata("TOOLTIP")
		frame:SetMovable(true)
		frame:EnableMouse(true)
		frame:RegisterForDrag("LeftButton")
		frame:SetScript("OnDragStart", frame.StartMoving)
		frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
		frame.TitleBg:SetHeight(30)
		frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		frame.title:SetPoint("TOP", frame.TitleBg, "TOP", 0, -8)
		frame.title:SetText(L["Export Theme"])

		local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		hint:SetPoint("TOP", frame, "TOP", 0, -38)
		hint:SetText(L["Copy the string below (Ctrl+C) and share it"])
		hint:SetTextColor(0.7, 0.7, 0.7)

		local editbox = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
		editbox:SetSize(430, 30)
		editbox:SetPoint("CENTER", frame, "CENTER", 0, -10)
		editbox:SetFontObject(ChatFontNormal)
		editbox:SetText(text)
		editbox:SetAutoFocus(true)
		editbox:HighlightText()
		editbox:SetScript("OnEscapePressed", function() frame:Hide() end)
		editbox:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)

		frame:SetScript("OnHide", function(self) self:SetParent(nil) exportFrame = nil end)
		exportFrame = frame
		frame:Show()
	end

	-- ---- Ellesmere UI appearance follow -------------------------------------
	-- Ellesmere's Appearance themes write a set of look controls across its
	-- modules. The values below are the effective ones (Shown), so a custom
	-- setup follows too, not just the named presets.
	local function ellesmere()
		return _G.EllesmereUI
	end

	function Skada:EllesmereDetected()
		return ellesmere() ~= nil
	end

	function Skada:EllesmereAvailable()
		local e = ellesmere()
		return e and e._Looks and type(e._Looks.Shown) == "function" and type(e._Looks.TextureList) == "function"
	end

	-- The look engine is loaded in stages. BorderPxSliderCfg is needed by the
	-- window border adapters; calling Shown before it exists makes Ellesmere's
	-- own error handler report one error per adapter read.
	function Skada:EllesmereReady()
		local e = ellesmere()
		return self:EllesmereAvailable() and e._Themes and type(e._Themes.State) == "function"
	end

	function Skada:EnsureEllesmereAppearance()
		if self:EllesmereReady() then return true end
		if not ellesmere() then return false end
		local loader = (_G.C_AddOns and _G.C_AddOns.LoadAddOn) or _G.LoadAddOn
		if loader then pcall(loader, "EllesmereUIOptions") end
		return self:EllesmereReady()
	end

	local ellesmereTexturesRegistered = false
	local ellesmereTexturePaths = {}
	local function registerEllesmereTextures()
		if ellesmereTexturesRegistered then return end
		local e = ellesmere()
		if not (e and e._Looks and type(e._Looks.TextureList) == "function") then return end
		local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
		if not LSM then return end
		local ok, list = pcall(e._Looks.TextureList)
		if not ok or type(list) ~= "table" or type(list.lookup) ~= "table" then return end
		for key, path in pairs(list.lookup) do
			if type(key) == "string" and type(path) == "string" then
				ellesmereTexturePaths[key] = path
				if not key:match("^sm:") then
					local name = "Ellesmere: " .. key
					if not LSM:Fetch("statusbar", name) then
						pcall(LSM.Register, LSM, "statusbar", name, path)
					end
				end
			end
		end
		ellesmereTexturesRegistered = true
	end

	local function shown(tab, ctl)
		local e = ellesmere()
		if not (e and e._Looks and type(e._Looks.Shown) == "function") then return nil end
		local ok, value = pcall(e._Looks.Shown, tab, ctl)
		return ok and value or nil
	end

	local function resolveColor(value, fallback)
		if type(value) ~= "table" then return fallback end
		local r, g, b, a = value.r, value.g, value.b, value.a
		if value.mode == "class" then
			local e = ellesmere()
			if e and type(e.GetPlayerClassColor) == "function" then
				local ok, cr, cg, cb = pcall(e.GetPlayerClassColor)
				if ok and type(cr) == "number" then r, g, b = cr, cg, cb end
			end
		end
		return {
			r = type(r) == "number" and r or (fallback and fallback.r) or 1,
			g = type(g) == "number" and g or (fallback and fallback.g) or 1,
			b = type(b) == "number" and b or (fallback and fallback.b) or 1,
			a = type(a) == "number" and a or 1,
		}
	end

	local function mappedEllesmereValues()
		registerEllesmereTextures()
		local values = {}
		local e = ellesmere()

		local textureKey = shown("bars", "texture")
		if type(textureKey) == "string" then
			if textureKey == "none" then
				-- Clean/None is a flat fill in Ellesmere. Do not keep the previous
				-- theme's texture, or following a flat look appears to do nothing.
				values.bartexture = "None"
				values.bartexturepath = nil
			elseif textureKey:sub(1, 3) == "sm:" then
				values.bartexture = textureKey:sub(4)
				values.bartexturepath = ellesmereTexturePaths[textureKey]
			else
				values.bartexture = "Ellesmere: " .. textureKey
				values.bartexturepath = ellesmereTexturePaths[textureKey]
			end
		end

		if e and type(e.GetFontPath) == "function" then
			local ok, font = pcall(e.GetFontPath)
			if ok and type(font) == "string" then
				values.barfont = font
				values.columnheaderfont = font
				values.title = values.title or {}
				values.title.font = font
			end
		end

		local borderStyle = shown("windows", "borderStyle")
		local borderSize = 1
		-- Border Size lives on a widget helper that some Ellesmere builds do
		-- not expose until their options page has been built. A missing helper
		-- must not block the rest of the look (and its adapter logs an error).
		if type(e.BorderPxSliderCfg) == "function" then
			borderSize = tonumber(shown("windows", "borderSize")) or 1
		end
		borderSize = min(2, max(0, borderSize))
		local borderColor = resolveColor(shown("windows", "borderColor"), nil)
		local borderTexture = borderStyle == "shadow" and "Glow" or "Forever Line"
		if borderStyle == "none" then borderSize = 0 end
		values.background = {}
		values.title = values.title or {}
		if borderColor then
			values.background.bordercolor = borderColor
			values.title.bordercolor = borderColor
		end
		values.background.borderthickness = borderSize
		values.background.bordertexture = borderTexture
		values.title.borderthickness = borderSize
		values.title.bordertexture = borderTexture

		local shape = shown("icons", "shape")
		local radius = tonumber(shown("icons", "radius")) or 0
		local crop = tonumber(shown("icons", "crop")) or 10
		if shape == "circle" then
			values.iconshape = "circle"
		elseif shape == "csquare" or (shape == "none" and radius > 0) then
			values.iconshape = "rounded"
		else
			values.iconshape = "none"
		end
		values.iconcrop = max(0, min(0.25, crop / 100))

		if e and type(e.ResolveActiveAccent) == "function" then
			local ok, r, g, b = pcall(e.ResolveActiveAccent)
			if ok and type(r) == "number" then
				local accent = { r = r, g = g, b = b, a = 1 }
				values.columnheadertextcolor = accent
				values.hovercolor = { r = r, g = g, b = b, a = 0.07 }
				values.sparkcolor = accent
				values.sparkglowcolor = { r = r, g = g, b = b, a = 0.55 }
				values.selfhighlightcolor = { r = r, g = g, b = b, a = 0.10 }
			end
		end

		local dark
		if e and e._Themes and type(e._Themes.State) == "function" and type(e._Themes.Dark) == "function" then
			local ok, state = pcall(e._Themes.State)
			if ok and type(state) == "table" then
				local ok2, isDark = pcall(e._Themes.Dark, state.active)
				if ok2 then dark = isDark end
			end
		end
		local base = Skada.themeDefaults or Skada.windowdefaults or {}
		local function copyColor(color)
			if type(color) ~= "table" then return nil end
			return { r = color.r, g = color.g, b = color.b, a = color.a }
		end
		if dark then
			values.background.color = { r = 0.012, g = 0.012, b = 0.016, a = 0.94 }
			values.title.color = { r = 0.008, g = 0.008, b = 0.012, a = 0.96 }
			values.title.color2 = { r = 0.002, g = 0.002, b = 0.004, a = 0.96 }
			values.barbgcolor = { r = 0.000, g = 0.000, b = 0.000, a = 0.45 }
			values.labelcolor = { r = 0.96, g = 0.96, b = 0.98, a = 1 }
			values.valuetextcolor = { r = 0.92, g = 0.92, b = 0.96, a = 1 }
		else
			values.background.color = copyColor(base.background and base.background.color)
			values.title.color = copyColor(base.title and base.title.color)
			values.title.color2 = copyColor(base.title and base.title.color2)
			values.barbgcolor = copyColor(base.barbgcolor)
			values.labelcolor = copyColor(base.labelcolor)
			values.valuetextcolor = copyColor(base.valuetextcolor)
		end

		local accent = values.columnheadertextcolor
		local sig = table.concat({
			tostring(values.bartexture), tostring(values.bartexturepath), tostring(values.barfont), tostring(borderStyle), tostring(borderSize),
			tostring(borderColor and borderColor.r), tostring(borderColor and borderColor.g), tostring(borderColor and borderColor.b),
			tostring(values.iconshape), tostring(values.iconcrop), tostring(accent and accent.r),
			tostring(accent and accent.g), tostring(accent and accent.b), tostring(dark),
		}, "|")
		return values, sig
	end

	function Skada:ApplyEllesmereToWindow(win, force)
		if not win or not win.db or not self:EnsureEllesmereAppearance() then return false end
		if not self:EllesmereReady() then return false end
		if win.db._ellesmereBaseTexture == nil then
			win.db._ellesmereBaseTexture = win.db.bartexture
			win.db._ellesmereBaseTexturePath = win.db.bartexturepath
		end
		local values, sig = mappedEllesmereValues()
		if not values.bartexture then
			values.bartexture = win.db._ellesmereBaseTexture
			values.bartexturepath = win.db._ellesmereBaseTexturePath
		end
		if not force and win.db._ellesmereSig == sig then return false end
		win.db.followellesmere = true
		win.db._ellesmereSig = sig
		for key, value in pairs(values) do
			if key == "background" or key == "title" then
				local target = win.db[key]
				if type(target) ~= "table" then target = {}; win.db[key] = target end
				for k, v in pairs(value) do target[k] = v end
			else
				win.db[key] = value
			end
		end
		win:Wipe()
		Skada:ApplySettings()
		Skada:UpdateDisplay(true)
		return true
	end

	function Skada:RefreshEllesmereWindows()
		local following = false
		for _, win in ipairs(self:GetWindows()) do
			if win.db and win.db.followellesmere then following = true break end
		end
		if not following then return end
		-- The Appearance addon is load-on-demand. A window that follows across
		-- a reload has to bring it in once, even if the options were never opened.
		if not self:EnsureEllesmereAppearance() then return end
		for _, win in ipairs(self:GetWindows()) do
			if win.db and win.db.followellesmere then
				self:ApplyEllesmereToWindow(win)
			end
		end
	end

	if not Skada._ellesmereTicker and _G.C_Timer and _G.C_Timer.NewTicker then
		Skada._ellesmereTicker = _G.C_Timer.NewTicker(1, function()
			if Skada.RefreshEllesmereWindows then Skada:RefreshEllesmereWindows() end
		end)
	end

	-- Apply a theme table to a window, preserving identity fields
	function Skada:ApplyThemeToWindow(win, theme)
		-- A manually applied theme ends the live Ellesmere follow; otherwise the
		-- watcher would immediately overwrite the theme the user picked.
		win.db.followellesmere = nil
		win.db._ellesmereSig = nil
		win.db._ellesmereBaseTexture = nil
		win.db._ellesmereBaseTexturePath = nil
		win.db.bartexturepath = nil
		-- Themes are complete style presets, not patches over whatever the
		-- previous theme left behind. Resolve them over the canonical style
		-- defaults, then preserve identity, position and behavior choices.
		local resolved = {}
		Skada:tcopy(resolved, Skada.themeDefaults or Skada.windowdefaults)
		Skada:tcopy(resolved, theme)
		Skada:tcopy(win.db, resolved, {
			"name", "display", "set", "mode", "wipemode", "returnaftercombat", "modeincombat",
			"hidden", "barslocked", "clickthrough", "x", "y", "point",
			"animaterows", "stickytotal", "compact", "showself",
			"ledgersummary", "ledgertransparent",
		})
		local themeBg = resolved.background and resolved.background.color
		win.db.ledgertransparent = (themeBg and themeBg.a and themeBg.a <= 0.01) and true or false
		-- Bars cache their colors; rebuild them so the new palette is visible.
		win:Wipe()
		Skada:ApplySettings()
		Skada:UpdateDisplay(true)
	end

end)
