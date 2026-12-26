package states;

import openfl.display.BitmapData;
import openfl.display.Shape;

/** The visual layer for the Freeplay library. Input and playback stay in FreeplayState. */
class FreeplayDisplay extends FlxSpriteGroup
{
	public static inline var ROW_TOP:Int = 177;
	public static inline var ROW_STEP:Int = 72;
	public static inline var ROW_COUNT:Int = 6;
	static inline var INK:Int = 0xFF101526;
	static inline var PANEL:Int = 0xFF192139;
	static inline var EDGE:Int = 0xFF334361;
	static inline var ROW:Int = 0xFF222D47;
	static inline var SELECTED:Int = 0xFF234B58;
	static inline var CYAN:Int = 0xFF68E6D4;
	static inline var PINK:Int = 0xFFFF658E;
	static inline var WHITE:Int = 0xFFF4F7FF;
	static inline var MUTED:Int = 0xFFA8B6D0;

	var names:Array<String> = [];
	var characters:Array<String> = [];
	var plates:Array<FlxSprite> = [];
	var highlights:Array<FlxSprite> = [];
	var numbers:Array<FlxText> = [];
	var titles:Array<FlxText> = [];
	var trackTitle:FlxText;
	var characterTitle:FlxText;
	var difficultyTitle:FlxText;
	var scoreTitle:FlxText;
	var ratingTitle:FlxText;
	var counter:FlxText;
	var emptyMessage:FlxText;
	var firstRow:Int = 0;
	var lastSelection:Int = -2;
	var phase:Float = 0;

	public function new()
	{
		super();
		var canvas = new BitmapData(FlxG.width, FlxG.height, false, INK);
		var art = new Shape();
		var g = art.graphics;
		// Quiet diagonal lines give the background depth without external artwork.
		g.lineStyle(1, 0x35405A, 0.32);
		for (i in 0...25)
		{
			var x = i * 80 - 400;
			g.moveTo(x, 0);
			g.lineTo(x + 390, FlxG.height);
		}
		box(g, 40, 126, 730, 500, 18, EDGE);
		box(g, 41, 127, 728, 498, 17, PANEL);
		box(g, 790, 126, 450, 500, 18, EDGE);
		box(g, 791, 127, 448, 498, 17, PANEL);
		box(g, 812, 178, 406, 211, 14, EDGE);
		box(g, 813, 179, 404, 209, 13, 0xFF202D46);
		box(g, 40, 99, 100, 4, 2, CYAN);
		box(g, 146, 99, 38, 4, 2, PINK);
		box(g, 40, 649, 1200, 1, 0, EDGE);
		canvas.draw(art);
		var background = new FlxSprite().loadGraphic(canvas);
		background.scrollFactor.set();
		add(background);

		label(40, 18, 560, 48, "FREEPLAY", WHITE);
		label(42, 73, 660, 22, "TRACK SELECT / MUSIC LIBRARY", MUTED);
		label(824, 48, 414, 24, "PSYCH ENGINE  /  EXTRA KEYS", CYAN);
		label(60, 140, 330, 23, "TRACK LIBRARY", CYAN);
		counter = label(530, 140, 212, 23, "", MUTED, true);
		label(814, 140, 370, 23, "TRACK DETAILS", CYAN);

		for (i in 0...ROW_COUNT)
		{
			var y = ROW_TOP + i * ROW_STEP;
			var plate = roundedSprite(60, y, 690, 64, 10, ROW);
			plates.push(plate);
			add(plate);
			var highlight = roundedSprite(60, y, 690, 64, 10, SELECTED, true);
			highlights.push(highlight);
			add(highlight);
			numbers.push(label(76, y + 20, 55, 24, "", MUTED));
			titles.push(label(140, y + 15, 575, 34, "", WHITE));
		}
		emptyMessage = label(85, 280, 650, 36, "No tracks found. Install a song mod to begin.", MUTED);
		label(814, 401, 390, 21, "SELECTED TRACK", MUTED);
		trackTitle = label(814, 424, 402, 34, "", WHITE);
		characterTitle = label(814, 461, 402, 24, "", MUTED);
		label(814, 500, 185, 20, "DIFFICULTY", CYAN);
		difficultyTitle = label(814, 522, 390, 30, "", WHITE);
		label(814, 562, 185, 20, "PERSONAL BEST", CYAN);
		scoreTitle = label(814, 584, 220, 30, "", WHITE);
		ratingTitle = label(1030, 584, 184, 30, "", PINK, true);
		label(40, 661, 1200, 27, "UP / DOWN  Select     LEFT / RIGHT  Difficulty     ENTER  Play     SPACE  Preview", WHITE);
		label(40, 690, 1200, 21, "CTRL  Gameplay options     RESET  Clear score     BACK  Return", MUTED);
	}

