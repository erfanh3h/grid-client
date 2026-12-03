class_name LocaleFormatter
## Pure locale-aware formatting for numbers, currencies, durations, and Gregorian->Jalali dates.

const PERSIAN_DIGITS: PackedStringArray = ["۰", "۱", "۲", "۳", "۴", "۵", "۶", "۷", "۸", "۹"]
const JALALI_MONTHS: PackedStringArray = [
	"فروردین", "اردیبهشت", "خرداد", "تیر", "مرداد", "شهریور",
	"مهر", "آبان", "آذر", "دی", "بهمن", "اسفند"
]


static func is_persian_locale(locale: String) -> bool:
	return locale.begins_with("fa")


static func to_persian_digits(text: String) -> String:
	var out := text
	for d in 10:
		out = out.replace(str(d), PERSIAN_DIGITS[d])
	return out


static func format_int(value: int, locale: String) -> String:
	var neg := value < 0
	var s := str(absi(value))
	var sep := "٬" if is_persian_locale(locale) else ","
	var parts: PackedStringArray = []
	var idx := s.length()
	while idx > 0:
		var start := maxi(0, idx - 3)
		parts.append(s.substr(start, idx - start))
		idx = start
	parts.reverse()
	var grouped := sep.join(parts)
	if neg:
		grouped = "-" + grouped
	return to_persian_digits(grouped) if is_persian_locale(locale) else grouped


static func format_decimal(value: float, decimals: int, locale: String) -> String:
	var fmt := "%%.%df" % maxi(0, decimals)
	var raw := fmt % value
	var pieces := raw.split(".")
	var int_part := format_int(int(pieces[0]), locale)
	if pieces.size() == 1:
		return int_part
	var dec_sep := "٫" if is_persian_locale(locale) else "."
	var frac := to_persian_digits(pieces[1]) if is_persian_locale(locale) else pieces[1]
	return "%s%s%s" % [int_part, dec_sep, frac]


static func format_percent(value: float, locale: String) -> String:
	var pct_sign := "٪" if is_persian_locale(locale) else "%"
	return "%s%s" % [format_decimal(value, 1, locale), pct_sign]


static func format_duration(seconds: float, locale: String) -> String:
	var total := maxi(0, int(round(seconds)))
	var mins := total / 60
	var secs := total % 60
	if is_persian_locale(locale):
		if mins > 0:
			return "%s دقیقه و %s ثانیه" % [format_int(mins, locale), format_int(secs, locale)]
		return "%s ثانیه" % format_int(secs, locale)
	if mins > 0:
		return "%dm %ds" % [mins, secs]
	return "%ds" % secs


static func gregorian_to_jalali(gy: int, gm: int, gd: int) -> Dictionary:
	## Exact standard Gregorian to Solar Hijri (Jalali) calendar conversion.
	var g_d_m := PackedInt32Array([0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334])
	var gy2: int = (gy + 1) if gm > 2 else gy
	var days: int = 355666 + (365 * gy) + int((gy2 + 3) / 4) - int((gy2 + 99) / 100) + int((gy2 + 399) / 400) + gd + g_d_m[gm - 1]
	var jy: int = -1595 + (33 * int(days / 12053))
	days %= 12053
	jy += 4 * int(days / 1461)
	days %= 1461
	if days > 365:
		jy += int((days - 1) / 365)
		days = (days - 1) % 365
	var jm: int
	var jd: int
	if days < 186:
		jm = 1 + int(days / 31)
		jd = 1 + (days % 31)
	else:
		jm = 7 + int((days - 186) / 30)
		jd = 1 + ((days - 186) % 30)
	return {"year": jy, "month": jm, "day": jd}


static func format_iso_datetime(iso_utc: String, locale: String) -> String:
	if iso_utc.is_empty():
		return "-"
	var clean := iso_utc.strip_edges()
	var date_part := clean
	var time_part := ""
	if "T" in clean:
		var split := clean.split("T")
		date_part = split[0]
		if split.size() > 1:
			time_part = split[1].substr(0, 5)
	var d_parts := date_part.split("-")
	if d_parts.size() != 3:
		return clean
	var gy := int(d_parts[0])
	var gm := int(d_parts[1])
	var gd := int(d_parts[2])
	if is_persian_locale(locale):
		var j := gregorian_to_jalali(gy, gm, gd)
		var j_str := "%04d %s %02d" % [j["year"], JALALI_MONTHS[j["month"] - 1], j["day"]]
		if not time_part.is_empty():
			j_str = "%s - %s" % [j_str, time_part]
		return to_persian_digits(j_str)
	if not time_part.is_empty():
		return "%s %s UTC" % [date_part, time_part]
	return date_part
