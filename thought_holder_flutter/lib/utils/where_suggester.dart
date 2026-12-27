class WhereSuggester {
  static const values = ['laptop', 'anywhere', 'out', 'unset'];

  static String suggest(String text) {
    final t = text.toLowerCase();
    if (t.trim().isEmpty) return 'unset';

    final laptop = RegExp(
        r'\b(laptop|computer|pc|keyboard|email|inbox|doc|docs|document|sheet|spreadsheet|slides|code|coding|vscode|vs code|github|git|terminal|browser|website|type|typing|report|excel|notion)\b');
    final out = RegExp(
        r'\b(out|outside|errand|errands|shop|shopping|buy|pick up|pickup|post office|bank|market|store|pharmacy|mall|deliver|appointment|meet|visit)\b');
    final anywhere = RegExp(
        r'\b(call|phone|text|message|read|reading|listen|review|brainstorm|pray|meditate|walk)\b');

    final isLaptop = laptop.hasMatch(t);
    final isOut = out.hasMatch(t);
    final isAnywhere = anywhere.hasMatch(t);

    final hits = [isLaptop, isOut, isAnywhere].where((x) => x).length;
    if (hits == 0) return 'unset';
    if (hits == 1) {
      if (isLaptop) return 'laptop';
      if (isOut) return 'out';
      return 'anywhere';
    }
    // conflicts: prefer explicit place signals
    if (isOut && !isLaptop) return 'out';
    if (isLaptop && !isOut) return 'laptop';
    if (isOut) return 'out';
    return 'unset';
  }
}