	static function box(g:openfl.display.Graphics, x:Float, y:Float, w:Float, h:Float, r:Float, color:Int):Void
	{
		g.beginFill(color & 0xFFFFFF);
		if (r > 0) g.drawRoundRect(x, y, w, h, r * 2, r * 2);
		else g.drawRect(x, y, w, h);
		g.endFill();
	}

	function roundedSprite(x:Int, y:Int, w:Int, h:Int, r:Int, color:Int, accent:Bool = false):FlxSprite
	{
		var shape = new Shape();
		box(shape.graphics, 0, 0, w, h, r, color);
		if (accent) box(shape.graphics, 0, 9, 5, h - 18, 2, CYAN);
		var bitmap = new BitmapData(w, h, true, 0);
		bitmap.draw(shape);
		return new FlxSprite(x, y).loadGraphic(bitmap);
	}

	function label(x:Int, y:Int, width:Int, size:Int, value:String, color:Int, right:Bool = false):FlxText
	{
		var text = new FlxText(x, y, width, value, size);
		text.setFormat(Paths.font('vcr.ttf'), size, color, right ? RIGHT : LEFT);
		text.scrollFactor.set();
		add(text);
		return text;
	}

	public function setSongs(songNames:Array<String>, songCharacters:Array<String>):Void
	{
		names = songNames;
		characters = songCharacters;
		lastSelection = -2;
	}

	static function shorten(value:String, limit:Int):String
	{
		if (value == null) return "";
		return value.length > limit ? value.substr(0, limit - 3) + "..." : value;
	}

	public function refresh(selected:Int, difficulty:String, score:Int, rating:Float, elapsed:Float):Void
	{
		phase = (phase + elapsed * 2.5) % (Math.PI * 2);
		if (selected != lastSelection)
		{
			firstRow = Std.int(Math.max(0, Math.min(Math.max(0, names.length - ROW_COUNT), selected - 2)));
			for (i in 0...ROW_COUNT)
			{
				var index = firstRow + i;
				var exists = index < names.length;
				var active = exists && index == selected;
				plates[i].visible = exists && !active;
				highlights[i].visible = active;
				numbers[i].visible = titles[i].visible = exists;
				if (exists)
				{
					numbers[i].text = (index + 1 < 10 ? "0" : "") + (index + 1);
					numbers[i].color = active ? CYAN : MUTED;
					titles[i].text = shorten(names[index], 33);
					titles[i].color = active ? WHITE : MUTED;
				}
			}
			emptyMessage.visible = names.length == 0;
			counter.text = names.length == 0 ? "0 TRACKS" : (selected + 1) + " / " + names.length;
			trackTitle.text = names.length == 0 ? "—" : shorten(names[selected], 24);
			characterTitle.text = names.length == 0 ? "" : "ICON / " + shorten(characters[selected], 19);
			lastSelection = selected;
		}
		for (highlight in highlights) if (highlight.visible) highlight.alpha = 0.92 + 0.08 * Math.sin(phase);
		var diff = difficulty == null ? "" : difficulty.toUpperCase();
		if (difficultyTitle.text != diff) difficultyTitle.text = diff;
		var best = Std.string(score);
		if (scoreTitle.text != best) scoreTitle.text = best;
		var percent = Std.string(Math.round(rating * 10000) / 100) + "%";
		if (ratingTitle.text != percent) ratingTitle.text = percent;
	}

	public function rowAt(x:Float, y:Float):Int
	{
		if (x < 60 || x > 750 || y < ROW_TOP) return -1;
		var row = Std.int((y - ROW_TOP) / ROW_STEP);
		if (row < 0 || row >= ROW_COUNT || (y - ROW_TOP) % ROW_STEP > 64) return -1;
		var index = firstRow + row;
		return index < names.length ? index : -1;
	}
}
