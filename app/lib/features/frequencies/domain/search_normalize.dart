/// Search folding for S5, the same rules as the server's `ar_normalize` (so the app and
/// `/v1/satellites/{id}/channels?q=` agree) plus what a Latin keyboard adds: lower case, no
/// accents, and Arabic-Indic digits read as Western ones.
///
/// Both the query and the text it is matched against go through this, so «الأهلي» finds
/// «الاهلي», `Café` finds `cafe`, and `7.0W` finds `7 0w`.
String normalizeSearch(String? text) => normalizeSearchMapped(text).text;

/// [normalizeSearch]'s text with, for every character of it, the span of the display text
/// it came from (S14's highlight, contracts/app-screens.md).
///
/// [start] and [end] are UTF-16 offsets into the original, one pair per character of
/// [text]. A dropped mark (tashkeel, tatweel) belongs to the character before it, so a
/// highlight never splits a letter from its mark.
class NormalizedText {
  const NormalizedText(this.text, this.start, this.end);

  final String text;
  final List<int> start;
  final List<int> end;
}

/// [normalizeSearch] with its index map. Each character is lower-cased on its own, so the
/// folding and the map can never disagree.
NormalizedText normalizeSearchMapped(String? text) {
  if (text == null || text.isEmpty) return const NormalizedText('', [], []);
  final out = StringBuffer();
  final starts = <int>[];
  final ends = <int>[];
  var lastWasSpace = true;
  var offset = 0;
  for (final rune in text.runes) {
    final width = rune > 0xFFFF ? 2 : 1;
    final from = offset;
    offset += width;
    for (final lower in String.fromCharCode(rune).toLowerCase().runes) {
      final folded = _fold(lower);
      if (folded == null) {
        // A dropped mark stays with the letter it sits on.
        if (ends.isNotEmpty && !lastWasSpace) ends[ends.length - 1] = offset;
        continue;
      }
      if (folded == ' ') {
        if (lastWasSpace) continue;
        lastWasSpace = true;
      } else {
        lastWasSpace = false;
      }
      for (final unit in folded.codeUnits) {
        out.writeCharCode(unit);
        starts.add(from);
        ends.add(offset);
      }
    }
  }
  // `trim()`, as the unmapped form always did: the trailing space, and any other white
  // space left at either end.
  final raw = out.toString();
  final lead = raw.length - raw.trimLeft().length;
  final kept = raw.trim();
  return NormalizedText(
    kept,
    starts.sublist(lead, lead + kept.length),
    ends.sublist(lead, lead + kept.length),
  );
}

/// The spans of [display] that match [query] after both are folded, in order and never
/// overlapping: the whole query where it appears, otherwise each of its words of two or
/// more letters. A row whose match came from the server's typo tolerance («الزملك» for
/// «الزمالك») highlights nothing rather than a wrong part.
List<({int start, int end})> highlightRanges(String display, String query) {
  final needle = normalizeSearch(query);
  if (needle.length < 2) return const [];
  final mapped = normalizeSearchMapped(display);
  final whole = _find(mapped, [needle]);
  if (whole.isNotEmpty) return whole;
  return _find(mapped, [for (final word in needle.split(' ')) if (word.length >= 2) word]);
}

List<({int start, int end})> _find(NormalizedText mapped, List<String> needles) {
  final hits = <({int from, int to})>[];
  for (final needle in needles) {
    var at = mapped.text.indexOf(needle);
    while (at >= 0) {
      final hit = (from: at, to: at + needle.length);
      if (!hits.any((other) => hit.from < other.to && other.from < hit.to)) hits.add(hit);
      at = mapped.text.indexOf(needle, at + needle.length);
    }
  }
  hits.sort((a, b) => a.from.compareTo(b.from));
  return [
    for (final hit in hits) (start: mapped.start[hit.from], end: mapped.end[hit.to - 1]),
  ];
}

/// What one character becomes: itself, another character, a space (punctuation and
/// whitespace) or null (a mark that is dropped).
String? _fold(int rune) {
  if (_isTashkeel(rune)) return null;
  if (rune >= _arabicIndicZero && rune <= _arabicIndicZero + 9) {
    return String.fromCharCode(_asciiZero + rune - _arabicIndicZero);
  }
  if (rune >= _extendedIndicZero && rune <= _extendedIndicZero + 9) {
    return String.fromCharCode(_asciiZero + rune - _extendedIndicZero);
  }
  final latin = _latinFold[rune];
  if (latin != null) return latin;
  final arabic = _arabicFold[rune];
  if (arabic != null) return arabic;
  if (_isPunctuation(rune) || _isWhitespace(rune)) return ' ';
  return String.fromCharCode(rune);
}

const int _asciiZero = 0x30;
const int _arabicIndicZero = 0x0660;
const int _extendedIndicZero = 0x06F0;

/// Fatha to sukun, the dagger alif and the tatweel.
bool _isTashkeel(int rune) =>
    (rune >= 0x064B && rune <= 0x0652) || rune == 0x0670 || rune == 0x0640;

bool _isWhitespace(int rune) => rune == 0x20 || (rune >= 0x09 && rune <= 0x0D);

/// ASCII punctuation, Latin-1 symbols, Arabic punctuation, general punctuation and arrows:
/// the ranges `ar_normalize` turns into spaces. Digits and letters are not in them.
bool _isPunctuation(int rune) =>
    (rune >= 0x21 && rune <= 0x2F) ||
    (rune >= 0x3A && rune <= 0x40) ||
    (rune >= 0x5B && rune <= 0x60) ||
    (rune >= 0x7B && rune <= 0x7E) ||
    (rune >= 0xA0 && rune <= 0xBF) ||
    rune == 0xD7 ||
    rune == 0xF7 ||
    rune == 0x060C ||
    rune == 0x061B ||
    rune == 0x061F ||
    (rune >= 0x066A && rune <= 0x066D) ||
    rune == 0x06D4 ||
    (rune >= 0x2000 && rune <= 0x206F) ||
    (rune >= 0x2190 && rune <= 0x2BFF);

/// أ إ آ ٱ → ا · ة → ه · ى ئ → ي · ؤ → و.
final Map<int, String> _arabicFold = {
  for (final rune in 'أإآٱ'.runes) rune: 'ا',
  for (final rune in 'ة'.runes) rune: 'ه',
  for (final rune in 'ىئ'.runes) rune: 'ي',
  for (final rune in 'ؤ'.runes) rune: 'و',
};

/// Accented Latin letters → the plain letter (the query is already lower case).
final Map<int, String> _latinFold = () {
  const groups = <String, String>{
    'a': 'àáâãäåāăą',
    'c': 'çćĉċč',
    'd': 'ďđ',
    'e': 'èéêëēĕėęě',
    'g': 'ĝğġģ',
    'h': 'ĥħ',
    'i': 'ìíîïĩīĭįı',
    'j': 'ĵ',
    'k': 'ķ',
    'l': 'ĺļľŀł',
    'n': 'ñńņň',
    'o': 'òóôõöøōŏő',
    'r': 'ŕŗř',
    's': 'śŝşš',
    't': 'ţťŧ',
    'u': 'ùúûüũūŭůűų',
    'w': 'ŵ',
    'y': 'ýÿŷ',
    'z': 'źżž',
  };
  return {
    for (final entry in groups.entries)
      for (final rune in entry.value.runes) rune: entry.key,
    'ß'.runes.first: 'ss',
  };
}();
